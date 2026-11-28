import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/floating_lyrics_notifier.dart';
import '../../lyrics/state/lyrics_notifier.dart';
import '../../media/state/media_notifier.dart';

/// Transparent floating synchronized lyrics overlay.
/// In accordance with requirements:
/// - Fully transparent background when locked.
/// - Display ONLY synchronized lyrics when locked with click-through enabled.
/// - When unlocked via hidden notch, displays positioning controls and drag border.
/// - When locked via hidden notch, click-through is restored.
class FloatingLyricsOverlay extends ConsumerStatefulWidget {
  final VoidCallback? onClose;
  final ValueChanged<Offset>? onPositionChanged;

  const FloatingLyricsOverlay({
    super.key,
    this.onClose,
    this.onPositionChanged,
  });

  @override
  ConsumerState<FloatingLyricsOverlay> createState() =>
      _FloatingLyricsOverlayState();
}

class _FloatingLyricsOverlayState extends ConsumerState<FloatingLyricsOverlay> {
  void _onPanUpdate(DragUpdateDetails details) {
    widget.onPositionChanged?.call(details.delta);
  }

  @override
  Widget build(BuildContext context) {
    final lyricsState = ref.watch(lyricsProvider);
    final media = ref.watch(mediaProvider);
    final floatingLyrics = ref.watch(floatingLyricsProvider);
    final isLocked = floatingLyrics.isLocked;

    final lines = lyricsState.lyrics?.lines ?? const [];
    final activeIndex = lyricsState.activeLineIndex;

    String currentLine = '';
    String nextLine = '';

    if (lines.isNotEmpty && activeIndex >= 0 && activeIndex < lines.length) {
      currentLine = lines[activeIndex].text;
      if (activeIndex + 1 < lines.length) {
        nextLine = lines[activeIndex + 1].text;
      }
    } else if (lyricsState.isLoading) {
      currentLine = 'Finding lyrics...';
    } else if (media.hasMedia && media.title.isNotEmpty) {
      currentLine = media.title;
      nextLine = media.artist;
    } else {
      currentLine = 'No lyrics available';
    }

    return IgnorePointer(
      ignoring: isLocked,
      child: MouseRegion(
        cursor: isLocked ? SystemMouseCursors.basic : SystemMouseCursors.move,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onPanUpdate: isLocked ? null : _onPanUpdate,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            decoration: isLocked
                ? const BoxDecoration(color: Colors.transparent)
                : BoxDecoration(
                    color: const Color(0x3D000000),
                    borderRadius: BorderRadius.circular(16.0),
                    border: Border.all(
                      color: const Color(0x99FFFFFF),
                      width: 1.5,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x55000000),
                        blurRadius: 16,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
            padding:
                const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Positioning controls indicator when unlocked
                  if (!isLocked) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4.0),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.drag_indicator_rounded,
                            size: 13,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'DRAG TO REPOSITION',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Active synchronized lyrics line
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.center,
                    child: Text(
                      currentLine,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        shadows: [
                          Shadow(
                            offset: Offset(0, 1),
                            blurRadius: 4,
                            color: Color(0xFF000000),
                          ),
                          Shadow(
                            offset: Offset(0, 2),
                            blurRadius: 10,
                            color: Color(0xCC000000),
                          ),
                          Shadow(
                            offset: Offset(1, 1),
                            blurRadius: 3,
                            color: Color(0xFF000000),
                          ),
                          Shadow(
                            offset: Offset(-1, -1),
                            blurRadius: 3,
                            color: Color(0xFF000000),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (nextLine.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    // Upcoming line preview
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.center,
                      child: Text(
                        nextLine,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: const TextStyle(
                          color: Color(0xDDFFFFFF),
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                          shadows: [
                            Shadow(
                              offset: Offset(0, 1),
                              blurRadius: 4,
                              color: Color(0xFF000000),
                            ),
                            Shadow(
                              offset: Offset(0, 2),
                              blurRadius: 8,
                              color: Color(0xCC000000),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  // Helper hint when unlocked
                  if (!isLocked) ...[
                    const SizedBox(height: 3),
                    Text(
                      'Click lock icon in notch to lock position',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.65),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

