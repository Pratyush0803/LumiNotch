import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

class AudioVisualizer extends StatefulWidget {
  final bool isPlaying;
  final Color barColor;
  final double height;
  final double barWidth;

  const AudioVisualizer({
    super.key,
    required this.isPlaying,
    this.barColor = Colors.white,
    this.height = 14.0,
    this.barWidth = 2.5,
  });

  @override
  State<AudioVisualizer> createState() => _AudioVisualizerState();
}

class _AudioVisualizerState extends State<AudioVisualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.isPlaying) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant AudioVisualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying != oldWidget.isPlaying) {
      if (widget.isPlaying) {
        _controller.repeat();
      } else {
        _controller.stop();
        _controller.animateTo(0.0, duration: const Duration(milliseconds: 300));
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
    final effectiveColor = AppColors.ensureVisibleAccent(widget.barColor);

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value * 2 * math.pi;

          // 4 equalizer bars with staggered sine phases.
          // When playing, dynamically bounce with high variance.
          // When paused, maintain a visible, distinctive wave shape [0.35, 0.70, 0.50, 0.35]
          // so the user clearly sees the visualizer even when paused.
          final h1 = widget.isPlaying ? (0.25 + 0.75 * (math.sin(t * 1.6).abs())) : 0.35;
          final h2 = widget.isPlaying ? (0.30 + 0.70 * (math.sin(t * 2.2 + 1.2).abs())) : 0.70;
          final h3 = widget.isPlaying ? (0.25 + 0.75 * (math.sin(t * 1.8 + 2.4).abs())) : 0.50;
          final h4 = widget.isPlaying ? (0.20 + 0.80 * (math.sin(t * 2.6 + 0.7).abs())) : 0.35;

          return Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildBar(h1, effectiveColor),
              const SizedBox(width: 2.2),
              _buildBar(h2, effectiveColor),
              const SizedBox(width: 2.2),
              _buildBar(h3, effectiveColor),
              const SizedBox(width: 2.2),
              _buildBar(h4, effectiveColor),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBar(double fraction, Color color) {
    final barHeight = (widget.height * fraction).clamp(3.0, widget.height);
    return Container(
      width: widget.barWidth,
      height: barHeight,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(widget.barWidth / 2),
      ),
    );
  }
}
