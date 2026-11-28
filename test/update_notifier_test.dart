import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notchnook/features/updater/data/fake_update_service.dart';
import 'package:notchnook/features/updater/domain/update_models.dart';
import 'package:notchnook/features/updater/state/update_notifier.dart';

void main() {
  group('Update Models & Computed Properties', () {
    test('UpdateInfo formattedSize formats MB and KB accurately', () {
      const infoMb = UpdateInfo(
        version: '1.1.0',
        sizeBytes: 42 * 1024 * 1024,
      );
      expect(infoMb.formattedSize, '42.0 MB');

      const infoKb = UpdateInfo(
        version: '1.1.0',
        sizeBytes: 512 * 1024,
      );
      expect(infoKb.formattedSize, '512 KB');

      const infoZero = UpdateInfo(
        version: '1.1.0',
        sizeBytes: 0,
      );
      expect(infoZero.formattedSize, 'Unknown size');
    });

    test('UpdateState progress and ETA compute correctly', () {
      const info = UpdateInfo(
        version: '1.1.0',
        sizeBytes: 1000,
      );

      var state = const UpdateState(
        info: info,
        downloadedBytes: 500,
        bytesPerSecond: 250,
      );

      expect(state.downloadProgress, 0.5);
      expect(state.eta, const Duration(seconds: 2));

      state = state.copyWith(downloadedBytes: 1000);
      expect(state.downloadProgress, 1.0);
      expect(state.eta, Duration.zero);
    });
  });

  group('UpdateNotifier State Machine', () {
    test('Initial state is upToDate with empty fields', () {
      final container = ProviderContainer(
        overrides: [
          updateServiceProvider.overrideWithValue(FakeUpdateService()),
        ],
      );
      addTearDown(container.dispose);

      final state = container.read(updateProvider);
      expect(state.status, UpdateStatus.upToDate);
      expect(state.info, isNull);
      expect(state.downloadedBytes, 0);
    });

    test('check() fetches update from service and sets available status', () async {
      final container = ProviderContainer(
        overrides: [
          updateServiceProvider.overrideWithValue(FakeUpdateService()),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(updateProvider.notifier);
      final checkFuture = notifier.check();

      // Immediately enters checking status
      expect(container.read(updateProvider).status, UpdateStatus.checking);

      await checkFuture;

      final result = container.read(updateProvider);
      expect(result.status, UpdateStatus.available);
      expect(result.info?.version, '1.1.0');
      expect(result.info?.notes.isNotEmpty, isTrue);
    });

    test('download(), pause(), resume(), and cancel() update state correctly', () async {
      final container = ProviderContainer(
        overrides: [
          updateServiceProvider.overrideWithValue(FakeUpdateService()),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(updateProvider.notifier);
      await notifier.check();

      expect(container.read(updateProvider).status, UpdateStatus.available);

      // Start download
      notifier.download();
      expect(container.read(updateProvider).status, UpdateStatus.downloading);

      // Pause download
      notifier.pause();
      expect(container.read(updateProvider).status, UpdateStatus.paused);

      // Resume download
      notifier.resume();
      expect(container.read(updateProvider).status, UpdateStatus.downloading);

      // Cancel download
      notifier.cancel();
      expect(container.read(updateProvider).status, UpdateStatus.available);
      expect(container.read(updateProvider).downloadedBytes, 0);
    });

    test('dismiss() returns state to upToDate and clears info', () async {
      final container = ProviderContainer(
        overrides: [
          updateServiceProvider.overrideWithValue(FakeUpdateService()),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(updateProvider.notifier);
      await notifier.check();

      expect(container.read(updateProvider).status, UpdateStatus.available);

      notifier.dismiss();
      final state = container.read(updateProvider);
      expect(state.status, UpdateStatus.upToDate);
      expect(state.info, isNull);
    });
  });
}
