import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Official NotchNook Logo Pack Brand Colors
  static const Color brandCoral = Color(0xFFFF5A3C);
  static const Color notchBlack = Color(0xFF000000);
  static const Color brandWhite = Color(0xFFFFFFFF);

  static const Color notchBorder = Color(0x22FFFFFF);
  static const Color notchGlow = Color(0x25FF5A3C);
  static const Color sensorDot = Color(0xFF131317);
  static const Color cameraLens = Color(0xFF0D121F);
  static const Color cameraReflection = Color(0x44FF5A3C);

  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0x99FFFFFF);
  static const Color textMuted = Color(0x66FFFFFF);

  static const Color accentDefault = brandCoral;

  /// Ensures an accent or artwork color has sufficient contrast and vibrancy
  /// against the dark notch background.
  static Color ensureVisibleAccent(Color color) {
    final hsl = HSLColor.fromColor(color);
    // If lightness is too dark, lift it so it clearly pops on black.
    final lightness = hsl.lightness < 0.52 ? 0.65 : (hsl.lightness > 0.90 ? 0.85 : hsl.lightness);
    final saturation = hsl.saturation < 0.35 ? 0.65 : hsl.saturation;
    return hsl.withLightness(lightness).withSaturation(saturation).toColor();
  }

  /// Resolves the effective accent color based on user setting and optional artwork color.
  static Color resolveAccent({
    Color? dominantColor,
    String accentMode = 'artwork',
  }) {
    switch (accentMode) {
      case 'coral':
        return brandCoral;
      case 'blue':
        return const Color(0xFF0A84FF);
      case 'emerald':
        return const Color(0xFF34C759);
      case 'purple':
        return const Color(0xFFBF5AF2);
      case 'artwork':
      default:
        return ensureVisibleAccent(dominantColor ?? brandCoral);
    }
  }
}

class AppTheme {
  AppTheme._();

  static ThemeData get transparentTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: Colors.transparent,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.brandCoral,
        surface: AppColors.notchBlack,
      ),
      fontFamily: 'Segoe UI',
    );
  }
}
