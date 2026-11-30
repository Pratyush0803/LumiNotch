import 'package:flutter/foundation.dart' show immutable;

const List<String> kAccentModes = <String>[
  'coral',
  'artwork',
  'blue',
  'emerald',
  'purple',
];

/// Options for the left and right slots of the closed notch.
enum ClosedSlotType {
  battery,
  clockDate,
  visualizer,
  weather,
  nothing;

  static ClosedSlotType fromString(String? value, ClosedSlotType fallback) {
    if (value == null) return fallback;
    for (final slot in ClosedSlotType.values) {
      if (slot.name == value) return slot;
    }
    return fallback;
  }
}

/// Time format for the clock widget.
enum ClockFormat {
  h12,
  h24;

  static ClockFormat fromString(String? value, ClockFormat fallback) {
    if (value == null) return fallback;
    for (final fmt in ClockFormat.values) {
      if (fmt.name == value) return fmt;
    }
    return fallback;
  }
}

/// Date display mode for the clock widget.
enum DateMode {
  day,
  date,
  off;

  static DateMode fromString(String? value, DateMode fallback) {
    if (value == null) return fallback;
    for (final mode in DateMode.values) {
      if (mode.name == value) return mode;
    }
    return fallback;
  }
}

/// Visual style of the notch audio visualizer.
enum VisualizerStyle {
  bars,
  mirror,
  wave,
  ring,
  dots,
  pulse,
  off;

  static VisualizerStyle fromString(String? value, VisualizerStyle fallback) {
    if (value == null) return fallback;
    for (final style in VisualizerStyle.values) {
      if (style.name == value) return style;
    }
    return fallback;
  }
}

@immutable
class AppSettings {
  static const int minCollapseDelayMs = 500;
  static const int maxCollapseDelayMs = 2500;
  static const int maxLyricsOffsetMs = 1500;

  static const int minNotchScale = 50;
  static const int maxNotchScale = 160;

  /// Calculates the recommended notch scale based on display resolution and DPI.
  static int recommendedScaleForDisplayWidth(double width) {
    if (width <= 1400) return 75;
    if (width <= 1650) return 85;
    if (width <= 2100) return 100;
    if (width <= 2600) return 125;
    return 140;
  }

  // Existing settings
  final bool mediaEnabled;
  final bool batteryEnabled;
  final bool triggerOnHover;
  final bool doubleTapToHide;
  final bool hideInFullscreen;
  final int autoCollapseDelayMs;
  final int lyricsOffsetMs;
  final bool launchAtStartup;
  final String accentMode; // one of kAccentModes

  // Closed notch slots & settings
  final ClosedSlotType closedLeft;
  final ClosedSlotType closedRight;
  final bool batteryShowPercentage;

  // Clock & Date
  final ClockFormat clockFormat;
  final DateMode dateMode;
  final bool clockShowSeconds;

  // Sizing & Display
  final int notchScale; // 60% to 120%
  final String targetDisplay; // 'primary' or display ID

  // Weather
  final bool weatherEnabled;
  final String weatherCity;
  final double weatherLat;
  final double weatherLon;
  final String weatherUnit; // 'celsius' or 'fahrenheit'

  // Audio / Bluetooth
  final bool showAudioDevice;

  // Visualizer
  final VisualizerStyle visualizerStyle;

  const AppSettings({
    this.mediaEnabled = true,
    this.batteryEnabled = true,
    this.triggerOnHover = true,
    this.doubleTapToHide = true,
    this.hideInFullscreen = true,
    this.autoCollapseDelayMs = 900,
    this.lyricsOffsetMs = 0,
    this.launchAtStartup = false,
    this.accentMode = 'artwork',
    this.closedLeft = ClosedSlotType.battery,
    this.closedRight = ClosedSlotType.clockDate,
    this.batteryShowPercentage = true,
    this.clockFormat = ClockFormat.h12,
    this.dateMode = DateMode.day,
    this.clockShowSeconds = false,
    this.notchScale = 100,
    this.targetDisplay = 'primary',
    this.weatherEnabled = false,
    this.weatherCity = '',
    this.weatherLat = 0.0,
    this.weatherLon = 0.0,
    this.weatherUnit = 'celsius',
    this.showAudioDevice = true,
    this.visualizerStyle = VisualizerStyle.mirror,
  });

  /// Scale factor derived from [notchScale] (0.6 to 1.2).
  double get scaleFactor => notchScale / 100.0;

