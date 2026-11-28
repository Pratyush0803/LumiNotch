import '../domain/media_state.dart';

abstract class MediaService {
  /// Emits whenever track metadata, artwork, duration or play state changes.
  /// Does NOT emit for plain position ticks (see [positionStream]).
  Stream<MediaState> get mediaStream;

  /// Emits the (locally extrapolated) playback position while playing, and on
  /// every native update or seek.
  Stream<Duration> get positionStream;

  /// Latest known media state.
  MediaState get currentState;

  /// Current playback position, extrapolated from the last native update.
  Duration get position;

  /// Fetch the latest snapshot of media state from the OS.
  Future<MediaState> getCurrentState();

  Future<void> play();
  Future<void> pause();
  Future<void> togglePlayPause();
  Future<void> next();
  Future<void> previous();
  Future<void> seek(Duration position);

  /// Dispose any resources/timers.
  void dispose();
}
