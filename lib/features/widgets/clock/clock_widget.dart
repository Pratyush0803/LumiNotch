import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../settings/state/settings_notifier.dart';
import 'clock_formatter.dart';
import 'clock_notifier.dart';

/// Compact clock & date widget designed for the closed notch slot.
class ClockDateWidget extends ConsumerWidget {
  final double scale;

  const ClockDateWidget({
    super.key,
    this.scale = 1.0,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider);
    final settings = ref.watch(settingsProvider);

    final timeStr = ClockFormatter.formatTime(
      now,
      format: settings.clockFormat,
      showSeconds: settings.clockShowSeconds,
    );
    final dateStr = ClockFormatter.formatDate(
      now,
      mode: settings.dateMode,
    );

    final fontSize = 13.0 * scale;
    final dateFontSize = 11.5 * scale;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          timeStr,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: fontSize,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
        ),
        if (dateStr.isNotEmpty) ...[
          SizedBox(width: 4 * scale),
          Text(
            dateStr,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: dateFontSize,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ],
    );
  }
}
