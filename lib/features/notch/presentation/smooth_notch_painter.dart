import 'package:flutter/material.dart';

/// Clips the notch with concave outer fillet wings at the top corners that
/// smoothly merge into the screen bezel or top panel, and rounded convex
/// corners at the bottom.
class SmoothNotchClipper extends CustomClipper<Path> {
  final double topRadius;
  final double bottomRadius;

  const SmoothNotchClipper({
    required this.topRadius,
    required this.bottomRadius,
  });

  @override
  Path getClip(Size size) {
    return buildSmoothNotchPath(size, topRadius, bottomRadius);
  }

  @override
  bool shouldReclip(covariant SmoothNotchClipper oldClipper) {
    return oldClipper.topRadius != topRadius ||
        oldClipper.bottomRadius != bottomRadius;
  }
}

/// Builds the open perimeter path for the smooth-merging notch (wings, side
/// walls, and bottom corners, without closing the top edge).
Path buildSmoothNotchBorderPath(Size size, double rTop, double rBottom) {
  final w = size.width;
  final h = size.height;
  final safeTopR = rTop.clamp(0.0, w / 4).clamp(0.0, h / 2);
  final safeBottomR = rBottom.clamp(0.0, w / 2).clamp(0.0, h - safeTopR);

  final path = Path();
  // Start at the tip of the left wing flush with the top panel
  path.moveTo(0, 0);

  // Top-left concave fillet: curves down & in from the top edge to the left wall
  if (safeTopR > 0) {
    path.cubicTo(
      safeTopR * 0.55, 0,
      safeTopR, safeTopR * 0.45,
      safeTopR, safeTopR,
    );
  }

  // Left vertical wall
  path.lineTo(safeTopR, h - safeBottomR);

  // Bottom-left convex corner
  if (safeBottomR > 0) {
    path.cubicTo(
      safeTopR, h - safeBottomR * 0.45,
      safeTopR + safeBottomR * 0.45, h,
      safeTopR + safeBottomR, h,
    );
  }

  // Bottom horizontal edge
  path.lineTo(w - safeTopR - safeBottomR, h);

  // Bottom-right convex corner
  if (safeBottomR > 0) {
    path.cubicTo(
      w - safeTopR - safeBottomR * 0.45, h,
      w - safeTopR, h - safeBottomR * 0.45,
      w - safeTopR, h - safeBottomR,
    );
  }

  // Right vertical wall
  path.lineTo(w - safeTopR, safeTopR);

  // Top-right concave fillet: curves up & out to the top edge
  if (safeTopR > 0) {
    path.cubicTo(
      w - safeTopR, safeTopR * 0.45,
      w - safeTopR * 0.55, 0,
      w, 0,
    );
  }

  return path;
}

/// Builds the closed clip path for the smooth-merging notch.
///
/// Tangents at the top-left (0, 0) and top-right (width, 0) are perfectly
/// horizontal, so the notch flows seamlessly out of the top panel.
Path buildSmoothNotchPath(Size size, double rTop, double rBottom) {
  final path = buildSmoothNotchBorderPath(size, rTop, rBottom);
  path.lineTo(0, 0);
  path.close();
  return path;
}

/// Paints the 0.8px outline stroke along the notch perimeter (concave top wings,
/// side walls, and bottom corners). The top horizontal edge is intentionally not
/// stroked so it merges seamlessly into the top panel.
class SmoothNotchBorderPainter extends CustomPainter {
  final double topRadius;
  final double bottomRadius;
  final Color borderColor;
  final double strokeWidth;

  const SmoothNotchBorderPainter({
    required this.topRadius,
    required this.bottomRadius,
    required this.borderColor,
    this.strokeWidth = 0.8,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (borderColor == Colors.transparent || borderColor.a == 0) return;

    final path = buildSmoothNotchBorderPath(size, topRadius, bottomRadius);

    final paint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant SmoothNotchBorderPainter oldDelegate) {
    return oldDelegate.topRadius != topRadius ||
        oldDelegate.bottomRadius != bottomRadius ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
