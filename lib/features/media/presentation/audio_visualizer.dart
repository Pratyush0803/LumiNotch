import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../../../core/theme/app_theme.dart';
import '../../settings/domain/app_settings.dart';

extension VisualizerStyleInfo on VisualizerStyle {
  String get label => switch (this) {
    VisualizerStyle.bars => 'Bars',
    VisualizerStyle.mirror => 'Mirror',
    VisualizerStyle.wave => 'Wave',
    VisualizerStyle.ring => 'Orbit',
    VisualizerStyle.dots => 'Dots',
    VisualizerStyle.pulse => 'Pulse',
    VisualizerStyle.off => 'Off',
  };

  String get description => switch (this) {
    VisualizerStyle.bars => 'Grounded equalizer columns',
    VisualizerStyle.mirror => 'Dynamic Island center mirror',
    VisualizerStyle.wave => 'Fluid Siri-like harmonic wave',
    VisualizerStyle.ring => 'Orbiting radial sound core',
    VisualizerStyle.dots => 'Floating rhythm bounce pearls',
    VisualizerStyle.pulse => 'Breathing acoustic soundwave aura',
    VisualizerStyle.off => 'Hidden for ultra-minimalism',
  };
}

/// A high-craft, multi-style audio visualizer designed specifically for the notch.
///
/// Features 6 distinct visual styles:
/// - [VisualizerStyle.bars] Grounded bottom-anchored equalizer bars with peak gradients.
/// - [VisualizerStyle.mirror] Apple-style center-mirrored Dynamic Island pill visualizer.
/// - [VisualizerStyle.wave] Siri / Voice Memos fluid harmonic waveform ribbon with soft fill.
/// - [VisualizerStyle.ring] Orbiting radial sound ring with pulsating acoustic nodes.
/// - [VisualizerStyle.dots] Floating rhythm pearls with organic vertical bounce and squash.
/// - [VisualizerStyle.pulse] Breathing soundwave aura with expanding shockwave ripples.
/// - [VisualizerStyle.off] Fully disabled / hidden with zero overhead.
///
/// Driven by a single unified Ticker that stops completely when paused to consume
/// zero GPU/CPU cycles when music is stopped.
class AudioVisualizer extends StatefulWidget {
  final bool isPlaying;
  final Color barColor;
  final double height;
  final double barWidth;
  final VisualizerStyle style;
  final int barCount;
  final ValueListenable<List<double>>? spectrum;

  const AudioVisualizer({
    super.key,
    required this.isPlaying,
    this.barColor = Colors.white,
    this.height = 14.0,
    this.barWidth = 2.4,
    this.style = VisualizerStyle.mirror,
    this.barCount = 6,
    this.spectrum,
  });

  @override
  State<AudioVisualizer> createState() => _AudioVisualizerState();
}

class _VizClock extends ChangeNotifier {
  double t = 0.0;
  double lvl = 1.0;

  void advance(double dt, double target) {
    t += dt;
    // Smooth exponential approach for pause/play transitions
    lvl += (target - lvl) * (1 - math.exp(-dt * 7.5));
    notifyListeners();
  }

  void poke() => notifyListeners();
}

class _AudioVisualizerState extends State<AudioVisualizer>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _VizClock _clock = _VizClock();
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _clock.lvl = widget.isPlaying ? 1.0 : 0.0;
    if (widget.isPlaying) _start();
  }

  void _start() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _onTick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.05).toDouble();
    _last = elapsed;
    _clock.advance(dt, widget.isPlaying ? 1.0 : 0.0);

    // Stop ticker once fully collapsed to rest pose
    if (!widget.isPlaying && _clock.lvl < 0.003) {
      _clock.lvl = 0.0;
      _clock.poke();
      _ticker.stop();
    }
  }

  @override
  void didUpdateWidget(covariant AudioVisualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !oldWidget.isPlaying) _start();
    if (!widget.isPlaying && oldWidget.isPlaying) _start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  Size _sizeFor() {
    final h = widget.height;
    switch (widget.style) {
      case VisualizerStyle.bars:
      case VisualizerStyle.mirror:
        final n = math.max(3, widget.barCount);
        final gap = widget.barWidth * 0.85;
        return Size(n * widget.barWidth + (n - 1) * gap, h);
      case VisualizerStyle.wave:
        return Size(h * 2.2, h);
      case VisualizerStyle.ring:
        return Size(h * 1.15, h * 1.15);
      case VisualizerStyle.pulse:
        return Size(h * 1.15, h * 1.15);
      case VisualizerStyle.dots:
        final d = h * 0.36;
        final gap = d * 0.85;
        const count = 4;
        return Size(count * d + (count - 1) * gap, h);
      case VisualizerStyle.off:
        return Size.zero;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.style == VisualizerStyle.off) return const SizedBox.shrink();
    final color = AppColors.ensureVisibleAccent(widget.barColor);
    return RepaintBoundary(
      child: CustomPaint(
        size: _sizeFor(),
        painter: _VizPainter(
          clock: _clock,
          spectrum: widget.isPlaying ? widget.spectrum : null,
          style: widget.style,
          color: color,
          barWidth: widget.barWidth,
          barCount: widget.barCount,
        ),
      ),
    );
  }
}

