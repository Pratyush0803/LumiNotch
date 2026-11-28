import 'dart:async';
import 'dart:math' as math;
import '../domain/update_models.dart';
import 'update_service.dart';

/// Simulates the whole flow so the UI can be tested without a server.
class FakeUpdateService implements UpdateService {
  @override
  Future<UpdateInfo?> check() async {
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    return const UpdateInfo(
      version: '1.1.0',
      sizeBytes: 42 * 1024 * 1024,
      notes: [
        'Smooth auto-scrolling hover lyrics with faded edges',
        'Lock for floating lyrics desktop overlay',
        'Smoother hover peek and spring animations',
        'In-app GitHub Releases auto-updater',
        'Bug fixes and speed improvements',
      ],
      downloadUrl: 'https://github.com/Pratyush0803/NotchNook/releases',
      assetName: 'NotchNook-Windows-x64.zip',
    );
  }

  @override
  Stream<int> download(UpdateInfo info, {int startAt = 0}) async* {
    var done = startAt;
    const chunk = 500 * 1024;
    while (done < info.sizeBytes) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      done = math.min(info.sizeBytes, done + chunk);
      yield done;
    }
  }

  @override
  Stream<InstallEvent> install(UpdateInfo info) async* {
    for (var p = 0; p <= 100; p += 5) {
      await Future<void>.delayed(const Duration(milliseconds: 80));
      final stage = p < 30
          ? 'Verifying package'
          : p < 65
              ? 'Extracting files'
              : p < 90
                  ? 'Replacing app files'
                  : 'Finishing up';
      yield InstallEvent(stage, p / 100);
    }
  }

  @override
  Future<void> restart() async {}
}
