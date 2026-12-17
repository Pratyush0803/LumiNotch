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
class AudioSpectrumService extends ValueNotifier<List<double>> {
  AudioSpectrumService._() : super(const []);
  static final AudioSpectrumService instance = AudioSpectrumService._();

  static const EventChannel _eventChannel =
      EventChannel('com.notchnook/audio_visualizer');

  StreamSubscription<dynamic>? _subscription;
  Timer? _release;
  ValueListenable<List<double>> get spectrum => this;

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    _release?.cancel();
    if (_subscription != null ||
        defaultTargetPlatform != TargetPlatform.windows) {
      return;
    }
    try {
      _subscription = _eventChannel.receiveBroadcastStream().listen(
        (dynamic event) {
          if (event is List) {
            final bands = event.map((e) => (e as num).toDouble()).toList();
            value = bands;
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

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (!hasListeners && _subscription != null) {
      // Absorb transient detachments during a panel transition.
      _release?.cancel();
      _release = Timer(const Duration(milliseconds: 300), () {
        _subscription?.cancel();
        _subscription = null;
        value = const [];
      });
    }
  }

  @override
  void dispose() {
    _release?.cancel();
    _subscription?.cancel();
    _subscription = null;
    super.dispose();
  }
}
