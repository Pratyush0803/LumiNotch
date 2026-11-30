import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Captures real-time audio spectrum levels from the native Windows WASAPI loopback engine.
///
/// Dispatches 12 frequency bands (0.0 to 1.0) ~35-40 times per second:
/// - Bands 0-1: Sub-bass & Kick drum beats (25 - 130 Hz)
/// - Bands 2-3: Upper bass & Snare body (130 - 480 Hz)
/// - Bands 4-6: Mids & Vocal harmonics (480 - 3200 Hz)
/// - Bands 7-11: Presence, Treble & Cymbals (3200 - 18500 Hz)
class AudioSpectrumService {
  AudioSpectrumService._();
  static final AudioSpectrumService instance = AudioSpectrumService._();

  static const EventChannel _eventChannel =
      EventChannel('com.notchnook/audio_visualizer');

  final ValueNotifier<List<double>> _spectrumNotifier =
      ValueNotifier<List<double>>(const <double>[]);

  StreamSubscription<dynamic>? _subscription;
  bool _initialized = false;

  /// Live frequency spectrum levels from Windows playback loopback.
  ValueListenable<List<double>> get spectrum {
    if (!_initialized) {
      _init();
    }
    return _spectrumNotifier;
  }

  void _init() {
    if (_initialized) return;
    _initialized = true;

    try {
      _subscription = _eventChannel.receiveBroadcastStream().listen(
        (dynamic event) {
          if (event is List) {
            final bands = event.map((e) => (e as num).toDouble()).toList();
            _spectrumNotifier.value = bands;
          }
        },
        onError: (Object error) {
          debugPrint('[AudioSpectrumService] EventChannel error: $error');
        },
      );
    } catch (e) {
      debugPrint('[AudioSpectrumService] Failed to initialize: $e');
    }
  }

  void dispose() {
    _subscription?.cancel();
    _subscription = null;
    _spectrumNotifier.dispose();
  }
}
