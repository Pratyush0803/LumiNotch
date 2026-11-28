import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

class MediaProgressBar extends StatefulWidget {
  final Duration position;
  final Duration duration;
  final Color accentColor;
  final ValueChanged<Duration> onSeek;

  const MediaProgressBar({
    super.key,
    required this.position,
    required this.duration,
    required this.accentColor,
    required this.onSeek,
  });

  @override
  State<MediaProgressBar> createState() => _MediaProgressBarState();
}

class _MediaProgressBarState extends State<MediaProgressBar> {
  bool _isDragging = false;
  double _dragRatio = 0.0;

  String _formatDuration(Duration d) {
    if (d.inMilliseconds < 0) return '0:00';
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final double ratio = _isDragging
        ? _dragRatio
        : (widget.duration.inMilliseconds > 0
            ? (widget.position.inMilliseconds / widget.duration.inMilliseconds)
                .clamp(0.0, 1.0)
            : 0.0);

    final currentDisplayDuration = _isDragging
        ? Duration(milliseconds: (_dragRatio * widget.duration.inMilliseconds).toInt())
        : widget.position;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Interactive bar
        LayoutBuilder(
          builder: (context, constraints) {
            final barWidth = constraints.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (details) {
                setState(() {
                  _isDragging = true;
                  _dragRatio = (details.localPosition.dx / barWidth).clamp(0.0, 1.0);
                });
              },
              onHorizontalDragUpdate: (details) {
                setState(() {
                  _dragRatio = (details.localPosition.dx / barWidth).clamp(0.0, 1.0);
                });
              },
              onHorizontalDragEnd: (details) {
                if (widget.duration <= Duration.zero) {
                  setState(() => _isDragging = false);
                  return;
                }
                final targetMs = (_dragRatio * widget.duration.inMilliseconds).toInt();
                widget.onSeek(Duration(milliseconds: targetMs));
                setState(() {
                  _isDragging = false;
                });
              },
              onTapDown: (details) {
                if (widget.duration <= Duration.zero) return;
                final tapRatio = (details.localPosition.dx / barWidth).clamp(0.0, 1.0);
                final targetMs = (tapRatio * widget.duration.inMilliseconds).toInt();
                widget.onSeek(Duration(milliseconds: targetMs));
              },
              child: SizedBox(
                height: 12,
                child: Center(
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      // Track background
                      Container(
                        height: 3,
                        decoration: BoxDecoration(
                          color: const Color(0x33FFFFFF),
                          borderRadius: BorderRadius.circular(1.5),
                        ),
                      ),
                      // Progress fill
                      FractionallySizedBox(
                        widthFactor: ratio,
                        child: Container(
                          height: 3,
                          decoration: BoxDecoration(
                            color: widget.accentColor,
                            borderRadius: BorderRadius.circular(1.5),
                          ),
                        ),
                      ),
                      // Thumb indicator (always visible as in Image 3)
                      Positioned(
                        left: (ratio * barWidth - 4.5).clamp(0.0, barWidth - 9.0),
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.35),
                                blurRadius: 3,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        // Time labels
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              _formatDuration(currentDisplayDuration),
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              _formatDuration(widget.duration),
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
