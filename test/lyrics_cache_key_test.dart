import 'package:flutter_test/flutter_test.dart';
import 'package:notchnook/features/lyrics/data/lyrics_cache.dart';

void main() {
  group('LyricsCache.buildKey', () {
    test('non-Latin titles no longer collide', () {
      final a = LyricsCache.buildKey('तेरे बिना', 'ए. आर. रहमान');
      final b = LyricsCache.buildKey('夜に駆ける', 'YOASOBI');
      final c = LyricsCache.buildKey('Привет', 'Кино');
      expect({a, b, c}.length, 3);
    });

    test('same track with different case/punctuation shares a key', () {
      expect(
        LyricsCache.buildKey("Don't Stop", 'Artist'),
        LyricsCache.buildKey('dont stop!', 'ARTIST'),
      );
    });

    test('different tracks by the same artist differ', () {
      expect(
        LyricsCache.buildKey('One', 'Artist'),
        isNot(LyricsCache.buildKey('Two', 'Artist')),
      );
    });

    test('artist participates in the key', () {
      expect(
        LyricsCache.buildKey('Song', 'A'),
        isNot(LyricsCache.buildKey('Song', 'B')),
      );
    });

    test('normalize keeps letters, digits and combining marks of any script', () {
      expect(LyricsCache.normalize('Ab-1 क'), 'ab1क');
      // Devanagari vowel signs are combining marks and must survive.
      expect(LyricsCache.normalize('तेरे बिना'), 'तेरेबिना');
    });
  });
}
