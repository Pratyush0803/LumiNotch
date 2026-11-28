import 'package:flutter_test/flutter_test.dart';
import 'package:notchnook/features/lyrics/data/lrclib_service.dart';

void main() {
  group('LrclibService Title & Artist Parsing Tests', () {
    test('cleans common YouTube and browser noise', () {
      expect(
        LrclibService.cleanTrackTitle('Faded (Official Music Video) - YouTube'),
        equals('Faded'),
      );
      expect(
        LrclibService.cleanTrackTitle('Yellow (Official Video)'),
        equals('Yellow'),
      );
      expect(
        LrclibService.cleanTrackTitle('Starboy (Lyric Video)'),
        equals('Starboy'),
      );
      expect(
        LrclibService.cleanTrackTitle('Blinding Lights [Official Audio]'),
        equals('Blinding Lights'),
      );
      expect(
        LrclibService.cleanTrackTitle('Bohemian Rhapsody - Remastered 2011 - Google Chrome'),
        equals('Bohemian Rhapsody'),
      );
      expect(
        LrclibService.cleanTrackTitle('Someone Like You - Brave'),
        equals('Someone Like You'),
      );
    });

    test('parseArtistAndTitle splits Artist - Track when artist is empty or YouTube', () {
      final (t1, a1) = LrclibService.parseArtistAndTitle(
        'Coldplay - Yellow (Official Video)',
        '',
      );
      expect(a1, equals('Coldplay'));
      expect(t1, equals('Yellow'));

      final (t2, a2) = LrclibService.parseArtistAndTitle(
        'Adele – Hello',
        'YouTube',
      );
      expect(a2, equals('Adele'));
      expect(t2, equals('Hello'));

      final (t3, a3) = LrclibService.parseArtistAndTitle(
        'Faded',
        'Alan Walker - Topic',
      );
      expect(a3, equals('Alan Walker'));
      expect(t3, equals('Faded'));

      final (t4, a4) = LrclibService.parseArtistAndTitle(
        'David Kushner - Daylight (Official Music Video)',
        'DavidKushnerVEVO',
      );
      expect(a4, equals('David Kushner'));
      expect(t4, equals('Daylight'));
    });

    test('parseArtistAndTitle preserves existing explicit artist if valid', () {
      final (track, artist) = LrclibService.parseArtistAndTitle(
        'Viva La Vida (Official Video)',
        'Coldplay',
      );
      expect(artist, equals('Coldplay'));
      expect(track, equals('Viva La Vida'));
    });
  });
}
