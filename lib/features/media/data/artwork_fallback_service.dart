import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../core/constants/app_constants.dart';

/// Service that fetches official album/track artwork online when the native
/// media session provides no thumbnail or only a generic browser icon.
class ArtworkFallbackService {
  ArtworkFallbackService({http.Client? client})
      : _client = client ?? http.Client();

  static final ArtworkFallbackService instance = ArtworkFallbackService();

  final http.Client _client;
  static const Duration _timeout = Duration(seconds: 6);
  static const Map<String, String> _headers = {
    'User-Agent': '$kAppName/$kAppVersion (https://github.com/notchnook)',
  };

  // In-memory cache keyed by "normalizedArtist|normalizedTitle"
  final Map<String, Uint8List> _cache = {};
  final Set<String> _pending = {};

  static String _cacheKey(String artist, String title) {
    return jsonEncode(
        [artist.trim().toLowerCase(), title.trim().toLowerCase()]);
  }

  /// Attempts to fetch high-resolution album artwork for [track] and [artist].
  Future<Uint8List?> fetchArtwork({
    required String track,
    required String artist,
  }) async {
    if (track.trim().isEmpty) return null;

    final key = _cacheKey(artist, track);
    if (_cache.containsKey(key)) {
      return _cache[key];
    }

    if (_pending.contains(key)) return null;
    _pending.add(key);

    try {
      final query = artist.isNotEmpty ? '$artist $track' : track;
      final uri = Uri.parse('https://itunes.apple.com/search').replace(
        queryParameters: {
          'term': query,
          'media': 'music',
          'entity': 'song',
          'limit': '1',
        },
      );

      final res = await _client.get(uri, headers: _headers).timeout(_timeout);
      if (res.statusCode != 200) return null;

      final json = jsonDecode(res.body);
      if (json is! Map<String, dynamic>) return null;

      final results = json['results'];
      if (results is! List || results.isEmpty) return null;

      final first = results.first;
      if (first is! Map<String, dynamic>) return null;

      final rawArtworkUrl = first['artworkUrl100'] as String?;
      if (rawArtworkUrl == null || rawArtworkUrl.isEmpty) return null;

      // Request 600x600 high-res image instead of 100x100
      final highResUrl = rawArtworkUrl.replaceAll('100x100bb', '600x600bb');

      var imgRes = await _client
          .get(Uri.parse(highResUrl), headers: _headers)
          .timeout(_timeout);
      if (imgRes.statusCode != 200 && rawArtworkUrl != highResUrl) {
        imgRes = await _client
            .get(Uri.parse(rawArtworkUrl), headers: _headers)
            .timeout(_timeout);
      }

      if (imgRes.statusCode == 200 && imgRes.bodyBytes.isNotEmpty) {
        if (imgRes.bodyBytes.length > 2 * 1024 * 1024) return null;
        while (_cache.length >= 32 ||
            _cache.values.fold<int>(0, (sum, v) => sum + v.length) +
                    imgRes.bodyBytes.length >
                8 * 1024 * 1024) {
          _cache.remove(_cache.keys.first);
        }
        _cache[key] = imgRes.bodyBytes;
        return imgRes.bodyBytes;
      }
    } catch (e) {
      debugPrint('[ArtworkFallbackService] Lookup failed: ${e.runtimeType}');
    } finally {
      _pending.remove(key);
    }
    return null;
  }
}
