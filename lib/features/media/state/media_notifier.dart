import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../settings/state/settings_notifier.dart';
import '../data/media_service.dart';
import '../data/windows_media_service.dart';
import '../domain/media_state.dart';

final mediaServiceProvider = Provider<MediaService>((ref) {
  final service = WindowsMediaService(online: ref.watch(settingsProvider.select((s)=>s.onlineLookup)));
  ref.onDispose(service.dispose);
  return service;
});

/// Track/play-state/artwork. Does not change on position ticks.
class MediaNotifier extends StateNotifier<MediaState> {
  final MediaService _service;
  StreamSubscription<MediaState>? _subscription;

  MediaNotifier(this._service, {required bool enabled})
      : super(MediaState.empty) {
    if (enabled) {
      state = _service.currentState;
      _subscription = _service.mediaStream.listen((next) {
        if (next != state) state = next;
      });
    }
  }

  Future<void> play() => _service.play();
  Future<void> pause() => _service.pause();
  Future<void> togglePlayPause() => _service.togglePlayPause();
  Future<void> next() => _service.next();
  Future<void> previous() => _service.previous();
  Future<void> seek(Duration position) => _service.seek(position);

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

final mediaProvider = StateNotifierProvider<MediaNotifier, MediaState>((ref) {
  final service = ref.watch(mediaServiceProvider);
  final enabled = ref.watch(settingsProvider.select((s) => s.mediaEnabled));
  return MediaNotifier(service, enabled: enabled);
});

/// Playback position. Only widgets that actually show it should watch this.
class PositionNotifier extends StateNotifier<Duration> {
  final MediaService _service;
  StreamSubscription<Duration>? _subscription;

  PositionNotifier(this._service, {required bool enabled})
      : super(Duration.zero) {
    if (enabled) {
      state = _service.position;
      _subscription = _service.positionStream.listen((p) {
        if (p != state) state = p;
      });
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

final positionProvider =
    StateNotifierProvider<PositionNotifier, Duration>((ref) {
  final service = ref.watch(mediaServiceProvider);
  final enabled = ref.watch(settingsProvider.select((s) => s.mediaEnabled));
  return PositionNotifier(service, enabled: enabled);
});
