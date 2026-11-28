import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../domain/media_state.dart';

/// A sleek music banner widget used across the notch, lyrics view, and media panels.
/// Displays high-fidelity album artwork with rounded corners and subtle glow when available,
/// and a rich stylized vinyl/album art banner (with gradient derived from dominant color)
/// instead of a bare generic music note icon when artwork is unavailable or loading.
class MusicBanner extends StatelessWidget {
  final double size;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final MediaState? media;
  final Uint8List? artworkBytes;
  final Color? dominantColor;
  final bool showGlow;
  final Widget? placeholder;

  const MusicBanner({
    super.key,
    this.size = 32.0,
    this.width,
    this.height,
    this.borderRadius,
    this.media,
    this.artworkBytes,
    this.dominantColor,
    this.showGlow = false,
    this.placeholder,
  });

  @override
  Widget build(BuildContext context) {
    final w = width ?? size;
    final h = height ?? size;
    final radius = borderRadius ?? BorderRadius.circular(size * 0.22);
    final bytes = artworkBytes ?? media?.artworkBytes;
    final rawAccent = dominantColor ?? media?.dominantColor ?? AppColors.accentDefault;
    final accent = AppColors.ensureVisibleAccent(rawAccent);

    if (bytes != null && bytes.isNotEmpty) {
      return Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (showGlow)
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.35),
                      blurRadius: size * 0.35,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
            ),
          ClipRRect(
            borderRadius: radius,
            child: Container(
              width: w,
              height: h,
              decoration: BoxDecoration(
                color: const Color(0xFF14141A),
                borderRadius: radius,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.16),
                  width: 0.8,
                ),
              ),
              child: Image.memory(
                bytes,
                width: w,
                height: h,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
                gaplessPlayback: true,
                cacheWidth: (w * 2).toInt().clamp(64, 512),
              ),
            ),
          ),
        ],
      );
    }

    if (placeholder != null) {
      return SizedBox(width: w, height: h, child: placeholder);
    }

    // Stylized album vinyl music banner fallback (no generic music note)
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        if (showGlow)
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: radius,
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.28),
                    blurRadius: size * 0.32,
                    spreadRadius: 0.5,
                  ),
                ],
              ),
            ),
          ),
        _AlbumArtBannerFallback(
          size: size,
          width: w,
          height: h,
          radius: radius,
          accent: accent,
        ),
      ],
    );
  }
}

class _AlbumArtBannerFallback extends StatelessWidget {
  final double size;
  final double width;
  final double height;
  final BorderRadius radius;
  final Color accent;

  const _AlbumArtBannerFallback({
    required this.size,
    required this.width,
    required this.height,
    required this.radius,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: 0.65),
            const Color(0xFF1E1E28),
            const Color(0xFF111116),
          ],
          stops: const [0.0, 0.55, 1.0],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.18),
          width: 0.8,
        ),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Subtle ambient vinyl grooves
            CustomPaint(
              size: Size(width, height),
              painter: _VinylBannerPainter(accent: accent),
            ),
            // Center vinyl label / disc hub
            Container(
              width: size * 0.38,
              height: size * 0.38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withValues(alpha: 0.85),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.45),
                    blurRadius: 4,
                  ),
                ],
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.35),
                  width: 0.6,
                ),
              ),
              child: Center(
                child: Container(
                  width: size * 0.12,
                  height: size * 0.12,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFF0D0D12),
                  ),
                ),
              ),
            ),
            // Diagonal light reflection sheen
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withValues(alpha: 0.14),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.5],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VinylBannerPainter extends CustomPainter {
  final Color accent;

  const _VinylBannerPainter({required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final minDim = size.width < size.height ? size.width : size.height;
    final maxRadius = minDim / 2;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6
      ..color = Colors.white.withValues(alpha: 0.10);

    for (double r = maxRadius * 0.52; r < maxRadius * 0.90; r += maxRadius * 0.13) {
      canvas.drawCircle(center, r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _VinylBannerPainter oldDelegate) =>
      oldDelegate.accent != accent;
}
