import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../media/presentation/music_banner.dart';
import '../../media/state/media_notifier.dart';
import '../../settings/state/settings_notifier.dart';
import '../domain/lyric_line.dart';
import '../state/lyrics_notifier.dart';

class LyricsView extends ConsumerStatefulWidget {
  final Color accentColor;
  final VoidCallback? onToggleFloatingLyrics;

  const LyricsView({
    super.key,
    required this.accentColor,
    this.onToggleFloatingLyrics,
  });

  @override
  ConsumerState<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends ConsumerState<LyricsView> {
  void _seekTo(LyricLine line) {
    // Position + offset >= timestamp  =>  position = timestamp - offset.
    final offsetMs = ref.read(settingsProvider).lyricsOffsetMs;
    var target = line.timestamp - Duration(milliseconds: offsetMs);
    if (target < Duration.zero) target = Duration.zero;
    ref.read(mediaProvider.notifier).seek(target);
  }

  @override
  Widget build(BuildContext context) {
    final lyricsState = ref.watch(lyricsProvider);
    final media = ref.watch(mediaProvider);

    Widget lyricsContent;
    if (lyricsState.isLoading) {
      lyricsContent = Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: widget.accentColor,
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'Finding lyrics...',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    } else {
      final lyrics = lyricsState.lyrics;
      if (lyrics == null || lyrics.isEmpty) {
        lyricsContent = Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                lyricsState.errorMessage ?? 'No lyrics available',
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
              if (media.hasMedia && media.title.isNotEmpty && ref.watch(settingsProvider.select((s)=>s.onlineLookup))) ...[
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: () {
                    ref.read(lyricsProvider.notifier).retry(media);
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0x22FFFFFF),
                      borderRadius: BorderRadius.circular(6),
                      border:
                          Border.all(color: const Color(0x33FFFFFF), width: 0.8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.refresh_rounded,
                            size: 12, color: widget.accentColor),
                        const SizedBox(width: 4),
                        Text(
                          'Search Again',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      } else if (!lyrics.isSynced) {
        lyricsContent = SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            lyrics.plainText,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
        );
      } else {
        final lines = lyrics.lines;
        final activeIndex = lyricsState.activeLineIndex;

        // 3-line synced lyrics layout matching Image 4 with overflow protection
        lyricsContent = LayoutBuilder(
          builder: (context, constraints) {
            return Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.center,
                child: SizedBox(
                  width: constraints.maxWidth,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Previous line (dimmed)
                      GestureDetector(
                        onTap: () {
                          if (activeIndex > 0) _seekTo(lines[activeIndex - 1]);
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 1),
                          child: Text(
                            (activeIndex > 0 && activeIndex - 1 < lines.length)
                                ? lines[activeIndex - 1].text
                                : '',
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.40),
                              fontSize: 12.0,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      // Current line (large and bright as in Image 4)
                      GestureDetector(
                        onTap: () {
                          if (activeIndex >= 0 && activeIndex < lines.length) {
                            _seekTo(lines[activeIndex]);
                          }
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            (activeIndex >= 0 && activeIndex < lines.length)
                                ? lines[activeIndex].text
                                : (lines.isNotEmpty ? lines[0].text : 'No lyrics'),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18.0,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      // Next line (dimmed)
                      GestureDetector(
                        onTap: () {
                          if (activeIndex + 1 < lines.length) {
                            _seekTo(lines[activeIndex + 1]);
                          }
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 1),
                          child: Text(
                            (activeIndex + 1 < lines.length)
                                ? lines[activeIndex + 1].text
                                : '',
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.40),
                              fontSize: 12.0,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      }
    }

    return Column(
      children: [
        // Top header row matching Image 4: Mini artwork + Title/Artist + Float lyrics button
        Row(
          children: [
            MusicBanner(
              size: 34,
              media: media,
              borderRadius: BorderRadius.circular(8),
              showGlow: true,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    media.title.isNotEmpty ? media.title : 'No Media',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.0,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    media.artist.isNotEmpty ? media.artist : 'Unknown Artist',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.0,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            if (widget.onToggleFloatingLyrics != null)
              GestureDetector(
                onTap: widget.onToggleFloatingLyrics,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: widget.accentColor,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: widget.accentColor.withValues(alpha: 0.35),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(
                        Icons.push_pin_outlined,
                        size: 13,
                        color: Colors.black,
                      ),
                      SizedBox(width: 5),
                      Text(
                        'Float lyrics',
                        style: TextStyle(
                          color: Colors.black,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        // Synced lyrics 3 lines (Image 4)
        Expanded(child: lyricsContent),
      ],
    );
  }
}
