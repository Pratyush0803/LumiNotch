import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/fake_update_service.dart';
import '../data/github_update_service.dart';
import '../data/update_service.dart';
import '../domain/update_models.dart';

/// Allows switching between live GitHub API and simulation in settings/demo.
final useFakeUpdateServiceProvider = StateProvider<bool>((ref) => false);

final updateServiceProvider = Provider<UpdateService>((ref) {
  final useFake = ref.watch(useFakeUpdateServiceProvider);
  return useFake ? FakeUpdateService() : GitHubUpdateService();
});

final updateProvider = NotifierProvider<UpdateNotifier, UpdateState>(
  UpdateNotifier.new,
);

enum UpdatePhase { check, download, install }

class UpdateNotifier extends Notifier<UpdateState> {
  StreamSubscription<int>? _download;
  StreamSubscription<InstallEvent>? _install;
  DateTime? _tickAt;
  int _tickBytes = 0;
  UpdatePhase? _failedPhase;

  UpdateService get _service => ref.read(updateServiceProvider);

  @override
  UpdateState build() {
    ref.onDispose(() {
      _download?.cancel();
      _install?.cancel();
    });
    return const UpdateState();
  }

  Future<void> check() async {
    final busy = state.status == UpdateStatus.checking ||
        state.status == UpdateStatus.downloading ||
        state.status == UpdateStatus.installing;
    if (busy) return;

    state = state.copyWith(status: UpdateStatus.checking, clearError: true);
    try {
      final info = await _service.check();
      if (info == null) {
        state = state.copyWith(
          status: UpdateStatus.upToDate,
          clearInfo: true,
          lastChecked: DateTime.now(),
        );
      } else {
        state = state.copyWith(
          status: UpdateStatus.available,
          info: info,
          downloadedBytes: 0,
          lastChecked: DateTime.now(),
        );
      }
    } catch (e) {
      _failedPhase = UpdatePhase.check;
      state = state.copyWith(
        status: UpdateStatus.error,
        error: 'Could not check for updates. Check your connection.',
      );
    }
  }

  void download() {
    final info = state.info;
    if (info == null) return;
    _startDownload(info, startAt: 0);
  }

  void _startDownload(UpdateInfo info, {required int startAt}) {
    _download?.cancel();
    _tickAt = DateTime.now();
    _tickBytes = startAt;
    state = state.copyWith(
      status: UpdateStatus.downloading,
      downloadedBytes: startAt,
      bytesPerSecond: 0,
      clearError: true,
    );

    _download = _service.download(info, startAt: startAt).listen(
      (bytes) {
        final now = DateTime.now();
        final last = _tickAt ?? now;
        final ms = now.difference(last).inMilliseconds;
        var speed = state.bytesPerSecond;

        // Smooth speed indicator so the label doesn't jitter
        if (ms >= 400) {
          final instant = (bytes - _tickBytes) * 1000 / ms;
          speed = speed == 0 ? instant : speed * 0.7 + instant * 0.3;
          _tickAt = now;
          _tickBytes = bytes;
        }
        state = state.copyWith(downloadedBytes: bytes, bytesPerSecond: speed);
      },
      onDone: () {
        if (state.status == UpdateStatus.downloading) {
          state = state.copyWith(
            status: UpdateStatus.ready,
            bytesPerSecond: 0,
          );
        }
      },
      onError: (Object e) {
        _failedPhase = UpdatePhase.download;
        state = state.copyWith(
          status: UpdateStatus.error,
          bytesPerSecond: 0,
          error: 'The download failed. Check your connection and try again.',
        );
      },
    );
  }

  void pause() {
    if (state.status != UpdateStatus.downloading) return;
    _download?.cancel();
    _download = null;
    state = state.copyWith(status: UpdateStatus.paused, bytesPerSecond: 0);
  }

  void resume() {
    final info = state.info;
    if (state.status != UpdateStatus.paused || info == null) return;
    _startDownload(info, startAt: state.downloadedBytes);
  }

  /// Cancel a download, or leave the error state.
  void cancel() {
    _download?.cancel();
    _download = null;
    state = state.copyWith(
      status: state.info == null
          ? UpdateStatus.upToDate
          : UpdateStatus.available,
      downloadedBytes: 0,
      bytesPerSecond: 0,
      clearError: true,
    );
  }

  /// Dismiss the available update for now.
  void dismiss() {
    state = state.copyWith(status: UpdateStatus.upToDate, clearInfo: true);
  }

  void installNow() {
    final info = state.info;
    if (info == null) return;
    _install?.cancel();
    state = state.copyWith(
      status: UpdateStatus.installing,
      installStage: 'Preparing',
      clearInstallProgress: true,
      clearError: true,
    );

    _install = _service.install(info).listen(
      (event) {
        state = state.copyWith(
          installStage: event.stage,
          installProgress: event.progress,
          clearInstallProgress: event.progress == null,
        );
      },
      onDone: () {
        state = state.copyWith(
          status: UpdateStatus.installed,
          clearInstallProgress: true,
        );
      },
      onError: (Object e) {
        _failedPhase = UpdatePhase.install;
        state = state.copyWith(
          status: UpdateStatus.error,
          clearInstallProgress: true,
          error: 'The installation failed. Your current version is unchanged.',
        );
      },
    );
  }

  Future<void> restart() => _service.restart();

  void retry() {
    final info = state.info;
    if (_failedPhase == UpdatePhase.install && info != null) {
      installNow();
    } else if (_failedPhase == UpdatePhase.download && info != null) {
      _startDownload(info, startAt: state.downloadedBytes);
    } else {
      check();
    }
  }
}
