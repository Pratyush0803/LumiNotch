import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../media/domain/media_state.dart';
import '../../media/state/media_notifier.dart';
import '../../settings/state/settings_notifier.dart';
import '../data/lrclib_service.dart';
import '../domain/lyrics_data.dart';

@immutable
class LyricsState {
  final bool isLoading;
  final LyricsData? lyrics;
  final int activeLineIndex;
  final String? errorMessage;

  const LyricsState({
    this.isLoading = false,
    this.lyrics,
    this.activeLineIndex = 0,
    this.errorMessage,
  });

  /// Same lyrics, different active line. (There is intentionally no generic
  /// copyWith: with `??` semantics it can never clear lyrics or errors.)
  LyricsState withActiveLine(int index) => LyricsState(
        isLoading: isLoading,
        lyrics: lyrics,
        activeLineIndex: index,
        errorMessage: errorMessage,
      );
}

class LyricsNotifier extends StateNotifier<LyricsState> {
  LyricsNotifier(this._service, {int offsetMs = 0, this.online = true})
      : _offsetMs = offsetMs,
        super(const LyricsState());

  final bool online;
  final LrclibService _service;
  int _offsetMs;
  Duration _position = Duration.zero;

  String _trackKey = '';
  int _requestSeq = 0;
  String _failedKey = '';
  DateTime? _failedAt;

  void setOffset(int offsetMs) {
    if (offsetMs == _offsetMs) return;
    _offsetMs = offsetMs;
    _recomputeActiveLine();
  }

  void onPosition(Duration position) {
    _position = position;
    _recomputeActiveLine();
  }

  void onMediaChanged(MediaState media) {
    final hasTrack = media.hasMedia && media.title.isNotEmpty;

    if (!online) {
      state = const LyricsState(errorMessage:'Online lookup is off in Settings');
      return;
    }
    if (!hasTrack) {
      // Forget the track so replaying the same song fetches again.
      _trackKey = '';
      _requestSeq++;
      if (state.lyrics != null || state.isLoading || state.errorMessage != null) {
        state = const LyricsState();
      }
      return;
    }

    final key = '${media.artist}\u001f${media.title}';
    if (key == _trackKey) return;

    // After a network failure, don't retry the same track more than every 30s.
    final failedAt = _failedAt;
    if (key == _failedKey &&
        failedAt != null &&
        DateTime.now().difference(failedAt) < const Duration(seconds: 30)) {
      return;
    }

    _load(media, key);
  }

  void retry(MediaState media) {
    if (!online || !media.hasMedia || media.title.isEmpty) return;
    final key = '${media.artist}\u001f${media.title}';
    _failedKey = '';
    _failedAt = null;
    _trackKey = '';
    _load(media, key);
  }

  Future<void> _load(MediaState media, String key) async {
    _trackKey = key;
    final seq = ++_requestSeq;
    state = const LyricsState(isLoading: true);

    final result = await _service.fetchLyrics(
      trackName: media.title,
      artistName: media.artist,
      albumName: media.album,
      durationSeconds: media.duration.inSeconds,
    );

    // A newer track (or "no media") superseded this request.
    if (!mounted || seq != _requestSeq) return;

    final data = result.data;
    if (data != null && data.isNotEmpty) {
      _failedKey = '';
      state = LyricsState(
        lyrics: data,
        activeLineIndex: data.findActiveLineIndex(_position, _offsetMs),
      );
    } else if (result.failed) {
      _trackKey = '';
      _failedKey = key;
      _failedAt = DateTime.now();
      state = const LyricsState(errorMessage: "Couldn't load lyrics");
    } else {
      state = const LyricsState(errorMessage: 'No lyrics found');
    }
  }

  void _recomputeActiveLine() {
    final lyrics = state.lyrics;
    if (lyrics == null || !lyrics.isSynced) return;

    final index = lyrics.findActiveLineIndex(_position, _offsetMs);
    if (index != state.activeLineIndex) {
      state = state.withActiveLine(index);
    }
  }
}

final lrclibServiceProvider = Provider<LrclibService>((ref) {
  final service = LrclibService();
  ref.onDispose(service.dispose);
  return service;
});

/// Created eagerly by the notch shell so lyrics are fetched (and cached) as
/// soon as a track starts, not only when the Lyrics tab is first opened.
final lyricsProvider =
    StateNotifierProvider<LyricsNotifier, LyricsState>((ref) {
  final service = ref.watch(lrclibServiceProvider);
  final notifier = LyricsNotifier(
    service,
    online:ref.watch(settingsProvider.select((s)=>s.onlineLookup)),
    offsetMs: ref.read(settingsProvider).lyricsOffsetMs,
  );

  ref.listen<int>(
    settingsProvider.select((s) => s.lyricsOffsetMs),
    (_, next) => notifier.setOffset(next),
  );
  ref.listen<MediaState>(
    mediaProvider,
    (_, next) => notifier.onMediaChanged(next),
  );
  ref.listen<Duration>(
    positionProvider,
    (_, next) => notifier.onPosition(next),
  );

  // `ref.listen` does not fire for the value that already exists, so push
  // the current media/position once the provider has finished building.
  Future<void>.microtask(() {
    if (!notifier.mounted) return;
    notifier.onPosition(ref.read(positionProvider));
    notifier.onMediaChanged(ref.read(mediaProvider));
  });

  return notifier;
});