class _VizPainter extends CustomPainter {
  final _VizClock clock;
  final ValueListenable<List<double>>? spectrum;
  final VisualizerStyle style;
  final Color color;
  final double barWidth;
  final int barCount;

  static const int _n = 24;

  _VizPainter({
    required this.clock,
    required this.spectrum,
    required this.style,
    required this.color,
    required this.barWidth,
    required this.barCount,
  }) : super(
          repaint: spectrum == null
              ? clock
              : Listenable.merge(<Listenable>[clock, spectrum]),
        );

  // Rhythmic kick beat pulse (~124 BPM)
  static double _beat(double t) {
    final raw = math.sin(t * math.pi * 2.07);
    return math.pow(math.max(0.0, raw), 4.2).toDouble();
  }

  List<double> _bands() {
    final t = clock.t;
    final lvl = clock.lvl;
    final beat = _beat(t);
    final src = spectrum?.value;
    final useReal = src != null && src.isNotEmpty;
    final out = List<double>.filled(_n, 0.0);

    for (var i = 0; i < _n; i++) {
      final f = i / _n;
      // Clean baseline resting level when paused
      final paused = 0.18 + 0.06 * math.sin(i * 1.2);
      double live;
      if (useReal) {
        final j = math.min(src.length - 1, (i * src.length / _n).floor());
        live = math.max(0.06, src[j].clamp(0.0, 1.0).toDouble());
      } else {
        // Fast bass, melodic mids, shimmering treble harmonics
        final wBass = math.sin(t * 3.8 + i * 0.4);
        final wMid = math.sin(t * 6.2 + i * 1.1);
        final wTreble = math.sin(t * 9.5 + i * 2.3);

        final combined = 0.40 * (1 - f * 0.5) * (0.5 + 0.5 * wBass) +
            0.35 * (0.5 + 0.5 * wMid) +
            0.15 * (0.5 + 0.5 * wTreble) +
            0.35 * beat * (1 - f * 0.7);

        live = combined.clamp(0.08, 1.0).toDouble();
      }
      out[i] = (paused + (live - paused) * lvl).clamp(0.05, 1.0);
    }
    return out;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final hsl = HSLColor.fromColor(color);
    // Harmonious illumination palette:
    final highlight = hsl.withLightness((hsl.lightness + 0.22).clamp(0.0, 0.98)).toColor();
    final primary = color;
    final deep = hsl.withLightness((hsl.lightness - 0.15).clamp(0.08, 0.9)).toColor();
    final a = _bands();

    switch (style) {
      case VisualizerStyle.bars:
        _paintBars(canvas, size, a, primary, highlight, deep);
      case VisualizerStyle.mirror:
        _paintMirror(canvas, size, a, primary, highlight);
      case VisualizerStyle.wave:
        _paintWave(canvas, size, a, primary, highlight);
      case VisualizerStyle.ring:
        _paintRing(canvas, size, a, primary, highlight);
      case VisualizerStyle.dots:
        _paintDots(canvas, size, a, primary, highlight);
      case VisualizerStyle.pulse:
        _paintPulse(canvas, size, a, primary, highlight);
      case VisualizerStyle.off:
        break;
    }
  }

