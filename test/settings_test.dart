import 'package:flutter_test/flutter_test.dart';
import 'package:notchnook/features/settings/domain/app_settings.dart';

void main() {
  group('AppSettings', () {
    test('default values are sane', () {
      const s = AppSettings();
      expect(s.mediaEnabled, isTrue);
      expect(s.batteryEnabled, isTrue);
      expect(s.triggerOnHover, isTrue);
      expect(s.doubleTapToHide, isTrue);
      expect(s.hideInFullscreen, isTrue);
      expect(s.autoCollapseDelayMs, equals(900));
      expect(s.lyricsOffsetMs, equals(0));
      expect(s.launchAtStartup, isFalse);
      expect(s.accentMode, equals('artwork'));
      expect(s.closedLeft, equals(ClosedSlotType.battery));
      expect(s.closedRight, equals(ClosedSlotType.clockDate));
      expect(s.batteryShowPercentage, isTrue);
      expect(s.clockFormat, equals(ClockFormat.h12));
      expect(s.dateMode, equals(DateMode.day));
      expect(s.clockShowSeconds, isFalse);
      expect(s.notchScale, equals(100));
      expect(s.scaleFactor, closeTo(1.0, 0.001));
      expect(s.targetDisplay, equals('primary'));
      expect(s.weatherEnabled, isFalse);
      expect(s.weatherCity, isEmpty);
      expect(s.weatherLat, equals(0.0));
      expect(s.weatherLon, equals(0.0));
      expect(s.weatherUnit, equals('celsius'));
      expect(s.showAudioDevice, isTrue);
    });

    test('scaleFactor scales proportionally with notchScale', () {
      const s60 = AppSettings(notchScale: 60);
      expect(s60.scaleFactor, closeTo(0.6, 0.001));

      const s100 = AppSettings(notchScale: 100);
      expect(s100.scaleFactor, closeTo(1.0, 0.001));

      const s120 = AppSettings(notchScale: 120);
      expect(s120.scaleFactor, closeTo(1.2, 0.001));

      const s160 = AppSettings(notchScale: 160);
      expect(s160.scaleFactor, closeTo(1.6, 0.001));
    });

    test('sanitized clamps out-of-range values', () {
      const bad = AppSettings(
        notchScale: 200,
        autoCollapseDelayMs: 100,
        lyricsOffsetMs: 5000,
        weatherLat: 150.0,
        weatherLon: -300.0,
        weatherUnit: 'kelvin',
        accentMode: 'neon_unknown',
        targetDisplay: '   ',
      );
      final clean = bad.sanitized();

      expect(clean.notchScale, equals(AppSettings.maxNotchScale));
      expect(clean.autoCollapseDelayMs, equals(AppSettings.minCollapseDelayMs));
      expect(clean.lyricsOffsetMs, equals(AppSettings.maxLyricsOffsetMs));
      expect(clean.weatherLat, equals(90.0));
      expect(clean.weatherLon, equals(-180.0));
      expect(clean.weatherUnit, equals('celsius'));
      expect(clean.accentMode, equals('artwork'));
      expect(clean.targetDisplay, equals('primary'));
    });

    test('sanitized preserves valid values', () {
      const valid = AppSettings(
        notchScale: 85,
        autoCollapseDelayMs: 1200,
        lyricsOffsetMs: -250,
        weatherLat: 37.7749,
        weatherLon: -122.4194,
        weatherUnit: 'fahrenheit',
        accentMode: 'emerald',
        targetDisplay: 'display_2',
      );
      final clean = valid.sanitized();

      expect(clean.notchScale, equals(85));
      expect(clean.autoCollapseDelayMs, equals(1200));
      expect(clean.lyricsOffsetMs, equals(-250));
      expect(clean.weatherLat, closeTo(37.7749, 0.0001));
      expect(clean.weatherLon, closeTo(-122.4194, 0.0001));
      expect(clean.weatherUnit, equals('fahrenheit'));
      expect(clean.accentMode, equals('emerald'));
      expect(clean.targetDisplay, equals('display_2'));
    });

    test('copyWith updates specified fields only', () {
      const original = AppSettings();
      final updated = original.copyWith(
        notchScale: 110,
        closedLeft: ClosedSlotType.clockDate,
        closedRight: ClosedSlotType.visualizer,
        clockFormat: ClockFormat.h24,
      );

      expect(updated.notchScale, equals(110));
      expect(updated.closedLeft, equals(ClosedSlotType.clockDate));
      expect(updated.closedRight, equals(ClosedSlotType.visualizer));
      expect(updated.clockFormat, equals(ClockFormat.h24));
      // Unchanged fields remain intact
      expect(updated.dateMode, equals(original.dateMode));
      expect(updated.mediaEnabled, equals(original.mediaEnabled));
    });

    test('equality and hashCode work correctly', () {
      const a = AppSettings(notchScale: 90, closedLeft: ClosedSlotType.weather);
      const b = AppSettings(notchScale: 90, closedLeft: ClosedSlotType.weather);
      const c = AppSettings(notchScale: 95, closedLeft: ClosedSlotType.weather);

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
    });

    test('enum parsing with fallback works reliably', () {
      expect(
        ClosedSlotType.fromString('battery', ClosedSlotType.nothing),
        equals(ClosedSlotType.battery),
      );
      expect(
        ClosedSlotType.fromString('invalid', ClosedSlotType.nothing),
        equals(ClosedSlotType.nothing),
      );
      expect(
        ClosedSlotType.fromString(null, ClosedSlotType.clockDate),
        equals(ClosedSlotType.clockDate),
      );

      expect(
        ClockFormat.fromString('h24', ClockFormat.h12),
        equals(ClockFormat.h24),
      );
      expect(
        ClockFormat.fromString('bad', ClockFormat.h12),
        equals(ClockFormat.h12),
      );

      expect(
        DateMode.fromString('date', DateMode.day),
        equals(DateMode.date),
      );
      expect(
        DateMode.fromString(null, DateMode.day),
        equals(DateMode.day),
      );

      expect(
        VisualizerStyle.fromString('wave', VisualizerStyle.mirror),
        equals(VisualizerStyle.wave),
      );
      expect(
        VisualizerStyle.fromString('invalid', VisualizerStyle.mirror),
        equals(VisualizerStyle.mirror),
      );
      expect(
        VisualizerStyle.fromString(null, VisualizerStyle.pulse),
        equals(VisualizerStyle.pulse),
      );
    });

    test('recommendedScaleForDisplayWidth calculates optimal scales for various displays', () {
      expect(AppSettings.recommendedScaleForDisplayWidth(1366), equals(75));
      expect(AppSettings.recommendedScaleForDisplayWidth(1600), equals(85));
      expect(AppSettings.recommendedScaleForDisplayWidth(1920), equals(100));
      expect(AppSettings.recommendedScaleForDisplayWidth(2560), equals(125));
      expect(AppSettings.recommendedScaleForDisplayWidth(3840), equals(140));
    });
  });
}