  AppSettings copyWith({
    bool? mediaEnabled,
    bool? batteryEnabled,
    bool? triggerOnHover,
    bool? doubleTapToHide,
    bool? hideInFullscreen,
    int? autoCollapseDelayMs,
    int? lyricsOffsetMs,
    bool? launchAtStartup,
    String? accentMode,
    ClosedSlotType? closedLeft,
    ClosedSlotType? closedRight,
    bool? batteryShowPercentage,
    ClockFormat? clockFormat,
    DateMode? dateMode,
    bool? clockShowSeconds,
    int? notchScale,
    String? targetDisplay,
    bool? weatherEnabled,
    String? weatherCity,
    double? weatherLat,
    double? weatherLon,
    String? weatherUnit,
    bool? showAudioDevice,
    VisualizerStyle? visualizerStyle,
  }) {
    return AppSettings(
      mediaEnabled: mediaEnabled ?? this.mediaEnabled,
      batteryEnabled: batteryEnabled ?? this.batteryEnabled,
      triggerOnHover: triggerOnHover ?? this.triggerOnHover,
      doubleTapToHide: doubleTapToHide ?? this.doubleTapToHide,
      hideInFullscreen: hideInFullscreen ?? this.hideInFullscreen,
      autoCollapseDelayMs: autoCollapseDelayMs ?? this.autoCollapseDelayMs,
      lyricsOffsetMs: lyricsOffsetMs ?? this.lyricsOffsetMs,
      launchAtStartup: launchAtStartup ?? this.launchAtStartup,
      accentMode: accentMode ?? this.accentMode,
      closedLeft: closedLeft ?? this.closedLeft,
      closedRight: closedRight ?? this.closedRight,
      batteryShowPercentage:
      batteryShowPercentage ?? this.batteryShowPercentage,
      clockFormat: clockFormat ?? this.clockFormat,
      dateMode: dateMode ?? this.dateMode,
      clockShowSeconds: clockShowSeconds ?? this.clockShowSeconds,
      notchScale: notchScale ?? this.notchScale,
      targetDisplay: targetDisplay ?? this.targetDisplay,
      weatherEnabled: weatherEnabled ?? this.weatherEnabled,
      weatherCity: weatherCity ?? this.weatherCity,
      weatherLat: weatherLat ?? this.weatherLat,
      weatherLon: weatherLon ?? this.weatherLon,
      weatherUnit: weatherUnit ?? this.weatherUnit,
      showAudioDevice: showAudioDevice ?? this.showAudioDevice,
      visualizerStyle: visualizerStyle ?? this.visualizerStyle,
    );
  }

  /// Clamps numeric values to what the UI can represent, sanitizes strings,
  /// and falls back to safe defaults for unknown values.
  AppSettings sanitized() {
    return AppSettings(
      mediaEnabled: mediaEnabled,
      batteryEnabled: batteryEnabled,
      triggerOnHover: triggerOnHover,
      doubleTapToHide: doubleTapToHide,
      hideInFullscreen: hideInFullscreen,
      autoCollapseDelayMs:
      autoCollapseDelayMs.clamp(minCollapseDelayMs, maxCollapseDelayMs),
      lyricsOffsetMs:
      lyricsOffsetMs.clamp(-maxLyricsOffsetMs, maxLyricsOffsetMs),
      launchAtStartup: launchAtStartup,
      accentMode: kAccentModes.contains(accentMode) ? accentMode : 'artwork',
      closedLeft: closedLeft,
      closedRight: closedRight,
      batteryShowPercentage: batteryShowPercentage,
      clockFormat: clockFormat,
      dateMode: dateMode,
      clockShowSeconds: clockShowSeconds,
      notchScale: notchScale.clamp(minNotchScale, maxNotchScale),
      targetDisplay: targetDisplay.trim().isEmpty ? 'primary' : targetDisplay.trim(),
      weatherEnabled: weatherEnabled,
      weatherCity: weatherCity.trim(),
      weatherLat: weatherLat.clamp(-90.0, 90.0),
      weatherLon: weatherLon.clamp(-180.0, 180.0),
      weatherUnit: weatherUnit == 'fahrenheit' ? 'fahrenheit' : 'celsius',
      showAudioDevice: showAudioDevice,
      visualizerStyle: visualizerStyle,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
          other is AppSettings &&
              mediaEnabled == other.mediaEnabled &&
              batteryEnabled == other.batteryEnabled &&
              triggerOnHover == other.triggerOnHover &&
              doubleTapToHide == other.doubleTapToHide &&
              hideInFullscreen == other.hideInFullscreen &&
              autoCollapseDelayMs == other.autoCollapseDelayMs &&
              lyricsOffsetMs == other.lyricsOffsetMs &&
              launchAtStartup == other.launchAtStartup &&
              accentMode == other.accentMode &&
              closedLeft == other.closedLeft &&
              closedRight == other.closedRight &&
              batteryShowPercentage == other.batteryShowPercentage &&
              clockFormat == other.clockFormat &&
              dateMode == other.dateMode &&
              clockShowSeconds == other.clockShowSeconds &&
              notchScale == other.notchScale &&
              targetDisplay == other.targetDisplay &&
              weatherEnabled == other.weatherEnabled &&
              weatherCity == other.weatherCity &&
              weatherLat == other.weatherLat &&
              weatherLon == other.weatherLon &&
              weatherUnit == other.weatherUnit &&
              showAudioDevice == other.showAudioDevice &&
              visualizerStyle == other.visualizerStyle;

  @override
  int get hashCode => Object.hashAll([
    mediaEnabled,
    batteryEnabled,
    triggerOnHover,
    doubleTapToHide,
    hideInFullscreen,
    autoCollapseDelayMs,
    lyricsOffsetMs,
    launchAtStartup,
    accentMode,
    closedLeft,
    closedRight,
    batteryShowPercentage,
    clockFormat,
    dateMode,
    clockShowSeconds,
    notchScale,
    targetDisplay,
    weatherEnabled,
    weatherCity,
    weatherLat,
    weatherLon,
    weatherUnit,
    showAudioDevice,
    visualizerStyle,
  ]);
}