import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException;

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:http/http.dart' as http;

import '../../../core/constants/app_constants.dart';
import '../domain/lyrics_data.dart';
import 'lrc_parser.dart';
import 'lyrics_cache.dart';

/// Outcome of a lyrics lookup.
///
/// * found    - [data] is set.
/// * notFound - the service answered; there are no (acceptable) lyrics.
/// * failed   - network/rate-limit/server problem; worth retrying later.
class LyricsLookup {
  final LyricsData? data;
  final bool failed;

  const LyricsLookup.found(LyricsData value)
      : data = value,
        failed = false;
  const LyricsLookup.notFound()
      : data = null,
        failed = false;
  const LyricsLookup.failed()
      : data = null,
        failed = true;
}

class _JsonResult {
  final Object? json;
  final bool failed;

  const _JsonResult.ok(this.json) : failed = false;
  const _JsonResult.empty()
      : json = null,
        failed = false;
  const _JsonResult.failed()
      : json = null,
        failed = true;
}

class LrclibService {
  LrclibService({http.Client? client}) : _client = client ?? http.Client();

  static const String _baseUrl = 'https://lrclib.net/api';
  static const Duration _timeout = Duration(seconds: 5);
  static const Map<String, String> _headers = {
    'User-Agent': '$kAppName/$kAppVersion (https://github.com/notchnook)',
  };

  final http.Client _client;
  DateTime? _blockedUntil;

  void dispose() => _client.close();

  /// Removes noise such as "(feat. ...)", "[Official Video]", "- Remastered", YouTube/browser tags.
  static String cleanTrackTitle(String raw) {
    var title = raw;
    title = title.replaceAll(RegExp(r'\(feat\..*?\)', caseSensitive: false), '');
    title = title.replaceAll(RegExp(r'\(ft\..*?\)', caseSensitive: false), '');
    title = title.replaceAll(RegExp(r'\[.*?\]'), '');
    title = title.replaceAll(
      RegExp(r'\((?:official\s+)?(?:music\s+)?(?:video|audio|lyrics?|visualizer|lyric\s+video|hd|4k|mv).*?\)', caseSensitive: false),
      '',
    );
    title = title.replaceAll(RegExp(r'-.*Remastered.*', caseSensitive: false), '');
    title = title.replaceAll(RegExp(r'-.*Official.*', caseSensitive: false), '');
    title = title.replaceAll(RegExp(r'\s*-\s*YouTube(?:\s*Music)?$', caseSensitive: false), '');
    title = title.replaceAll(RegExp(r'\s*-\s*Google Chrome$', caseSensitive: false), '');
    title = title.replaceAll(RegExp(r'\s*-\s*Brave$', caseSensitive: false), '');
    return title.trim();
  }

  /// Parses artist and track name when artist is missing or when YouTube sends "Artist - Track"
  static (String track, String artist) parseArtistAndTitle(String rawTrack, String rawArtist) {
    var effectiveArtist = rawArtist
        .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
        .replaceAll(RegExp(r'VEVO$', caseSensitive: false), '')
        .trim();
    var effectiveTrack = cleanTrackTitle(rawTrack);

    const separators = [' - ', ' – ', ' — ', ' : '];
    for (final sep in separators) {
      if (effectiveTrack.contains(sep)) {
        final parts = effectiveTrack.split(sep);
        if (parts.length >= 2 && parts[0].trim().isNotEmpty && parts[1].trim().isNotEmpty) {
          final candidateArtist = parts[0].trim();
          final candidateTrack = cleanTrackTitle(parts.sublist(1).join(sep).trim());

          final normCandidate = candidateArtist.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
          final normEffective = effectiveArtist.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

          if (effectiveArtist.isEmpty ||
              effectiveArtist.toLowerCase() == 'youtube' ||
              rawArtist.toLowerCase().contains('vevo') ||
              rawArtist.toLowerCase().contains('official') ||
              rawArtist.toLowerCase().contains('records') ||
              rawArtist.toLowerCase().contains('channel') ||
              normEffective.contains(normCandidate) ||
              normCandidate.contains(normEffective)) {
            effectiveArtist = candidateArtist;
            effectiveTrack = candidateTrack;
            break;
          }
        }
      }
    }
    return (effectiveTrack, effectiveArtist);
  }

