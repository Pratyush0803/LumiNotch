import '../../settings/domain/app_settings.dart';

/// Pure formatting and timing helper for the clock & date display.
class ClockFormatter {
  ClockFormatter._();

  static const List<String> _weekdays = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static const List<String> _months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// Formats [time] according to [format] (12-hour or 24-hour).
  static String formatTime(
    DateTime time, {
    required ClockFormat format,
    bool showSeconds = false,
  }) {
    final minuteStr = time.minute.toString().padLeft(2, '0');
    final secondsStr =
        showSeconds ? ':${time.second.toString().padLeft(2, '0')}' : '';

    if (format == ClockFormat.h12) {
      final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
      return '$hour:$minuteStr$secondsStr';
    } else {
      final hourStr = time.hour.toString().padLeft(2, '0');
      return '$hourStr:$minuteStr$secondsStr';
    }
  }

  /// Formats the date string according to [mode] (day of week, date, or off).
  static String formatDate(DateTime time, {required DateMode mode}) {
    switch (mode) {
      case DateMode.day:
        final index = (time.weekday - 1).clamp(0, 6);
        return _weekdays[index];
      case DateMode.date:
        final monthIndex = (time.month - 1).clamp(0, 11);
        return '${_months[monthIndex]} ${time.day}';
      case DateMode.off:
        return '';
    }
  }

  /// Calculates the duration to sleep until the next boundary tick.
  /// When [showSeconds] is true, aligns to the next second boundary.
  /// When [showSeconds] is false, aligns to the exact minute boundary.
  static Duration durationUntilNextTick(
    DateTime time, {
    bool showSeconds = false,
  }) {
    if (showSeconds) {
      final ms = 1000 - time.millisecond;
      return Duration(milliseconds: ms <= 0 ? 1000 : ms);
    } else {
      final ms = (60 - time.second) * 1000 - time.millisecond;
      return Duration(milliseconds: ms <= 0 ? 60000 : ms);
    }
  }
}
