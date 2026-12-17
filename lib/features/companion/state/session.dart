import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum Workspace { player, lyrics, focus, shelf, clips, system, agenda }

final workspaceProvider = StateProvider<Workspace?>((ref) => null);

class Session {
  const Session({this.minutes = 25, this.seconds = 0, this.running = false});
  final int minutes;
  final int seconds;
  final bool running;
  bool get watch => minutes == 0;
  bool get done => !watch && seconds >= minutes * 60;
  bool get active => running || seconds > 0;
  double get progress => watch ? (seconds % 60) / 60 : seconds / (minutes * 60);
  String get label {
    final n = watch ? seconds : minutes * 60 - seconds;
    return '${(n ~/ 60).toString().padLeft(2, '0')}:${(n % 60).toString().padLeft(2, '0')}';
  }
}

// Sample elapsed time instead of counting callbacks. A busy UI can't stretch a session.
class SessionController extends StateNotifier<Session> {
  SessionController({DateTime Function()? now})
      : _now = now ?? DateTime.now,
        super(const Session());
  final DateTime Function() _now;
  Timer? _timer;
  Duration _elapsed = Duration.zero;
  late DateTime _start;

  void reset([int? minutes]) {
    _timer?.cancel();
    _elapsed = Duration.zero;
    state = Session(minutes: minutes ?? state.minutes);
  }

  void toggle() {
    if (state.running) {
      _timer?.cancel();
      _sample(false);
      return;
    }
    if (state.done) reset();
    _start = _now();
    _sample(true);
  }

  void _sample(bool running) {
    final elapsed = _elapsed + _now().difference(_start);
    final limit = state.watch ? 359999 : state.minutes * 60;
    final seconds = elapsed.inSeconds.clamp(0, limit);
    running = running && seconds < limit;
    if (!running) _elapsed = elapsed;
    state = Session(minutes: state.minutes, seconds: seconds, running: running);
    if (running) {
      _timer = Timer(
          Duration(milliseconds: 1000 - elapsed.inMilliseconds % 1000),
          () => _sample(true));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

final sessionProvider = StateNotifierProvider<SessionController, Session>(
    (ref) => SessionController());
