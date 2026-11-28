import 'package:flutter_test/flutter_test.dart';
import 'package:notchnook/features/settings/domain/app_settings.dart';
import 'package:notchnook/features/widgets/clock/clock_formatter.dart';

void main() {
  group('ClockFormatter', () {
    test('12-hour formatting produces expected outputs', () {
      final morning = DateTime(2026, 11, 27, 9, 5, 0);
      expect(
        ClockFormatter.formatTime(morning, format: ClockFormat.h12),
        equals('9:05'),
      );

      final noon = DateTime(2026, 11, 27, 12, 0, 0);
      expect(
        ClockFormatter.formatTime(noon, format: ClockFormat.h12),
        equals('12:00'),
      );

      final afternoon = DateTime(2026, 11, 27, 15, 42, 0);
      expect(
        ClockFormatter.formatTime(afternoon, format: ClockFormat.h12),
        equals('3:42'),
      );

      final midnight = DateTime(2026, 11, 27, 0, 30, 0);
      expect(
        ClockFormatter.formatTime(midnight, format: ClockFormat.h12),
        equals('12:30'),
      );
    });

    test('24-hour formatting produces zero-padded hour', () {
      final morning = DateTime(2026, 11, 27, 9, 5, 0);
      expect(
        ClockFormatter.formatTime(morning, format: ClockFormat.h24),
        equals('09:05'),
      );

      final evening = DateTime(2026, 11, 27, 21, 45, 0);
      expect(
        ClockFormatter.formatTime(evening, format: ClockFormat.h24),
        equals('21:45'),
      );

      final midnight = DateTime(2026, 11, 27, 0, 8, 0);
      expect(
        ClockFormatter.formatTime(midnight, format: ClockFormat.h24),
        equals('00:08'),
      );
    });

    test('seconds formatting appends :ss', () {
      final time = DateTime(2026, 11, 27, 14, 25, 7);
      expect(
        ClockFormatter.formatTime(
          time,
          format: ClockFormat.h12,
          showSeconds: true,
        ),
        equals('2:25:07'),
      );
      expect(
        ClockFormatter.formatTime(
          time,
          format: ClockFormat.h24,
          showSeconds: true,
        ),
        equals('14:25:07'),
      );
    });

    test('date formatting matches requested mode', () {
      // 2026-11-27 is a Friday
      final friday = DateTime(2026, 11, 27, 10, 0, 0);

      expect(
        ClockFormatter.formatDate(friday, mode: DateMode.day),
        equals('Fri'),
      );
      expect(
        ClockFormatter.formatDate(friday, mode: DateMode.date),
        equals('Nov 27'),
      );
      expect(
        ClockFormatter.formatDate(friday, mode: DateMode.off),
        equals(''),
      );
    });

    test('durationUntilNextTick aligns to minute boundary when seconds off', () {
      // At second 40, millisecond 200: 19 seconds and 800 ms remaining to next minute
      final time = DateTime(2026, 11, 27, 10, 15, 40, 200);
      final duration = ClockFormatter.durationUntilNextTick(
        time,
        showSeconds: false,
      );

      expect(duration.inMilliseconds, equals(19800));
    });

    test('durationUntilNextTick aligns to second boundary when seconds on', () {
      // At millisecond 350: 650 ms remaining to next second
      final time = DateTime(2026, 11, 27, 10, 15, 40, 350);
      final duration = ClockFormatter.durationUntilNextTick(
        time,
        showSeconds: true,
      );

      expect(duration.inMilliseconds, equals(650));
    });
  });
}
