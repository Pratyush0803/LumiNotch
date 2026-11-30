import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

/// Renders a dynamic, fluid moving color palette mesh gradient behind content.
///
/// Takes the music's dominant palette color, derives vibrant harmonic lobes,
/// and animates continuous organic waves while media is playing.
class MovingColorMesh extends StatefulWidget {
  final Color baseColor;
  final bool isPlaying;
  final Widget child;
  final BorderRadius? borderRadius;
  final double intensity;

  const MovingColorMesh({
    super.key,
    required this.baseColor,
    required this.isPlaying,
    required this.child,
    this.borderRadius,
    this.intensity = 0.55,
  });

  @override
  State<MovingColorMesh> createState() => _MovingColorMeshState();
}

class _MovingColorMeshState extends State<MovingColorMesh>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    );
    if (widget.isPlaying) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant MovingColorMesh oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying != oldWidget.isPlaying) {
      if (widget.isPlaying) {
        _controller.repeat();
      } else {
        _controller.stop();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: widget.baseColor),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeInOutCubic,
      builder: (context, animatedColor, child) {
        return RepaintBoundary(
          child: ClipRRect(
            borderRadius: widget.borderRadius ?? BorderRadius.zero,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                return CustomPaint(
                  painter: _MeshGradientPainter(
                    baseColor: animatedColor ?? widget.baseColor,
                    progress: _controller.value,
                    intensity: widget.intensity,
                  ),
                  child: child,
                );
              },
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}

class _MeshGradientPainter extends CustomPainter {
  final Color baseColor;
  final double progress;
  final double intensity;

  _MeshGradientPainter({
    required this.baseColor,
    required this.progress,
    required this.intensity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final hsl = HSLColor.fromColor(baseColor);
    final vibrantColor = AppColors.ensureVisibleAccent(baseColor);
    final hslVibrant = HSLColor.fromColor(vibrantColor);

    // Derived harmonic palette from the track artwork color
    final c1 = vibrantColor;
    final c2 = HSLColor.fromAHSL(
      1.0,
      (hslVibrant.hue + 38) % 360,
      hslVibrant.saturation.clamp(0.65, 0.95),
      hslVibrant.lightness.clamp(0.48, 0.72),
    ).toColor();

    final c3 = HSLColor.fromAHSL(
      1.0,
      (hslVibrant.hue - 30 + 360) % 360,
      hslVibrant.saturation.clamp(0.55, 0.90),
      hslVibrant.lightness.clamp(0.38, 0.62),
    ).toColor();

    final cDark = HSLColor.fromAHSL(
      1.0,
      hsl.hue,
      hsl.saturation.clamp(0.35, 0.75),
      0.08,
    ).toColor();

    // 1. Base dark background fill
    final basePaint = Paint()..color = cDark;
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), basePaint);

    // 2. Liquid moving focal points (Exact integer harmonics: 1t and 2t for seamless, infinite looping)
    final t = progress * 2 * math.pi;

    // Lobe 1 (Primary vibrant wave)
    final p1 = Offset(
      w * (0.35 + 0.22 * math.sin(t)),
      h * (0.45 + 0.25 * math.cos(t)),
    );
    final r1 = math.max(w, h) * (0.75 + 0.15 * math.sin(2 * t));
    final paint1 = Paint()
      ..shader = RadialGradient(
        center: Alignment(
          (p1.dx / w) * 2 - 1,
          (p1.dy / h) * 2 - 1,
        ),
        radius: r1 / math.max(w, h),
        colors: [
          c1.withValues(alpha: 0.65 * intensity),
          c1.withValues(alpha: 0.30 * intensity),
          Colors.transparent,
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), paint1);

    // Lobe 2 (Harmonic color wave shifted by ~38 deg)
    final p2 = Offset(
      w * (0.65 + 0.22 * math.cos(t + 0.8)),
      h * (0.55 + 0.22 * math.sin(t + 0.8)),
    );
    final r2 = math.max(w, h) * (0.70 + 0.15 * math.cos(2 * t + 0.4));
    final paint2 = Paint()
      ..shader = RadialGradient(
        center: Alignment(
          (p2.dx / w) * 2 - 1,
          (p2.dy / h) * 2 - 1,
        ),
        radius: r2 / math.max(w, h),
        colors: [
          c2.withValues(alpha: 0.55 * intensity),
          c2.withValues(alpha: 0.25 * intensity),
          Colors.transparent,
        ],
        stops: const [0.0, 0.50, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), paint2);

    // Lobe 3 (Deep ambient wave shifted by -30 deg)
    final p3 = Offset(
      w * (0.50 + 0.20 * math.sin(t + 2.0)),
      h * (0.65 + 0.20 * math.cos(t + 1.2)),
    );
    final r3 = math.max(w, h) * (0.65 + 0.10 * math.sin(2 * t + 1.0));
    final paint3 = Paint()
      ..shader = RadialGradient(
        center: Alignment(
          (p3.dx / w) * 2 - 1,
          (p3.dy / h) * 2 - 1,
        ),
        radius: r3 / math.max(w, h),
        colors: [
          c3.withValues(alpha: 0.45 * intensity),
          Colors.transparent,
        ],
        stops: const [0.0, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), paint3);

    // 3. Smooth top edge blend so that both top-left and top-right wings/corners
    // merge into the exact same uniform dark tone with zero color mismatch.
    final topEdgeFade = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          cDark,
          cDark.withValues(alpha: 0.80),
          Colors.transparent,
        ],
        stops: const [0.0, 0.40, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, w, 28));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, 28), topEdgeFade);
  }

  @override
  bool shouldRepaint(covariant _MeshGradientPainter oldDelegate) {
    return oldDelegate.baseColor != baseColor ||
        oldDelegate.progress != progress ||
        oldDelegate.intensity != intensity;
  }
}
