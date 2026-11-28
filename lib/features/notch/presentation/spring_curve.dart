import 'dart:math' as math;
import 'package:flutter/animation.dart';

/// Critically damped spring: fast start, smooth settle, never overshoots.
///
/// The native window is already resized to the target size before an
/// expansion animates, so an overshooting curve would be clipped by the
/// window edge. A critically damped spring keeps the spring-like feel
/// without that hard clip.
class NotchSpringCurve extends Curve {
  /// Natural frequency. Higher settles faster (11 ~ 99.98% at t = 1).
  final double omega;

  const NotchSpringCurve({this.omega = 11.0});

  @override
  double transformInternal(double t) {
    final double x = omega * t;
    return 1.0 - (1.0 + x) * math.exp(-x);
  }
}
