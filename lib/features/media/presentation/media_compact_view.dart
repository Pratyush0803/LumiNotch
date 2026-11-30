import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../settings/state/settings_notifier.dart';
import '../data/audio_spectrum_service.dart';
import '../domain/media_state.dart';
import 'audio_visualizer.dart';
import 'music_banner.dart';

class MediaCompactView extends ConsumerWidget {
  final MediaState media;
  final VoidCallback onTogglePlayPause;

  const MediaCompactView({
    super.key,
    required this.media,
    required this.onTogglePlayPause,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vizStyle =
    ref.watch(settingsProvider.select((s) => s.visualizerStyle));
    final accent = AppColors.ensureVisibleAccent(
      media.dominantColor ?? AppColors.accentDefault,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10.0),
      child: Row(
        children: [
          // Album banner
          MusicBanner(
            size: 28,
            media: media,
            borderRadius: BorderRadius.circular(6.0),
          ),
          const SizedBox(width: 10),
          // Title & Artist
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  media.title.isNotEmpty ? media.title : 'Not Playing',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (media.artist.isNotEmpty)
                  Text(
                    media.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 10,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Audio Visualizer / Play-pause trigger
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTogglePlayPause,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: AudioVisualizer(
                isPlaying: media.isPlaying,
                barColor: accent,
                height: 14,
                barWidth: 2.5,
                style: vizStyle,
                spectrum: AudioSpectrumService.instance.spectrum,
              ),
            ),
          ),
        ],
      ),
    );
  }
}