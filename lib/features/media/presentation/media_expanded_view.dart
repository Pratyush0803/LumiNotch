import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/window/tray_service.dart';
import '../../lyrics/presentation/lyrics_view.dart';
import '../../settings/state/settings_notifier.dart';
import '../data/audio_spectrum_service.dart';
import '../domain/media_state.dart';
import '../state/media_notifier.dart';
import 'audio_visualizer.dart';
import 'media_progress_bar.dart';
import 'music_banner.dart';

class MediaExpandedView extends StatefulWidget {
  final MediaState media;
  final VoidCallback onTogglePlayPause;
  final VoidCallback onNext;
  final VoidCallback onPrevious;
  final ValueChanged<Duration> onSeek;
  final VoidCallback onOpenSettings;
  final VoidCallback onCollapse;
  final VoidCallback onToggleFloatingLyrics;

  const MediaExpandedView({
    super.key,
    required this.media,
    required this.onTogglePlayPause,
    required this.onNext,
    required this.onPrevious,
    required this.onSeek,
    required this.onOpenSettings,
    required this.onCollapse,
    required this.onToggleFloatingLyrics,
  });

  @override
  State<MediaExpandedView> createState() => _MediaExpandedViewState();
}

class _MediaExpandedViewState extends State<MediaExpandedView> {
  bool _showLyrics = false;
  bool _confirmingShutdown = false;

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.ensureVisibleAccent(
      widget.media.dominantColor ?? AppColors.accentDefault,
    );

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onDoubleTap: widget.onCollapse,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Column(
            children: [
              // Header matching Images 3 & 4: [● NotchNook] [♫ Playing | 🎤 Lyrics] [⚙ ^]
              if (_confirmingShutdown)
                Container(
                  height: 28,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: const Color(0x33FF5252),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0x66FF5252),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.power_settings_new_rounded,
                        size: 14,
                        color: Color(0xFFFF5252),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'Shut down $kAppName?',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      GestureDetector(
                        onTap: () => setState(() => _confirmingShutdown = false),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(
                              color: Color(0xAAFFFFFF),
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      GestureDetector(
                        onTap: () => TrayService.instance.quitApp(),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF5252),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'Shut Down',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Left: Pink accent dot + NotchNook
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(width: 7),
                        const Text(
                          kAppName,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ],
                    ),
                    // Center: Segmented pills [ ♫ Playing | 🎤 Lyrics ]
                    Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E1E24),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0x18FFFFFF),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GestureDetector(
                            onTap: () => setState(() => _showLyrics = false),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: !_showLyrics
                                    ? const Color(0xFF2E2E38)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.album_rounded,
                                    size: 12,
                                    color: !_showLyrics
                                        ? Colors.white
                                        : AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Playing',
                                    style: TextStyle(
                                      color: !_showLyrics
                                          ? Colors.white
                                          : AppColors.textSecondary,
                                      fontSize: 11,
                                      fontWeight: !_showLyrics
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => setState(() => _showLyrics = true),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: _showLyrics
                                    ? const Color(0xFF2E2E38)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.mic_none_rounded,
                                    size: 12,
                                    color: _showLyrics
                                        ? Colors.white
                                        : AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Lyrics',
                                    style: TextStyle(
                                      color: _showLyrics
                                          ? Colors.white
                                          : AppColors.textSecondary,
                                      fontSize: 11,
                                      fontWeight: _showLyrics
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Right: Shut down + Settings gear + collapse chevron
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Shut down $kAppName',
                          icon: const Icon(Icons.power_settings_new_rounded, size: 15),
                          color: const Color(0x88FFFFFF),
                          hoverColor: const Color(0x22FF5252),
                          splashRadius: 14,
                          padding: EdgeInsets.zero,
                          constraints:
                          const BoxConstraints(minWidth: 24, minHeight: 24),
                          onPressed: () =>
                              setState(() => _confirmingShutdown = true),
                        ),
                        const SizedBox(width: 2),
                        IconButton(
                          tooltip: 'Settings',
                          icon: const Icon(Icons.settings_outlined, size: 16),
                          color: AppColors.textSecondary,
                          splashRadius: 14,
                          padding: EdgeInsets.zero,
                          constraints:
                          const BoxConstraints(minWidth: 24, minHeight: 24),
                          onPressed: widget.onOpenSettings,
                        ),
                        const SizedBox(width: 2),
                        IconButton(
                          tooltip: 'Collapse',
                          icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 20),
                          color: AppColors.textSecondary,
                          splashRadius: 14,
                          padding: EdgeInsets.zero,
                          constraints:
                          const BoxConstraints(minWidth: 24, minHeight: 24),
                          onPressed: widget.onCollapse,
                        ),
                      ],
                    ),
                  ],
                ),
              const SizedBox(height: 6),
              Expanded(
                child: _showLyrics
                    ? LyricsView(
                  accentColor: accent,
                  onToggleFloatingLyrics: widget.onToggleFloatingLyrics,
                )
                    : _buildPlayerView(accent),
              ),
            ],
          ),
        ),
      );
  }

  Widget _buildPlayerView(Color accent) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Album art banner with ambient glow
        MusicBanner(
          size: 78,
          media: widget.media,
          borderRadius: BorderRadius.circular(10),
          showGlow: true,
        ),
        const SizedBox(width: 14),
        // Details & controls safely wrapped with LayoutBuilder & FittedBox
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: constraints.maxWidth,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              widget.media.title.isNotEmpty
                                  ? widget.media.title
                                  : 'No Media Playing',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Consumer(
                            builder: (context, ref, _) => AudioVisualizer(
                              isPlaying: widget.media.isPlaying,
                              barColor: accent,
                              height: 13,
                              barWidth: 2.2,
                              style: ref.watch(settingsProvider
                                  .select((s) => s.visualizerStyle)),
                              spectrum: AudioSpectrumService.instance.spectrum,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.media.artist.isNotEmpty
                            ? (widget.media.album.isNotEmpty
                            ? '${widget.media.artist} — ${widget.media.album}'
                            : widget.media.artist)
                            : 'Play music on Spotify, Apple Music, or Browser',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Only this subtree rebuilds on position ticks.
                      Consumer(
                        builder: (context, ref, _) {
                          final position = ref.watch(positionProvider);
                          return MediaProgressBar(
                            position: position,
                            duration: widget.media.duration,
                            accentColor: accent,
                            onSeek: widget.onSeek,
                          );
                        },
                      ),
                      const SizedBox(height: 4),
                      // Controls row matching Image 3: Shuffle, Prev, Play/Pause, Next, Repeat
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.shuffle_rounded),
                            iconSize: 18,
                            color: AppColors.textSecondary,
                            splashRadius: 14,
                            padding: EdgeInsets.zero,
                            constraints:
                            const BoxConstraints(minWidth: 26, minHeight: 26),
                            onPressed: () {},
                          ),
                          IconButton(
                            icon: const Icon(Icons.skip_previous_rounded),
                            iconSize: 22,
                            color: Colors.white,
                            splashRadius: 16,
                            padding: EdgeInsets.zero,
                            constraints:
                            const BoxConstraints(minWidth: 28, minHeight: 28),
                            onPressed: widget.onPrevious,
                          ),
                          GestureDetector(
                            onTap: widget.onTogglePlayPause,
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: accent,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: accent.withValues(alpha: 0.40),
                                    blurRadius: 10,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Icon(
                                widget.media.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.black,
                                size: 22,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.skip_next_rounded),
                            iconSize: 22,
                            color: Colors.white,
                            splashRadius: 16,
                            padding: EdgeInsets.zero,
                            constraints:
                            const BoxConstraints(minWidth: 28, minHeight: 28),
                            onPressed: widget.onNext,
                          ),
                          IconButton(
                            icon: const Icon(Icons.repeat_rounded),
                            iconSize: 18,
                            color: AppColors.textSecondary,
                            splashRadius: 14,
                            padding: EdgeInsets.zero,
                            constraints:
                            const BoxConstraints(minWidth: 26, minHeight: 26),
                            onPressed: () {},
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}