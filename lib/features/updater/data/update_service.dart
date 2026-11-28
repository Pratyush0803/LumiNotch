import '../domain/update_models.dart';

abstract class UpdateService {
  /// Returns null when already on the latest version.
  Future<UpdateInfo?> check();

  /// Emits the TOTAL bytes downloaded so far. [startAt] lets a paused download
  /// resume (needs HTTP Range support on the server).
  Stream<int> download(UpdateInfo info, {int startAt = 0});

  /// Emits install stages. Emit progress == null if the installer can't
  /// report real progress.
  Stream<InstallEvent> install(UpdateInfo info);

  /// Launch the new version and quit the current process.
  Future<void> restart();
}
