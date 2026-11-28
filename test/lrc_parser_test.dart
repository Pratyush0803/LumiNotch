import 'package:flutter_test/flutter_test.dart';
import 'package:notchnook/features/lyrics/data/lrc_parser.dart';
import 'package:notchnook/features/lyrics/domain/lyrics_data.dart';

LyricsData parse(String lrc) => LrcParser.parse(
      syncedLrc: lrc,
      plainText: null,
      trackName: 't',
      artistName: 'a',
    );

void main() {
  group('LrcParser', () {
    test('parses basic timestamps in ms', () {
      final data = parse('[00:12.34]Hello\n[01:05.5]World');
      expect(data.isSynced, isTrue);
      expect(data.lines.length, 2);
      expect(data.lines[0].timestamp, const Duration(milliseconds: 12340));
      expect(data.lines[0].text, 'Hello');
      expect(data.lines[1].timestamp, const Duration(milliseconds: 65500));
    });

    test('expands multiple timestamps on one line', () {
      final data = parse('[00:10.00][00:20.00]Chorus');
      expect(data.lines.map((l) => l.timestamp.inSeconds), [10, 20]);
      expect(data.lines.every((l) => l.text == 'Chorus'), isTrue);
    });

    test('supports colon fraction separator', () {
      final data = parse('[00:05:50]Line');
      expect(data.lines.single.timestamp, const Duration(milliseconds: 5500));
    });

    test('applies [offset:] tag (positive = earlier)', () {
      final data = parse('[offset:+500]\n[00:10.00]Line');
      expect(data.lines.single.timestamp, const Duration(milliseconds: 9500));
    });

    test('clamps shifted timestamps at zero', () {
      final data = parse('[offset:+5000]\n[00:01.00]Line');
      expect(data.lines.single.timestamp, Duration.zero);
    });

    test('strips enhanced-LRC word tags', () {
      final data = parse('[00:10.00]<00:10.00>Hel<00:10.40>lo');
      expect(data.lines.single.text, 'Hello');
    });

    test('keeps empty lines as instrumental markers', () {
      final data = parse('[00:10.00]Line\n[00:20.00]');
      expect(data.lines.length, 2);
      expect(data.lines[1].text, '');
    });

    test('sorting is stable for equal timestamps', () {
      final data = parse('[00:05.00]a\n[00:05.00]b\n[00:05.00]c');
      expect(data.lines.map((l) => l.text), ['a', 'b', 'c']);
    });

    test('handles CRLF and ignores metadata/garbage', () {
      final data = parse('[ar:Someone]\r\n[00:01.00]One\r\nnot a lyric\r\n');
      expect(data.lines.length, 1);
      expect(data.lines.single.text, 'One');
    });

    test('rejects invalid seconds', () {
      final data = parse('[00:75.00]Bad\n[00:10.00]Good');
      expect(data.lines.length, 1);
      expect(data.lines.single.text, 'Good');
    });

    test('falls back to plain text when nothing is synced', () {
      final data = LrcParser.parse(
        syncedLrc: 'no timestamps here',
        plainText: 'just words',
        trackName: 't',
        artistName: 'a',
      );
      expect(data.isSynced, isFalse);
      expect(data.plainText, 'just words');
    });
  });

  group('LyricsData.findActiveLineIndex', () {
    final data = parse('[00:10.00]a\n[00:20.00]b\n[00:30.00]c');

    test('before first line returns 0', () {
      expect(data.findActiveLineIndex(const Duration(seconds: 1)), 0);
    });

    test('picks the last line at or before the position', () {
      expect(data.findActiveLineIndex(const Duration(seconds: 20)), 1);
      expect(data.findActiveLineIndex(const Duration(milliseconds: 29999)), 1);
      expect(data.findActiveLineIndex(const Duration(seconds: 99)), 2);
    });

    test('applies the offset', () {
      expect(
        data.findActiveLineIndex(const Duration(seconds: 19), 1000),
        1,
      );
    });
  });
}
