import 'dart:async';
import 'package:flutter/material.dart';

/// A widget that renders a single line of text. If the text exceeds the available
/// width, it applies a smooth horizontal gradient fade to the edges and
/// automatically scrolls from the beginning to the end of the sentence and back.
///
/// When the text changes (e.g. track advances to the next lyric line), it instantly
/// resets to the beginning.
class FadedMarqueeText extends StatefulWidget {
  final String text;
  final TextStyle? style;
  final TextAlign textAlign;
  final double fadeWidth;
  final double pixelsPerSecond;
  final Duration pauseDuration;

  const FadedMarqueeText({
    super.key,
    required this.text,
    this.style,
    this.textAlign = TextAlign.center,
    this.fadeWidth = 16.0,
    this.pixelsPerSecond = 35.0,
    this.pauseDuration = const Duration(milliseconds: 1400),
  });

  @override
  State<FadedMarqueeText> createState() => _FadedMarqueeTextState();
}

class _FadedMarqueeTextState extends State<FadedMarqueeText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _pauseTimer;
  double _overflowDistance = 0.0;
  bool _isOverflowing = false;
  double _lastContainerWidth = 0.0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
    _controller.addStatusListener(_handleAnimationStatus);
  }

  @override
  void didUpdateWidget(FadedMarqueeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.style != widget.style) {
      _resetAnimation();
      _scheduleRecalculate();
    }
  }

  void _resetAnimation() {
    _pauseTimer?.cancel();
    _controller.stop();
    _controller.value = 0.0;
  }

  void _scheduleRecalculate() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _recalculate(_lastContainerWidth);
    });
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (!_isOverflowing || !mounted) return;

    if (status == AnimationStatus.completed) {
      // Pause at the end of the line, then scroll back to the start
      _pauseTimer?.cancel();
      _pauseTimer = Timer(widget.pauseDuration, () {
        if (!mounted || !_isOverflowing) return;
        _controller.reverse();
      });
    } else if (status == AnimationStatus.dismissed) {
      // Pause at the start of the line, then scroll forward again
      _pauseTimer?.cancel();
      _pauseTimer = Timer(widget.pauseDuration, () {
        if (!mounted || !_isOverflowing) return;
        _controller.forward();
      });
    }
  }

  void _recalculate(double availableWidth) {
    if (availableWidth <= 0 || widget.text.isEmpty) {
      if (_isOverflowing) {
        setState(() {
          _isOverflowing = false;
          _overflowDistance = 0.0;
        });
        _resetAnimation();
      }
      return;
    }

    _lastContainerWidth = availableWidth;

    final defaultStyle = DefaultTextStyle.of(context).style;
    final effectiveStyle = defaultStyle.merge(widget.style);

    final textPainter = TextPainter(
      text: TextSpan(text: widget.text, style: effectiveStyle),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();

    final textWidth = textPainter.width;
    final isOverflowing = textWidth > availableWidth;

    if (!isOverflowing) {
      if (_isOverflowing) {
        setState(() {
          _isOverflowing = false;
          _overflowDistance = 0.0;
        });
        _resetAnimation();
      }
      return;
    }

    // Add extra padding so the last letter comfortably clears the edge
    final overflow = (textWidth - availableWidth) + (widget.fadeWidth * 1.5);
    final durationSeconds = (overflow / widget.pixelsPerSecond).clamp(1.2, 18.0);
    final duration = Duration(milliseconds: (durationSeconds * 1000).round());

    _controller.duration = duration;
    _controller.reverseDuration = Duration(
      milliseconds: (duration.inMilliseconds * 0.75).round(),
    );

    if (!_isOverflowing || _overflowDistance != overflow) {
      setState(() {
        _isOverflowing = true;
        _overflowDistance = overflow;
      });
      _resetAnimation();
      _pauseTimer = Timer(widget.pauseDuration, () {
        if (mounted && _isOverflowing) {
          _controller.forward();
        }
      });
    }
  }

  @override
  void dispose() {
    _pauseTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = widget.style ?? DefaultTextStyle.of(context).style;

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;
        if (availableWidth != _lastContainerWidth) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _recalculate(availableWidth);
          });
        }

        // If text comfortably fits, render static and centered with zero overhead
        if (!_isOverflowing) {
          return SizedBox(
            width: double.infinity,
            child: Text(
              widget.text,
              textAlign: widget.textAlign,
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: effectiveStyle,
            ),
          );
        }

        // When text overflows, wrap in ShaderMask for faded edges and translate horizontally
        return ShaderMask(
          shaderCallback: (Rect bounds) {
            if (bounds.width <= 0) {
              return const LinearGradient(
                colors: [Colors.white, Colors.white],
              ).createShader(bounds);
            }
            final fadeFrac = (widget.fadeWidth / bounds.width).clamp(0.01, 0.25);
            return LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              stops: [0.0, fadeFrac, 1.0 - fadeFrac, 1.0],
              colors: const [
                Colors.transparent,
                Colors.white,
                Colors.white,
                Colors.transparent,
              ],
            ).createShader(bounds);
          },
          blendMode: BlendMode.dstIn,
          child: ClipRect(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                // Curved motion: smooth easeInOut for natural readability
                final curvedValue = Curves.easeInOut.transform(_controller.value);
                final offset = -curvedValue * _overflowDistance;

                return Transform.translate(
                  offset: Offset(offset, 0),
                  child: child,
                );
              },
              child: Text(
                widget.text,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.visible,
                style: effectiveStyle,
              ),
            ),
          ),
        );
      },
    );
  }
}
