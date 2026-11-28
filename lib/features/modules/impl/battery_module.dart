import 'dart:async';
import 'dart:ffi';

import 'package:ffi/ffi.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:win32/win32.dart';

import '../../../core/theme/app_theme.dart';
import '../../settings/state/settings_notifier.dart';

enum BatteryAlert {
  none,
  chargerConnected,
  chargerDisconnected,
  batteryLow,
  batteryCritical,
  batteryFull,
}

@immutable
class BatteryState {
  /// False until the first real reading, so the shell can ignore the initial
  /// "change" from the default value.
  final bool initialized;
  final int percentage;
  final bool isCharging;
  final bool hasBattery;
  final BatteryAlert alert;

  const BatteryState({
    this.initialized = false,
    this.percentage = 100,
    this.isCharging = false,
    this.hasBattery = true,
    this.alert = BatteryAlert.none,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BatteryState &&
          initialized == other.initialized &&
          percentage == other.percentage &&
          isCharging == other.isCharging &&
          hasBattery == other.hasBattery &&
          alert == other.alert;

  @override
  int get hashCode =>
      Object.hash(initialized, percentage, isCharging, hasBattery, alert);
}

/// Polls the Windows power status with high responsiveness (<400ms latency).
/// Pre-allocates native memory to avoid heap churn.
class BatteryNotifier extends StateNotifier<BatteryState> {
  final Pointer<SYSTEM_POWER_STATUS> _status = calloc<SYSTEM_POWER_STATUS>();
  Timer? _timer;

  BatteryNotifier({required bool enabled}) : super(const BatteryState()) {
    if (enabled) {
      _poll();
      // Fast 400ms polling ensures charger connect/disconnect is detected almost instantly.
      _timer = Timer.periodic(const Duration(milliseconds: 400), (_) => _poll());
    }
  }

  void _poll() {
    try {
      if (GetSystemPowerStatus(_status) == 0) return;

      final life = _status.ref.BatteryLifePercent;
      final noBatteryFlag = (_status.ref.BatteryFlag & 128) != 0;
      final hasBattery = life != 255 && !noBatteryFlag;
      final isCharging = _status.ref.ACLineStatus == 1;
      final pct = hasBattery ? life.clamp(0, 100) : 100;

      BatteryAlert alert = BatteryAlert.none;
      if (state.initialized && hasBattery) {
        if (!state.isCharging && isCharging) {
          alert = BatteryAlert.chargerConnected;
        } else if (state.isCharging && !isCharging) {
          alert = BatteryAlert.chargerDisconnected;
        } else if (isCharging && state.percentage < 100 && pct == 100) {
          alert = BatteryAlert.batteryFull;
        } else if (!isCharging && state.percentage >= 20 && pct < 20 && pct >= 10) {
          alert = BatteryAlert.batteryLow;
        } else if (!isCharging && state.percentage >= 10 && pct < 10) {
          alert = BatteryAlert.batteryCritical;
        }
      }

      final next = BatteryState(
        initialized: true,
        percentage: pct,
        isCharging: isCharging,
        hasBattery: hasBattery,
        alert: alert,
      );
      if (next != state) state = next;

      // Desktop PC: nothing will ever change, stop waking up.
      if (!hasBattery) {
        _timer?.cancel();
        _timer = null;
      }
    } catch (e) {
      debugPrint('[Battery] poll failed: $e');
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    calloc.free(_status);
    super.dispose();
  }
}

final batteryProvider =
    StateNotifierProvider<BatteryNotifier, BatteryState>((ref) {
  final enabled = ref.watch(settingsProvider.select((s) => s.batteryEnabled));
  return BatteryNotifier(enabled: enabled);
});

/// Compact battery HUD shown briefly on plug/unplug, low battery, and full charge.
class BatteryHudView extends StatelessWidget {
  final BatteryState state;

  const BatteryHudView({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final alert = state.alert;
    final low = state.percentage < 20;

    IconData icon;
    Color color;
    String statusText;

    switch (alert) {
      case BatteryAlert.chargerConnected:
        icon = Icons.bolt_rounded;
        color = const Color(0xFF34C759);
        statusText = '• Charger Connected';
        break;
      case BatteryAlert.chargerDisconnected:
        icon = low ? Icons.battery_alert_rounded : Icons.battery_std_rounded;
        color = low ? Colors.redAccent : AppColors.textPrimary;
        statusText = '• On Battery';
        break;
      case BatteryAlert.batteryFull:
        icon = Icons.battery_charging_full_rounded;
        color = const Color(0xFF34C759);
        statusText = '• Fully Charged';
        break;
      case BatteryAlert.batteryLow:
        icon = Icons.battery_alert_rounded;
        color = Colors.orangeAccent;
        statusText = '• Battery Low (< 20%)';
        break;
      case BatteryAlert.batteryCritical:
        icon = Icons.battery_alert_rounded;
        color = Colors.redAccent;
        statusText = '• Critical Battery (< 10%)';
        break;
      case BatteryAlert.none:
        icon = state.isCharging
            ? Icons.battery_charging_full_rounded
            : (low ? Icons.battery_alert_rounded : Icons.battery_std_rounded);
        color = state.isCharging
            ? const Color(0xFF34C759)
            : (low ? Colors.redAccent : AppColors.textPrimary);
        statusText = state.isCharging ? '• Charging' : '• On battery';
        break;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10.0),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 8),
              Text(
                '${state.percentage}%',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                statusText,
                style: TextStyle(
                  color: color == AppColors.textPrimary
                      ? AppColors.textSecondary
                      : color,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
