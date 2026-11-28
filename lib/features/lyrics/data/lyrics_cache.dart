import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/lyrics_data.dart';
import 'lrc_parser.dart';

/// Result of a cache lookup. [data] == null means "we looked recently and
/// there are no lyrics" (negative cache entry).
class CachedLyrics {
  final LyricsData? data;
  const CachedLyrics(this.data);
}

/// Persistent lyrics cache.
///
/// * Keys are Unicode-aware, so non-Latin titles/artists never collide.
/// * Each entry stores its normalised id and is verified on read.
/// * Misses are cached for [_missTtl] so tracks without lyrics don't hit the
///   network on every play.
/// * At most [_maxEntries] entries are kept (least recently written first out).
class LyricsCache {
  LyricsCache._();
  static final LyricsCache instance = LyricsCache._();

  static const String _prefix = 'lyrics_v2_';
  static const String _indexKey = '${_prefix}index';
  static const String _migratedKey = '${_prefix}migrated';
  static const int _maxEntries = 300;
  static const Duration _missTtl = Duration(minutes: 10);

  bool _migrated = false;

  static final RegExp _strip = RegExp(r'[^\p{L}\p{M}\p{N}]', unicode: true);

  /// Lower-cases and strips everything except letters, combining marks (needed
  /// for Indic vowel signs, accents, etc.) and digits, in any script.
  static String normalize(String value) =>
      value.toLowerCase().replaceAll(_strip, '');

  static String _buildId(String trackName, String artistName) =>
      '${normalize(artistName)}|${normalize(trackName)}';

  static int _fnv32(String input, int seed) {
    var hash = seed & 0xFFFFFFFF;
    for (final unit in input.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xFFFFFFFF;
    }
    return hash;
  }

  /// Stable storage key for a track. Public for tests.
  static String buildKey(String trackName, String artistName) {
    final id = _buildId(trackName, artistName);
    final a = _fnv32(id, 0x811c9dc5).toRadixString(16).padLeft(8, '0');
    final b = _fnv32(id, 0x9747b28c).toRadixString(16).padLeft(8, '0');
    return '$_prefix$a$b';
  }

  Future<CachedLyrics?> read(String trackName, String artistName) async {
    if (normalize(trackName).isEmpty) return null;

    try {
      final prefs = await SharedPreferences.getInstance();
      await _migrate(prefs);

      final key = buildKey(trackName, artistName);
      final raw = prefs.getString(key);
      if (raw == null) return null;

      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic> ||
          decoded['v'] != 2 ||
          decoded['id'] != _buildId(trackName, artistName)) {
        await _remove(prefs, key);
        return null;
      }

      if (decoded['miss'] == true) {
        final ts = DateTime.fromMillisecondsSinceEpoch(
          (decoded['ts'] as num?)?.toInt() ?? 0,
        );
        if (DateTime.now().difference(ts) > _missTtl) {
          await _remove(prefs, key);
          return null;
        }
        return const CachedLyrics(null);
      }

      final data = LrcParser.parse(
        syncedLrc: decoded['synced'] as String?,
        plainText: decoded['plain'] as String?,
        trackName: trackName,
        artistName: artistName,
      );
      if (data.isEmpty) {
        await _remove(prefs, key);
        return null;
      }
      return CachedLyrics(data);
    } catch (e) {
      debugPrint('[LyricsCache] read failed: $e');
      return null;
    }
  }

  Future<void> saveHit({
    required String trackName,
    required String artistName,
    required String? syncedLrc,
    required String? plainText,
  }) {
    return _write(trackName, artistName, <String, Object?>{
      'miss': false,
      'synced': syncedLrc,
      'plain': plainText,
    });
  }

  Future<void> saveMiss(String trackName, String artistName) {
    return _write(trackName, artistName, <String, Object?>{'miss': true});
  }

  Future<void> _write(
    String trackName,
    String artistName,
    Map<String, Object?> body,
  ) async {
    if (normalize(trackName).isEmpty) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      await _migrate(prefs);

      final key = buildKey(trackName, artistName);
      final payload = <String, Object?>{
        'v': 2,
        'id': _buildId(trackName, artistName),
        'ts': DateTime.now().millisecondsSinceEpoch,
        ...body,
      };
      await prefs.setString(key, jsonEncode(payload));
      await _touch(prefs, key);
    } catch (e) {
      debugPrint('[LyricsCache] write failed: $e');
    }
  }

  Future<void> _touch(SharedPreferences prefs, String key) async {
    final index =
        List<String>.of(prefs.getStringList(_indexKey) ?? const <String>[]);
    index.remove(key);
    index.add(key);
    while (index.length > _maxEntries) {
      final oldest = index.removeAt(0);
      await prefs.remove(oldest);
    }
    await prefs.setStringList(_indexKey, index);
  }

  Future<void> _remove(SharedPreferences prefs, String key) async {
    await prefs.remove(key);
    final index = prefs.getStringList(_indexKey);
    if (index != null && index.contains(key)) {
      final updated = List<String>.of(index)..remove(key);
      await prefs.setStringList(_indexKey, updated);
    }
  }

  /// One-time removal of v1 entries, whose keys could collide for non-Latin
  /// titles and therefore may hold lyrics for the wrong song.
  Future<void> _migrate(SharedPreferences prefs) async {
    if (_migrated) return;
    _migrated = true;
    if (prefs.getBool(_migratedKey) ?? false) return;

    for (final key in prefs.getKeys().toList()) {
      if (key.startsWith('lyrics_') && !key.startsWith(_prefix)) {
        await prefs.remove(key);
      }
    }
    await prefs.setBool(_migratedKey, true);
  }
}
