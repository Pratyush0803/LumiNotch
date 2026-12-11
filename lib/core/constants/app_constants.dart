import 'package:flutter/material.dart';
import '../../features/notch/state/notch_mode.dart';

/// Single source of truth for app identity.
/// As per requirements: "APP_NAME = NotchNook. Use this single constant everywhere:
/// window title, tray tooltip, executable and bundle name, package name, settings header,
/// and the launch-at-startup entry."
const String kAppName = 'LumiNotch';

/// App version used in network User-Agent strings. Keep in sync with pubspec.yaml.
const String kAppVersion = '1.1.1';

/// Notch and Nook dimensional states.
/// All sizes go through [sizeFor] and [radiusFor] using [scaleFactor] (60% to 120%).
class NotchDimensions {
  NotchDimensions._();

  static const double minScale = 0.5;
  static const double maxScale = 1.6;

  /// Original minimal idle pill dimensions (only camera hardware pill, no content)
  static const double idleWidth = 85.0;
  static const double idleHeight = 36.0;
  static const double idleRadiusValue = 18.0;
  static const Radius idleBottomRadius = Radius.circular(idleRadiusValue);
  static const Size idleSize = Size(idleWidth, idleHeight);

  /// Original richer closed notch dimensions (camera pill + left/right status slots)
  static const double richIdleWidth = 220.0;
  static const double singleSlotIdleWidth = 115.0;
  static const double richIdleHeight = 36.0;
  static const double richIdleRadiusValue = 18.0;
  static const Radius richIdleBottomRadius = Radius.circular(richIdleRadiusValue);
  static const Size richIdleSize = Size(richIdleWidth, richIdleHeight);

  /// Minimal camera bezel notch dimensions used when Floating Lyrics is active
  /// (~125x20 matching the physical laptop camera cutout).
  static const double minimalIdleWidth = 125.0;
  static const double minimalIdleHeight = 20.0;
  static const double minimalIdleRadiusValue = 10.0;
  static const Radius minimalIdleBottomRadius = Radius.circular(minimalIdleRadiusValue);
  static const Size minimalIdleSize = Size(minimalIdleWidth, minimalIdleHeight);
  static const double minimalTopWingRadiusValue = 8.0;

  /// Compact activity dimensions (mini equalizer / battery plug HUD)
  static const double compactWidth = 260.0;
  static const double compactHeight = 42.0;
  static const double compactRadiusValue = 20.0;
  static const Radius compactBottomRadius = Radius.circular(compactRadiusValue);
  static const Size compactSize = Size(compactWidth, compactHeight);

  /// Expanded media nook (controls, progress, synced lyrics beside it)
  static const double mediaWidth = 520.0;
  static const double mediaHeight = 220.0;
  static const double mediaRadiusValue = 24.0;
  static const Radius mediaBottomRadius = Radius.circular(mediaRadiusValue);
  static const Size mediaSize = Size(mediaWidth, mediaHeight);

  /// Large nook panel (multi-module, settings)
  static const double largeWidth = 520.0;
  static const double largeHeight = 300.0;
  static const double largeRadiusValue = 26.0;
  static const Radius largeBottomRadius = Radius.circular(largeRadiusValue);
  static const Size largeSize = Size(largeWidth, largeHeight);

  /// Hidden notch dimensions (double-tap to hide/show, and Floating Lyrics mode)
  /// Uses the exact same smooth black curve design as the closed notch.
  static const double sliverWidth = 125.0;
  static const double sliverHeight = 15.0;
  static const double sliverRadiusValue = 9.0;
  static const double sliverTopWingRadius = 6.0;
  static const Radius sliverBottomRadius = Radius.circular(sliverRadiusValue);
  static const Size sliverSize = Size(sliverWidth, sliverHeight);

  /// Hover peek dimensions (widens and shows current lyric line + visualizer)
  static const double hoverPeekWidth = 400.0;
  static const double hoverPeekHeight = 38.0;
  static const double hoverPeekRadiusValue = 18.0;
  static const Radius hoverPeekBottomRadius = Radius.circular(hoverPeekRadiusValue);
  static const Size hoverPeekSize = Size(hoverPeekWidth, hoverPeekHeight);

  /// Top wing / concave fillet radius that smoothly merges the notch into the top panel.
  static const double topWingRadiusValue = 12.0;

  /// Calculates the scaled top wing radius.
  static double topWingRadius({double scale = 1.0}) {
    final factor = scale.clamp(minScale, maxScale);
    return topWingRadiusValue * factor;
  }

  /// Calculates the scaled size for any [NotchMode].
  static Size sizeFor(
    NotchMode mode, {
    double scale = 1.0,
    int? activeSlots,
    bool hasClosedContent = true,
  }) {
    final factor = scale.clamp(minScale, maxScale);
    switch (mode) {
      case NotchMode.hidden:
        return Size(sliverWidth * factor, sliverHeight * factor);
      case NotchMode.idle:
        double baseW;
        if (activeSlots != null) {
          baseW = activeSlots >= 2
              ? richIdleWidth
              : (activeSlots == 1 ? singleSlotIdleWidth : idleWidth);
        } else {
          baseW = hasClosedContent ? richIdleWidth : idleWidth;
        }
        final double baseH = (activeSlots != null ? activeSlots > 0 : hasClosedContent)
            ? richIdleHeight
            : idleHeight;
        return Size(baseW * factor, baseH * factor);
      case NotchMode.hoverPeek:
        return Size(hoverPeekWidth * factor, hoverPeekHeight * factor);
      case NotchMode.compact:
        return Size(compactWidth * factor, compactHeight * factor);
      case NotchMode.expandedMedia:
        return Size(mediaWidth * factor, mediaHeight * factor);
      case NotchMode.largePanel:
        return Size(largeWidth * factor, largeHeight * factor);
    }
  }

  /// Calculates the scaled bottom corner radius for any [NotchMode].
  static Radius radiusFor(
    NotchMode mode, {
    double scale = 1.0,
    int? activeSlots,
    bool hasClosedContent = true,
  }) {
    final factor = scale.clamp(minScale, maxScale);
    switch (mode) {
      case NotchMode.hidden:
        return Radius.circular(sliverRadiusValue * factor);
      case NotchMode.idle:
        final bool hasContent = activeSlots != null ? (activeSlots > 0) : hasClosedContent;
        final r = (hasContent ? richIdleRadiusValue : idleRadiusValue) * factor;
        return Radius.circular(r);
      case NotchMode.hoverPeek:
        return Radius.circular(hoverPeekRadiusValue * factor);
      case NotchMode.compact:
        return Radius.circular(compactRadiusValue * factor);
      case NotchMode.expandedMedia:
        return Radius.circular(mediaRadiusValue * factor);
      case NotchMode.largePanel:
        return Radius.circular(largeRadiusValue * factor);
    }
  }

  /// Size for the minimal camera bezel notch used during floating lyrics mode.
  static Size minimalIdleSizeScaled({double scale = 1.0}) {
    final factor = scale.clamp(minScale, maxScale);
    return Size(minimalIdleWidth * factor, minimalIdleHeight * factor);
  }

  /// Radius for the minimal camera bezel notch used during floating lyrics mode.
  static Radius minimalIdleRadiusScaled({double scale = 1.0}) {
    final factor = scale.clamp(minScale, maxScale);
    return Radius.circular(minimalIdleRadiusValue * factor);
  }

  /// Top wing radius for the minimal camera bezel notch used during floating lyrics mode.
  static double minimalTopWingRadius({double scale = 1.0}) {
    final factor = scale.clamp(minScale, maxScale);
    return minimalTopWingRadiusValue * factor;
  }
}
