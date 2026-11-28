import 'dart:convert';

import '../domain/lyric_line.dart';
import '../domain/lyrics_data.dart';

class LrcParser {
  LrcParser._();

  /// `[mm:ss]`, `[mm:ss.x]`, `[mm:ss.xx]`, `[mm:ss.xxx]` and `[mm:ss:xx]`.
  static final RegExp _tagRegex =
      RegExp(r'\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]');

  /// `[offset:+500]` (milliseconds). Positive values make lyrics appear sooner.
  static final RegExp _offsetRegex =
      RegExp(r'\[offset:\s*([+-]?\d+)\s*\]', caseSensitive: false);

  /// Enhanced-LRC word timestamps such as `<00:12.34>`.
  static final RegExp _wordTagRegex =
      RegExp(r'<\d{1,3}:\d{2}(?:[.:]\d{1,3})?>');

  /// Parses raw LRC text into a [LyricsData], falling back to plain text.
  static LyricsData parse({
    required String? syncedLrc,
    required String? plainText,
    required String trackName,
    required String artistName,
  }) {
    if (syncedLrc != null && syncedLrc.trim().isNotEmpty) {
      final lines = parseSynced(syncedLrc);
      if (lines.isNotEmpty) {
        return LyricsData(
          isSynced: true,
          lines: lines,
          plainText: plainText ?? '',
          trackName: trackName,
          artistName: artistName,
        );
      }
    }

    return LyricsData(
      isSynced: false,
      lines: const [],
      plainText: plainText ?? '',
      trackName: trackName,
      artistName: artistName,
    );
  }

  /// Returns timestamp-sorted lines. Sorting is stable: lines sharing a
  /// timestamp keep their original order.
  static List<LyricLine> parseSynced(String lrc) {
    final offsetMatch = _offsetRegex.firstMatch(lrc);
    final offsetMs =
        offsetMatch == null ? 0 : (int.tryParse(offsetMatch.group(1)!) ?? 0);

    final entries = <_Entry>[];
    var sequence = 0;

    for (final rawLine in const LineSplitter().convert(lrc)) {
      final line = rawLine.trimLeft();

      // Leading timestamp tags: "[00:10.00][00:20.00]text"
      final stamps = <int>[];
      var index = 0;
      while (true) {
        final match = _tagRegex.matchAsPrefix(line, index);
        if (match == null) break;

        final seconds = int.parse(match.group(2)!);
        if (seconds < 60) {
          final minutes = int.parse(match.group(1)!);
          final fraction = (match.group(3) ?? '0').padRight(3, '0');
          stamps.add(minutes * 60000 + seconds * 1000 + int.parse(fraction));
        }

        index = match.end;
        while (index < line.length && line[index] == ' ') {
          index++;
        }
      }
      if (stamps.isEmpty) continue;

      final text = line.substring(index).replaceAll(_wordTagRegex, '').trim();

      for (final stamp in stamps) {
        final shifted = stamp - offsetMs;
        entries.add(_Entry(shifted < 0 ? 0 : shifted, sequence++, text));
      }
    }

    entries.sort((a, b) {
      final byTime = a.milliseconds.compareTo(b.milliseconds);
      return byTime != 0 ? byTime : a.sequence.compareTo(b.sequence);
    });

    return [
      for (final e in entries)
        LyricLine(
          timestamp: Duration(milliseconds: e.milliseconds),
          text: e.text,
        ),
    ];
  }
}

class _Entry {
  final int milliseconds;
  final int sequence;
  final String text;

  const _Entry(this.milliseconds, this.sequence, this.text);
}