  Future<LyricsLookup> fetchLyrics({
    required String trackName,
    required String artistName,
    String? albumName,
    int? durationSeconds,
  }) async {
    final (cleaned, effectiveArtist) = parseArtistAndTitle(trackName, artistName);
    if (cleaned.isEmpty) {
      return const LyricsLookup.notFound();
    }

    // 1. Local cache (hits and recent misses).
    if (effectiveArtist.isNotEmpty) {
      final cached = await LyricsCache.instance.read(cleaned, effectiveArtist);
      if (cached != null) {
        final hit = cached.data;
        return hit != null
            ? LyricsLookup.found(hit)
            : const LyricsLookup.notFound();
      }
    }

    // 2. Back off while rate-limited / server unhealthy.
    final blockedUntil = _blockedUntil;
    if (blockedUntil != null && DateTime.now().isBefore(blockedUntil)) {
      return const LyricsLookup.failed();
    }

    try {
      // 3. Exact match (only when we have everything LRCLIB wants).
      if (effectiveArtist.isNotEmpty &&
          albumName != null &&
          albumName.isNotEmpty &&
          durationSeconds != null &&
          durationSeconds > 0) {
        final exact = await _getJson('/get', {
          'track_name': cleaned,
          'artist_name': effectiveArtist,
          'album_name': albumName,
          'duration': durationSeconds.toString(),
        });
        if (exact.failed) return const LyricsLookup.failed();

        final body = exact.json;
        if (body is Map<String, dynamic>) {
          final data = await _acceptAndCache(body, trackName, cleaned, effectiveArtist);
          if (data != null) return LyricsLookup.found(data);
        }
      }

      // 4. Search, accepting only candidates that actually match.
      final attempts = <Map<String, String>>[];
      if (effectiveArtist.isNotEmpty) {
        attempts.add({'track_name': cleaned, 'artist_name': effectiveArtist});
        attempts.add({'q': '$cleaned $effectiveArtist'});
      }
      attempts.add({'q': cleaned});

      for (final params in attempts) {
        final res = await _getJson('/search', params);
        if (res.failed) return const LyricsLookup.failed();

        final json = res.json;
        if (json is List<dynamic>) {
          final best = _pickBest(json, cleaned, effectiveArtist, durationSeconds);
          if (best != null) {
            final data =
                await _acceptAndCache(best, trackName, cleaned, effectiveArtist.isNotEmpty ? effectiveArtist : (best['artistName'] ?? ''));
            if (data != null) return LyricsLookup.found(data);
          }
        }
      }

      if (effectiveArtist.isNotEmpty) {
        await LyricsCache.instance.saveMiss(cleaned, effectiveArtist);
      }
      return const LyricsLookup.notFound();
    } on TimeoutException {
      return const LyricsLookup.failed();
    } on SocketException {
      return const LyricsLookup.failed();
    } on http.ClientException {
      return const LyricsLookup.failed();
    } on FormatException catch (e) {
      debugPrint('[LrclibService] Bad response: $e');
      return const LyricsLookup.failed();
    }
  }

  Future<LyricsData?> _acceptAndCache(
    Map<String, dynamic> item,
    String displayTrack,
    String cacheTrack,
    String artistName,
  ) async {
    if (item['instrumental'] == true) return null;

    final syncedRaw = item['syncedLyrics'];
    final plainRaw = item['plainLyrics'];
    final synced = syncedRaw is String ? syncedRaw : null;
    final plain = plainRaw is String ? plainRaw : null;

    final data = LrcParser.parse(
      syncedLrc: synced,
      plainText: plain,
      trackName: displayTrack,
      artistName: artistName,
    );
    if (data.isEmpty) return null;

    await LyricsCache.instance.saveHit(
      trackName: cacheTrack,
      artistName: artistName,
      syncedLrc: synced,
      plainText: plain,
    );
    return data;
  }

  Future<_JsonResult> _getJson(String path, Map<String, String> params) async {
    final uri = Uri.parse('$_baseUrl$path').replace(queryParameters: params);
    final response = await _client.get(uri, headers: _headers).timeout(_timeout);

    final status = response.statusCode;
    if (status == 429) {
      final seconds = int.tryParse(response.headers['retry-after'] ?? '') ?? 60;
      _blockedUntil =
          DateTime.now().add(Duration(seconds: seconds.clamp(5, 600).toInt()));
      return const _JsonResult.failed();
    }
    if (status >= 500) {
      _blockedUntil = DateTime.now().add(const Duration(seconds: 30));
      return const _JsonResult.failed();
    }
    if (status != 200) return const _JsonResult.empty();

    // Decode as UTF-8 explicitly; `response.body` may fall back to Latin-1
    // when the server sends no charset, which garbles non-English lyrics.
    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    return _JsonResult.ok(jsonDecode(text));
  }

  /// Picks the best candidate. Title and artist must match; duration, when
  /// known on both sides, must be within 10s. Synced lyrics are preferred.
  Map<String, dynamic>? _pickBest(
    List<dynamic> list,
    String track,
    String artist,
    int? durationSeconds,
  ) {
    final wantTitle = LyricsCache.normalize(track);
    final wantArtist = LyricsCache.normalize(artist);

    Map<String, dynamic>? best;
    var bestScore = -1;

    for (final item in list) {
      if (item is! Map<String, dynamic>) continue;
      if (item['instrumental'] == true) continue;

      final synced = item['syncedLyrics'];
      final plain = item['plainLyrics'];
      final hasSynced = synced is String && synced.trim().isNotEmpty;
      final hasPlain = plain is String && plain.trim().isNotEmpty;
      if (!hasSynced && !hasPlain) continue;

      final title = LyricsCache.normalize('${item['trackName'] ?? ''}');
      final art = LyricsCache.normalize('${item['artistName'] ?? ''}');
      final titleScore = _similarity(wantTitle, title);
      final artistScore = wantArtist.isEmpty ? 2 : _similarity(wantArtist, art);
      if (titleScore < 2 || artistScore < 2) continue;

      var score = titleScore + artistScore;

      final duration = item['duration'];
      if (durationSeconds != null && durationSeconds > 0 && duration is num) {
        final diff = (duration.toDouble() - durationSeconds).abs();
        if (diff <= 2) {
          score += 4;
        } else if (diff <= 5) {
          score += 2;
        } else if (diff <= 15) {
          score += 1;
        } else if (diff > 45) {
          continue;
        }
      }
      if (hasSynced) score += 2;

      if (score > bestScore) {
        bestScore = score;
        best = item;
      }
    }
    return best;
  }

  static int _similarity(String a, String b) {
    if (a.isEmpty || b.isEmpty) return 0;
    if (a == b) return 4;
    if (a.contains(b) || b.contains(a)) return 2;
    return 0;
  }
}
