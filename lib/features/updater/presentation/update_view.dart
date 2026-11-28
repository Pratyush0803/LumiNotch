import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../domain/update_models.dart';
import '../state/update_notifier.dart';

class UpdateView extends ConsumerWidget {
  final Color accent;

  const UpdateView({
    super.key,
    required this.accent,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(updateProvider);
    final notifier = ref.read(updateProvider.notifier);
    final isFakeService = ref.watch(useFakeUpdateServiceProvider);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: const Color(0x1AFFFFFF),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.system_update_alt_rounded,
                    size: 15,
                    color: accent,
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'Software Update',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              // Simulation / Live mode indicator
              GestureDetector(
                onTap: () {
                  ref.read(useFakeUpdateServiceProvider.notifier).state =
                      !isFakeService;
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: isFakeService
                        ? const Color(0x33FFB300)
                        : const Color(0x18FFFFFF),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    isFakeService ? 'Demo Mode' : 'GitHub Live',
                    style: TextStyle(
                      color: isFakeService
                          ? const Color(0xFFFFD54F)
                          : const Color(0x88FFFFFF),
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Dynamic Body based on status
          _buildStatusBody(context, state, notifier, accent),
        ],
      ),
    );
  }

  Widget _buildStatusBody(
    BuildContext context,
    UpdateState state,
    UpdateNotifier notifier,
    Color accent,
  ) {
    switch (state.status) {
      case UpdateStatus.upToDate:
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'NotchNook is up to date',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  state.lastChecked != null
                      ? 'Last checked: ${_formatTime(state.lastChecked!)}'
                      : 'Version $kAppVersion',
                  style: const TextStyle(
                    color: Color(0x88FFFFFF),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            _buildButton(
              label: 'Check Now',
              accent: accent,
              onPressed: notifier.check,
            ),
          ],
        );

      case UpdateStatus.checking:
        return Row(
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: accent,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Checking for updates on GitHub...',
              style: TextStyle(
                color: Color(0xCCFFFFFF),
                fontSize: 12,
              ),
            ),
          ],
        );

      case UpdateStatus.available:
        final info = state.info;
        if (info == null) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Version ${info.version} available',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  info.formattedSize,
                  style: const TextStyle(
                    color: Color(0x88FFFFFF),
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
            if (info.notes.isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                constraints: const BoxConstraints(maxHeight: 70),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0x0EFFFFFF),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: ListView(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  children: info.notes.map((note) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 1.5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('• ', style: TextStyle(color: accent, fontSize: 11)),
                          Expanded(
                            child: Text(
                              note,
                              style: const TextStyle(
                                color: Color(0xBBFFFFFF),
                                fontSize: 11,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _buildButton(
                  label: 'Later',
                  isMuted: true,
                  accent: accent,
                  onPressed: notifier.dismiss,
                ),
                const SizedBox(width: 8),
                _buildButton(
                  label: 'Update Now',
                  accent: accent,
                  onPressed: notifier.download,
                ),
              ],
            ),
          ],
        );

      case UpdateStatus.downloading:
        final percent = (state.downloadProgress * 100).toStringAsFixed(0);
        final eta = state.eta;
        final etaText = eta != null ? 'ETA: ${eta.inSeconds}s' : '';
        final speedText = state.formattedSpeed;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Downloading update ($percent%)',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  [speedText, etaText].where((s) => s.isNotEmpty).join(' • '),
                  style: const TextStyle(
                    color: Color(0x88FFFFFF),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: state.downloadProgress,
                backgroundColor: const Color(0x22FFFFFF),
                color: accent,
                minHeight: 5,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _buildButton(
                  label: 'Cancel',
                  isMuted: true,
                  accent: accent,
                  onPressed: notifier.cancel,
                ),
                const SizedBox(width: 8),
                _buildButton(
                  label: 'Pause',
                  accent: accent,
                  onPressed: notifier.pause,
                ),
              ],
            ),
          ],
        );

      case UpdateStatus.paused:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Download paused',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: state.downloadProgress,
                backgroundColor: const Color(0x22FFFFFF),
                color: const Color(0x88FFFFFF),
                minHeight: 5,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _buildButton(
                  label: 'Cancel',
                  isMuted: true,
                  accent: accent,
                  onPressed: notifier.cancel,
                ),
                const SizedBox(width: 8),
                _buildButton(
                  label: 'Resume',
                  accent: accent,
                  onPressed: notifier.resume,
                ),
              ],
            ),
          ],
        );

      case UpdateStatus.ready:
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Update verified & ready',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            _buildButton(
              label: 'Install Now',
              accent: accent,
              onPressed: notifier.installNow,
            ),
          ],
        );

      case UpdateStatus.installing:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              state.installStage.isNotEmpty ? state.installStage : 'Installing...',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: state.installProgress,
                backgroundColor: const Color(0x22FFFFFF),
                color: accent,
                minHeight: 5,
              ),
            ),
          ],
        );

      case UpdateStatus.installed:
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Update installed!',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            _buildButton(
              label: 'Restart Now',
              accent: accent,
              onPressed: notifier.restart,
            ),
          ],
        );

      case UpdateStatus.error:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              state.error ?? 'An update error occurred.',
              style: const TextStyle(
                color: Color(0xFFFF8A80),
                fontSize: 11.5,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _buildButton(
                  label: 'Dismiss',
                  isMuted: true,
                  accent: accent,
                  onPressed: notifier.cancel,
                ),
                const SizedBox(width: 8),
                _buildButton(
                  label: 'Retry',
                  accent: accent,
                  onPressed: notifier.retry,
                ),
              ],
            ),
          ],
        );
    }
  }

  Widget _buildButton({
    required String label,
    required Color accent,
    required VoidCallback onPressed,
    bool isMuted = false,
  }) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
        decoration: BoxDecoration(
          color: isMuted ? const Color(0x18FFFFFF) : accent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isMuted ? const Color(0xCCFFFFFF) : Colors.black,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  static String _formatTime(DateTime dt) {
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$hour:$minute $period';
  }
}
