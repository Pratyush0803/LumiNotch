import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../media/data/audio_spectrum_service.dart';
import '../../media/domain/media_state.dart';
import '../../media/presentation/audio_visualizer.dart';
import '../../media/state/media_notifier.dart';
import '../../modules/impl/battery_module.dart';
import '../../settings/domain/app_settings.dart';
import '../../settings/state/settings_notifier.dart';
import '../../widgets/clock/clock_widget.dart';
import 'notch_center_banner.dart';

/// Richer closed notch view with left and right configurable status slots
/// flanking the central music banner / brand mark.
class ClosedNotchView extends ConsumerWidget {
  final double scale;

  const ClosedNotchView({
    super.key,
    this.scale = 1.0,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final media = ref.watch(mediaProvider);
    final battery = ref.watch(batteryProvider);

    final leftWidget = _buildSlotWidget(
      slot: settings.closedLeft,
      isRightSlot: false,
      settings: settings,
      media: media,
      battery: battery,
    );

    final rightWidget = _buildSlotWidget(
      slot: settings.closedRight,
      isRightSlot: true,
      settings: settings,
      media: media,
      battery: battery,
    );

    final hasLeft = leftWidget != null;
    final hasRight = rightWidget != null;
    final isMediaActive =
        media.hasMedia && (media.isPlaying || media.title.isNotEmpty);
    final centerBanner = NotchCenterBanner(scale: scale, media: media);

    Widget content;
    if (hasLeft && hasRight) {
      // 2 slots active: symmetric 3-column layout (220px)
      content = Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: leftWidget,
            ),
          ),
          centerBanner,
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: rightWidget,
            ),
          ),
        ],
      );
    } else if (!hasLeft && hasRight) {
      // Only right slot active (e.g. left set to Nothing or no battery on desktop):
      if (isMediaActive) {
        // Music is playing: show compact Apple Dynamic Island music pill
        // (Album Art on the left, Visualizer on the right at 120px)
        content = Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            centerBanner,
            rightWidget,
          ],
        );
      } else {
        // Idle/no media: center the badge and right widget together with balanced gap
        content = Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              centerBanner,
              SizedBox(width: 8.0 * scale),
              rightWidget,
            ],
          ),
        );
      }
    } else if (hasLeft && !hasRight) {
      // Only left slot active:
      if (isMediaActive) {
        content = Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            leftWidget,
            centerBanner,
          ],
        );
      } else {
        content = Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              leftWidget,
              SizedBox(width: 8.0 * scale),
              centerBanner,
            ],
          ),
        );
      }
    } else {
      // Neither slot active (both set to Nothing):
      if (isMediaActive) {
        // Still playing music: show music pill with Album Art + Visualizer
        content = Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            centerBanner,
            _buildVisualizer(media, settings),
          ],
        );
      } else {
        // Pure minimal camera cutout badge
        content = Center(child: centerBanner);
      }
    }

    final padH = (hasLeft && hasRight ? 14.0 : 16.0) * scale;

    return SizedBox.expand(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: padH),
        child: content,
      ),
    );
  }

  Widget? _buildSlotWidget({
    required ClosedSlotType slot,
    required bool isRightSlot,
    required AppSettings settings,
    required MediaState media,
    required BatteryState battery,
  }) {
    // Default behavior for right slot: if configured as clockDate, automatically
    // switch to the music visualizer while media is actively playing.
    if (isRightSlot &&
        slot == ClosedSlotType.clockDate &&
        settings.visualizerStyle != VisualizerStyle.off &&
        media.hasMedia &&
        media.isPlaying) {
      return _buildVisualizer(media, settings);
    }

    switch (slot) {
      case ClosedSlotType.battery:
        return _buildBattery(battery, settings.batteryShowPercentage);
      case ClosedSlotType.clockDate:
        return ClockDateWidget(scale: scale);
      case ClosedSlotType.visualizer:
        return _buildVisualizer(media, settings);
      case ClosedSlotType.weather:
        return _buildWeather(settings);
      case ClosedSlotType.nothing:
        return null;
    }
  }

  Widget? _buildBattery(BatteryState battery, bool showPercentage) {
    if (!battery.hasBattery) return null;
    final pct = battery.percentage;
    final isCharging = battery.isCharging;
    final low = pct < 20;

    final Color color = (isCharging || pct >= 20)
        ? const Color(0xFF34C759)
        : Colors.redAccent;

    final icon = isCharging
        ? Icons.battery_charging_full_rounded
        : (low
        ? Icons.battery_alert_rounded
        : (pct >= 80
        ? Icons.battery_full_rounded
        : (pct >= 40
        ? Icons.battery_5_bar_rounded
        : Icons.battery_2_bar_rounded)));

    final iconSize = 15.0 * scale;
    final fontSize = 12.5 * scale;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon, size: iconSize, color: color),
        if (showPercentage) ...[
          SizedBox(width: 4 * scale),
          Text(
            '$pct%',
            style: TextStyle(
              color: color,
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.2,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildVisualizer(MediaState media, AppSettings settings) {
    final barColor = AppColors.resolveAccent(
      dominantColor: media.dominantColor,
      accentMode: settings.accentMode,
    );
    return RepaintBoundary(
      child: AudioVisualizer(
        isPlaying: media.isPlaying,
        barColor: barColor,
        height: 14.0 * scale,
        barWidth: 2.2 * scale,
        style: settings.visualizerStyle,
        spectrum: AudioSpectrumService.instance.spectrum,
      ),
    );
  }

  Widget _buildWeather(AppSettings settings) {
    // Weather placeholder for Phase 1 (full Open-Meteo in Phase 3)
    final iconSize = 14.0 * scale;
    final fontSize = 12.0 * scale;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(Icons.wb_sunny_rounded, size: iconSize, color: AppColors.accentDefault),
        SizedBox(width: 3 * scale),
        Text(
          '--°',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: fontSize,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}