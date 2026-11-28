import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../settings/state/settings_notifier.dart';
import 'clock_formatter.dart';

class ClockNotifier extends StateNotifier<DateTime> {
  ClockNotifier({required bool showSeconds})
      : _showSeconds = showSeconds,
        super(DateTime.now()) {
    _startTimer();
  }

  bool _showSeconds;
  bool _isPaused = false;
  Timer? _initialAlignmentTimer;
  Timer? _periodicTimer;

  void updateShowSeconds(bool showSeconds) {
    if (_showSeconds == showSeconds) return;
    _showSeconds = showSeconds;
    if (!_isPaused) {
      _restartTimer();
    }
  }

  void pause() {
    if (_isPaused) return;
    _isPaused = true;
    _cancelTimers();
  }

  void resume() {
    if (!_isPaused) return;
    _isPaused = false;
    state = DateTime.now();
    _startTimer();
  }

  void _cancelTimers() {
    _initialAlignmentTimer?.cancel();
    _initialAlignmentTimer = null;
    _periodicTimer?.cancel();
    _periodicTimer = null;
  }

  void _restartTimer() {
    _cancelTimers();
    _startTimer();
  }

  void _startTimer() {
    if (_isPaused) return;
    final now = DateTime.now();
    final delay = ClockFormatter.durationUntilNextTick(
      now,
      showSeconds: _showSeconds,
    );

    _initialAlignmentTimer = Timer(delay, () {
      if (!mounted || _isPaused) return;
      state = DateTime.now();

      final interval = _showSeconds
          ? const Duration(seconds: 1)
          : const Duration(minutes: 1);

      _periodicTimer = Timer.periodic(interval, (_) {
        if (!mounted || _isPaused) return;
        state = DateTime.now();
      });
    });
  }

  @override
  void dispose() {
    _cancelTimers();
    super.dispose();
  }
}

final clockProvider = StateNotifierProvider<ClockNotifier, DateTime>((ref) {
  final showSeconds = ref.watch(
    settingsProvider.select((s) => s.clockShowSeconds),
  );
  final notifier = ClockNotifier(showSeconds: showSeconds);

  ref.listen<bool>(
    settingsProvider.select((s) => s.clockShowSeconds),
    (_, next) => notifier.updateShowSeconds(next),
  );

  return notifier;
});
