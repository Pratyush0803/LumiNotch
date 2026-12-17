import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:palette_generator_master/palette_generator_master.dart';

import '../domain/media_state.dart';
import '../../lyrics/data/lrclib_service.dart';
import 'artwork_fallback_service.dart';
import 'media_service.dart';

/// Bridges the native Windows media manager (GSMTC) to Dart.
///
/// Events are applied synchronously and in order. The only asynchronous step
/// (dominant-colour extraction) is applied afterwards and discarded if the
/// artwork changed in the meantime, so out-of-order events cannot overwrite
/// newer state.
class WindowsMediaService implements MediaService {
  static const MethodChannel _methodChannel =
      MethodChannel('com.notchnook/media');
  static const EventChannel _eventChannel =
      EventChannel('com.notchnook/media_events');

  final StreamController<MediaState> _stateController =
      StreamController<MediaState>.broadcast();
  final StreamController<Duration> _positionController =
      StreamController<Duration>.broadcast();
  StreamSubscription<dynamic>? _eventSubscription;
  Timer? _positionTimer;

  MediaState _state = MediaState.empty;
  Duration _basePosition = Duration.zero;
  DateTime _baseTime = DateTime.now();
  bool _disposed = false;

  final bool online;
  WindowsMediaService({required this.online}) {
    _init();
  }

  void _init() {
    _eventSubscription = _eventChannel.receiveBroadcastStream().listen(
      _handleEvent,
      onError: (Object err) {
        debugPrint('[WindowsMediaService] Event error: $err');
      },
    );
    getCurrentState();
  }

  @override
  Stream<MediaState> get mediaStream => _stateController.stream;

  @override
  Stream<Duration> get positionStream => _positionController.stream;

  @override
  MediaState get currentState => _state;

  @override
  Duration get position {
    if (!_state.isPlaying) return _basePosition;
    var p = _basePosition + DateTime.now().difference(_baseTime);
    final d = _state.duration;
    if (d > Duration.zero && p > d) p = d;
    return p;
  }

  @override
  Future<MediaState> getCurrentState() async {
    try {
      final result = await _methodChannel.invokeMethod<Object?>('getMediaState');
      if (result is Map && !_disposed) {
        _applyMap(result.cast<Object?, Object?>());
      }
    } on PlatformException catch (e) {
      debugPrint('[WindowsMediaService] getMediaState failed: ${e.code}');
    } on MissingPluginException {
      debugPrint('[WindowsMediaService] native media channel missing');
    }
    return _state;
  }

  void _handleEvent(dynamic event) {
    if (_disposed) return;
    if (event is Map) {
      _applyMap(event.cast<Object?, Object?>());
    }
  }

  void _applyMap(Map<Object?, Object?> map) {
    final bool rawHasMedia = map['hasMedia'] as bool? ?? false;
    final String rawTitle = map['title'] as String? ?? '';
    final String rawArtist = map['artist'] as String? ?? '';
    final String album = map['album'] as String? ?? '';
    final bool isPlaying = map['isPlaying'] as bool? ?? false;
    final int durationMs = (map['durationMs'] as num?)?.toInt() ?? 0;
    final int positionMs = (map['positionMs'] as num?)?.toInt() ?? 0;
    final String sourceApp = map['sourceApp'] as String? ?? '';
    final int hash = (map['artworkHash'] as num?)?.toInt() ?? 0;

    final (parsedTrack, parsedArtist) =
        LrclibService.parseArtistAndTitle(rawTitle, rawArtist);
    final String title = parsedTrack.isNotEmpty ? parsedTrack : rawTitle;
    final String artist = parsedArtist.isNotEmpty ? parsedArtist : rawArtist;

    final lowerSource = sourceApp.toLowerCase();
    final bool isBrowser = lowerSource.contains('brave') ||
        lowerSource.contains('chrome') ||
        lowerSource.contains('edge') ||
        lowerSource.contains('firefox') ||
        lowerSource.contains('opera') ||
        lowerSource.contains('browser');

    Uint8List? incoming;
    final rawBytes = map['artworkBytes'];
    if (rawBytes is Uint8List) {
      incoming = rawBytes;
    } else if (rawBytes is List) {
      incoming = Uint8List.fromList(rawBytes.cast<int>());
    }

    // Artwork: the native side only sends bytes when the hash changes, so
    // keep the existing bytes (same object => no re-decode) otherwise.
    Uint8List? bytes = _state.artworkBytes;
    Color? color = _state.dominantColor;
    bool needsPalette = false;

    final trackKey = '$artist\u001f$title';
    if (_customArtworkBytes != null && _customArtworkTrack == trackKey) {
      // Use the verified online album artwork rather than browser icons
      bytes = _customArtworkBytes;
      color = _customDominantColor ?? _state.dominantColor;
    } else if (isBrowser) {
      // For browsers (Brave, Chrome, Edge), the GSMTC thumbnail is the browser executable icon.
      // Filter out browser application icons; show vinyl fallback until real album art loads.
      bytes = null;
      color = null;
    } else if (hash == 0) {
      bytes = null;
      color = null;
    } else if (hash != _state.artworkHash || bytes == null) {
      if (incoming != null && incoming.isNotEmpty) {
        bytes = incoming;
        needsPalette = true;
      } else {
        // New hash but no bytes delivered: don't show stale artwork.
        bytes = null;
        color = null;
      }
    }

    final bool hasMedia = rawHasMedia && (title.isNotEmpty || isPlaying);

    final next = MediaState(
      hasMedia: hasMedia,
      title: title,
      artist: artist,
      album: album,
      artworkBytes: bytes,
      artworkHash: bytes == null ? 0 : hash,
      duration: Duration(milliseconds: durationMs),
      isPlaying: isPlaying,
      sourceApp: sourceApp,
      dominantColor: color,
    );

    _basePosition = hasMedia ? Duration(milliseconds: positionMs) : Duration.zero;
    _baseTime = DateTime.now();

    final bool changed = next != _state;
    _state = next;
    if (changed) _stateController.add(next);
    _positionController.add(position);
    _syncPositionTimer();

    if (needsPalette && bytes != null) {
      _extractPalette(hash, bytes);
    }
    if (online && hasMedia && title.isNotEmpty && (bytes == null || isBrowser || bytes.length <= 4096)) {
      _triggerArtworkFallback(title, artist);
    }
  }

