import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart' show immutable;

/// Immutable snapshot of the current media session.
///
/// Playback position is deliberately NOT part of this state. It changes
/// several times per second and is exposed through `positionProvider`
/// instead, so widgets that don't display it are never rebuilt by it.
@immutable
class MediaState {
  final bool hasMedia;
  final String title;
  final String artist;
  final String album;
  final Uint8List? artworkBytes;

  /// Hash of the artwork reported by the native side (0 = no artwork).
  final int artworkHash;
  final Duration duration;
  final bool isPlaying;
  final String sourceApp;
  final Color? dominantColor;

  const MediaState({
    this.hasMedia = false,
    this.title = '',
    this.artist = '',
    this.album = '',
    this.artworkBytes,
    this.artworkHash = 0,
    this.duration = Duration.zero,
    this.isPlaying = false,
    this.sourceApp = '',
    this.dominantColor,
  });

  static const MediaState empty = MediaState();

  MediaState copyWith({
    bool? hasMedia,
    String? title,
    String? artist,
    String? album,
    Uint8List? artworkBytes,
    int? artworkHash,
    Duration? duration,
    bool? isPlaying,
    String? sourceApp,
    Color? dominantColor,
    bool clearArtwork = false,
    bool clearDominantColor = false,
  }) {
    return MediaState(
      hasMedia: hasMedia ?? this.hasMedia,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      artworkBytes: clearArtwork ? null : (artworkBytes ?? this.artworkBytes),
      artworkHash: clearArtwork ? 0 : (artworkHash ?? this.artworkHash),
      duration: duration ?? this.duration,
      isPlaying: isPlaying ?? this.isPlaying,
      sourceApp: sourceApp ?? this.sourceApp,
      dominantColor:
          clearDominantColor ? null : (dominantColor ?? this.dominantColor),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MediaState &&
          runtimeType == other.runtimeType &&
          hasMedia == other.hasMedia &&
          title == other.title &&
          artist == other.artist &&
          album == other.album &&
          artworkHash == other.artworkHash &&
          duration == other.duration &&
          isPlaying == other.isPlaying &&
          sourceApp == other.sourceApp &&
          dominantColor == other.dominantColor;

  @override
  int get hashCode => Object.hash(
        hasMedia,
        title,
        artist,
        album,
        artworkHash,
        duration,
        isPlaying,
        sourceApp,
        dominantColor,
      );
}
