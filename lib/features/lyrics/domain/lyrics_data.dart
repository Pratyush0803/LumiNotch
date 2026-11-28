import 'package:flutter/foundation.dart';
import 'lyric_line.dart';

@immutable
class LyricsData {
  final bool isSynced;
  final List<LyricLine> lines;
  final String plainText;
  final String trackName;
  final String artistName;

  const LyricsData({
    required this.isSynced,
    this.lines = const [],
    this.plainText = '',
    required this.trackName,
    required this.artistName,
  });

  static const LyricsData empty = LyricsData(
    isSynced: false,
    lines: [],
    plainText: '',
    trackName: '',
    artistName: '',
  );

  bool get isEmpty => !isSynced && plainText.isEmpty;
  bool get isNotEmpty => !isEmpty;

  /// Binary search for active lyric line given playback position + user offset
  int findActiveLineIndex(Duration position, [int offsetMs = 0]) {
    if (lines.isEmpty) return -1;

    final targetMs = position.inMilliseconds + offsetMs;
    if (targetMs < lines.first.timestamp.inMilliseconds) {
      return 0;
    }

    int low = 0;
    int high = lines.length - 1;
    int result = 0;

    while (low <= high) {
      final mid = (low + high) >> 1;
      final lineMs = lines[mid].timestamp.inMilliseconds;

      if (lineMs <= targetMs) {
        result = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }

    return result;
  }
}