  // 1. Classic Bottom-Grounded Equalizer Bars
  void _paintBars(
    Canvas canvas,
    Size size,
    List<double> a,
    Color primary,
    Color highlight,
    Color deep,
  ) {
    final n = math.max(3, barCount);
    final gap = barWidth * 0.85;
    final minH = math.min(2.8, size.height * 0.22);
    final totalW = n * barWidth + (n - 1) * gap;
    final startX = (size.width - totalW) / 2;

    for (var i = 0; i < n; i++) {
      final f = i / (n - 1);
      final idx = (f * (_n - 1) * 0.8).round();
      final h = (a[idx] * size.height).clamp(minH, size.height);
      final x = startX + i * (barWidth + gap);
      final y = size.height - h;

      final rect = Rect.fromLTWH(x, y, barWidth, h);
      final paint = Paint()
        ..isAntiAlias = true
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            highlight,
            primary,
            deep.withValues(alpha: 0.85),
          ],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(rect);

      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(barWidth / 2)),
        paint,
      );
    }
  }

  // 2. Apple Dynamic Island Centered Mirror Bars
  void _paintMirror(
    Canvas canvas,
    Size size,
    List<double> a,
    Color primary,
    Color highlight,
  ) {
    final n = math.max(3, barCount);
    final gap = barWidth * 0.85;
    final minH = math.min(2.8, size.height * 0.22);
    final totalW = n * barWidth + (n - 1) * gap;
    final startX = (size.width - totalW) / 2;
    final mid = (n - 1) / 2.0;

    for (var i = 0; i < n; i++) {
      // Symmetrical center-weighted amplitude curve
      final distFromCenter = (i - mid).abs() / (mid == 0 ? 1 : mid);
      final centerBoost = 1.0 - distFromCenter * 0.28;
      final idx = (distFromCenter * 0.75 * (_n - 1)).round().clamp(0, _n - 1);

      final h = (a[idx] * centerBoost * size.height).clamp(minH, size.height);
      final x = startX + i * (barWidth + gap);
      final y = (size.height - h) / 2;

      final rect = Rect.fromLTWH(x, y, barWidth, h);
      final paint = Paint()
        ..isAntiAlias = true
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            highlight.withValues(alpha: 0.95),
            primary,
            highlight.withValues(alpha: 0.95),
          ],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(rect);

      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(barWidth / 2)),
        paint,
      );
    }
  }

  // 3. Fluid Siri / Voice Memos Waveform Ribbon
  void _paintWave(
    Canvas canvas,
    Size size,
    List<double> a,
    Color primary,
    Color highlight,
  ) {
    final w = size.width;
    final h = size.height;
    final midY = h / 2;
    final t = clock.t;

    final avg = (a[0] + a[1] + a[2] + a[3]) / 4.0;
    final amp = (avg * h * 0.44).clamp(1.5, h * 0.46);

    // Primary wave path (upper crest)
    final path = Path();
    final fillPath = Path();
    fillPath.moveTo(0, midY);

    const int steps = 36;
    for (var i = 0; i <= steps; i++) {
      final u = i / steps;
      final x = u * w;
      // Smooth sine envelope tapering at both ends
      final env = math.sin(u * math.pi);
      final y = midY +
          math.sin(u * 2 * math.pi * 1.55 + t * 4.4) * amp * env +
          math.sin(u * 2 * math.pi * 2.8 - t * 2.8) * (amp * 0.3) * env;

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      fillPath.lineTo(x, y);
    }
    fillPath.lineTo(w, midY);
    fillPath.close();

    // Soft subtle volumetric gradient fill
    final fillPaint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.fill
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          primary.withValues(alpha: 0.28),
          primary.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, midY - amp, w, amp * 2));
    canvas.drawPath(fillPath, fillPaint);

    // Primary glowing wave ribbon stroke
    final strokePaint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = math.max(1.5, h * 0.12)
      ..shader = LinearGradient(
        colors: [
          primary.withValues(alpha: 0.3),
          highlight,
          primary.withValues(alpha: 0.3),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(path, strokePaint);

    // Delicate secondary harmonic wave
    final secPath = Path();
    for (var i = 0; i <= steps; i++) {
      final u = i / steps;
      final x = u * w;
      final env = math.sin(u * math.pi);
      final y = midY -
          math.sin(u * 2 * math.pi * 2.1 - t * 3.6 + 0.6) * (amp * 0.55) * env;

      if (i == 0) {
        secPath.moveTo(x, y);
      } else {
        secPath.lineTo(x, y);
      }
    }

    final secPaint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1.0, h * 0.08)
      ..color = primary.withValues(alpha: 0.45);
    canvas.drawPath(secPath, secPaint);
  }

  // 4. Bouncing Floating Rhythm Pearls
  void _paintDots(
    Canvas canvas,
    Size size,
    List<double> a,
    Color primary,
    Color highlight,
  ) {
    const count = 4;
    final d = size.height * 0.36;
    final gap = d * 0.85;
    final totalW = count * d + (count - 1) * gap;
    final startX = (size.width - totalW) / 2;
    final midY = size.height / 2;
    final travel = (size.height - d) * 0.42;

    for (var i = 0; i < count; i++) {
      final idx = (i * 3).clamp(0, _n - 1);
      final val = a[idx];
      // Smooth vertical acoustic bounce offset
      final dy = (val - 0.5) * travel * 2.0;
      final cx = startX + i * (d + gap) + d / 2;
      final cy = (midY - dy).clamp(d / 2, size.height - d / 2);

      // Subtle dynamic squash & stretch
      final stretch = 1.0 + (val - 0.5) * 0.28;
      final rx = (d / 2) / math.sqrt(stretch);
      final ry = (d / 2) * math.sqrt(stretch);

      final rect = Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2);
      final paint = Paint()
        ..isAntiAlias = true
        ..shader = RadialGradient(
          colors: [
            highlight,
            primary,
          ],
        ).createShader(rect);

      canvas.drawOval(rect, paint);
    }
  }

  // 5. Clean Orbiting Radial Sound Ring
  void _paintRing(
    Canvas canvas,
    Size size,
    List<double> a,
    Color primary,
    Color highlight,
  ) {
    final center = size.center(Offset.zero);
    final maxR = size.shortestSide / 2;
    final coreR = maxR * 0.32;
    final orbitR = maxR * 0.72;
    final t = clock.t;

    // Glowing central core dot with subtle beat breathing
    final beat = _beat(t) * clock.lvl;
    final curCoreR = coreR * (0.85 + 0.30 * beat);
    canvas.drawCircle(
      center,
      curCoreR,
      Paint()
        ..isAntiAlias = true
        ..color = highlight,
    );

    // Orbiting sound ring with modulated amplitude wave
    final ringPath = Path();
    const int segments = 32;
    final strokeW = math.max(1.3, size.shortestSide * 0.08);

    for (var i = 0; i <= segments; i++) {
      final ang = (i / segments) * 2 * math.pi;
      final nodeIdx = ((i / segments) * 8).floor() % 8;
      final amp = a[nodeIdx] * (maxR - orbitR) * 0.75;
      final r = orbitR + amp * math.sin(ang * 3 + t * 4.2);
      final p = center + Offset(math.cos(ang), math.sin(ang)) * r;

      if (i == 0) {
        ringPath.moveTo(p.dx, p.dy);
      } else {
        ringPath.lineTo(p.dx, p.dy);
      }
    }
    ringPath.close();

    final ringPaint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..color = primary.withValues(alpha: 0.85);
    canvas.drawPath(ringPath, ringPaint);

    // 3 sleek orbiting satellite frequency dots
    for (var s = 0; s < 3; s++) {
      final satAng = t * 2.2 + s * (2 * math.pi / 3);
      final satPos = center + Offset(math.cos(satAng), math.sin(satAng)) * orbitR;
      canvas.drawCircle(
        satPos,
        strokeW * 0.85,
        Paint()
          ..isAntiAlias = true
          ..color = highlight,
      );
    }
  }

  // 6. Breathing Acoustic Soundwave Aura (Expanding Shockwave)
  void _paintPulse(
    Canvas canvas,
    Size size,
    List<double> a,
    Color primary,
    Color highlight,
  ) {
    final center = size.center(Offset.zero);
    final maxR = size.shortestSide / 2;
    final baseR = maxR * 0.36;
    final t = clock.t;
    final bass = ((a[0] + a[1] + a[2]) / 3.0).clamp(0.0, 1.0);

    // Expanding shockwave ripple rings
    final strokeW = math.max(1.2, size.shortestSide * 0.08);
    for (var k = 0; k < 2; k++) {
      final phase = (t * 1.8 + k * 0.5) % 1.0;
      final rippleR = baseR + (maxR - baseR - strokeW) * phase;
      final alpha = ((1.0 - phase) * (0.65 + 0.35 * bass) * clock.lvl).clamp(0.0, 1.0);

      canvas.drawCircle(
        center,
        rippleR,
        Paint()
          ..isAntiAlias = true
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeW
          ..color = primary.withValues(alpha: alpha),
      );
    }

    // Solid breathing center core pearl
    final curCoreR = baseR * (0.82 + 0.35 * bass * clock.lvl);
    final corePaint = Paint()
      ..isAntiAlias = true
      ..shader = RadialGradient(
        colors: [
          highlight,
          primary,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: curCoreR));

    canvas.drawCircle(center, curCoreR, corePaint);
  }

  @override
  bool shouldRepaint(covariant _VizPainter old) =>
      old.style != style ||
      old.color != color ||
      old.barWidth != barWidth ||
      old.barCount != barCount ||
      old.spectrum != spectrum;
}