  Uint8List? _customArtworkBytes;
  Color? _customDominantColor;
  String _customArtworkTrack = '';
  String _lastOnlineArtworkTrack = '';

  Future<void> _triggerArtworkFallback(String title, String artist) async {
    final trackKey = '$artist\u001f$title';
    if (_lastOnlineArtworkTrack == trackKey) return;
    _lastOnlineArtworkTrack = trackKey;

    final onlineBytes = await ArtworkFallbackService.instance.fetchArtwork(
      track: title,
      artist: artist,
    );
    if (onlineBytes != null && onlineBytes.isNotEmpty && !_disposed) {
      if (_state.title == title && _state.artist == artist) {
        final newHash = onlineBytes.length ^ onlineBytes[0];
        _customArtworkBytes = onlineBytes;
        _customArtworkTrack = trackKey;

        _state = _state.copyWith(
          artworkBytes: onlineBytes,
          artworkHash: newHash,
        );
        _stateController.add(_state);
        _extractPalette(newHash, onlineBytes);
      }
    }
  }

  Future<void> _extractPalette(int hash, Uint8List bytes) async {
    Color? color;
    try {
      final palette = await PaletteGeneratorMaster.fromImageProvider(
        MemoryImage(bytes),
        size: const Size(96, 96),
        maximumColorCount: 8,
      );
      color = palette.vibrantColor?.color ??
          palette.dominantColor?.color ??
          palette.lightVibrantColor?.color;
    } catch (e) {
      debugPrint('[WindowsMediaService] Palette extraction failed: $e');
    }

    // Discard if the service was disposed or the artwork changed meanwhile.
    if (_disposed || _state.artworkHash != hash) return;
    if (_customArtworkBytes != null && _customArtworkTrack == '${_state.artist}\u001f${_state.title}') {
      _customDominantColor = color;
    }
    if (color == _state.dominantColor) return;

    _state = color == null
        ? _state.copyWith(clearDominantColor: true)
        : _state.copyWith(dominantColor: color);
    _stateController.add(_state);
  }

  /// Emits the extrapolated position while playing. Stops when paused.
  void _syncPositionTimer() {
    _positionTimer?.cancel();
    _positionTimer = null;
    if (_disposed || !_state.isPlaying || !_state.hasMedia) return;

    _positionTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (_disposed) return;
      _positionController.add(position);
    });
  }

  Future<void> _invoke(String method, [Object? arguments]) async {
    try {
      await _methodChannel.invokeMethod<Object?>(method, arguments);
    } on PlatformException catch (e) {
      // "no_session" is normal when nothing is playing.
      if (e.code != 'no_session') {
        debugPrint('[WindowsMediaService] $method failed: ${e.code} ${e.message}');
      }
    } on MissingPluginException {
      debugPrint('[WindowsMediaService] $method: native channel missing');
    }
  }

  @override
  Future<void> play() async {
    _state = _state.copyWith(isPlaying: true);
    _stateController.add(_state);
    _syncPositionTimer();
    await _invoke('play');
  }

  @override
  Future<void> pause() async {
    _state = _state.copyWith(isPlaying: false);
    _stateController.add(_state);
    _syncPositionTimer();
    await _invoke('pause');
  }

  @override
  Future<void> togglePlayPause() async {
    final nextPlaying = !_state.isPlaying;
    _state = _state.copyWith(isPlaying: nextPlaying);
    _stateController.add(_state);
    _syncPositionTimer();
    await _invoke('togglePlayPause');
  }

  @override
  Future<void> next() => _invoke('next');

  @override
  Future<void> previous() => _invoke('previous');

  @override
  Future<void> seek(Duration position) async {
    final duration = _state.duration;
    var target = position < Duration.zero ? Duration.zero : position;
    if (duration > Duration.zero && target > duration) target = duration;

    // Optimistic local update so the UI doesn't wait for the round-trip.
    _basePosition = target;
    _baseTime = DateTime.now();
    _positionController.add(target);

    await _invoke('seek', <String, Object?>{'positionMs': target.inMilliseconds});
  }

  @override
  void dispose() {
    _disposed = true;
    _positionTimer?.cancel();
    _eventSubscription?.cancel();
    _stateController.close();
    _positionController.close();
  }
}
