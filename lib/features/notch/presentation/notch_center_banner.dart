import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../media/domain/media_state.dart';
import '../../media/presentation/music_banner.dart';
import '../../media/state/media_notifier.dart';

/// Center notch element displaying the music banner when media is active,
/// or a clean NotchNook brand badge when idle (replacing the camera lens cutout).
class NotchCenterBanner extends ConsumerWidget {
  final double scale;
  final MediaState? media;

  const NotchCenterBanner({
    super.key,
    this.scale = 1.0,
    this.media,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = scale.clamp(NotchDimensions.minScale, NotchDimensions.maxScale);
    final MediaState activeMedia = media ?? ref.watch(mediaProvider);

    if (activeMedia.hasMedia &&
        (activeMedia.isPlaying || activeMedia.title.isNotEmpty)) {
      return Center(
        child: MusicBanner(
          size: 24.0 * s,
          borderRadius: BorderRadius.circular(6.0 * s),
          media: activeMedia,
          showGlow: true,
        ),
      );
    }

    // Clean NotchNook brand badge when no media is playing
    return Center(
      child: Container(
        width: 20.0 * s,
        height: 20.0 * s,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(5.0 * s),
          color: const Color(0x14FFFFFF),
          border: Border.all(
            color: const Color(0x22FFFFFF),
            width: 0.6,
          ),
        ),
        padding: EdgeInsets.all(2.5 * s),
        child: Image.asset(
          'assets/branding/png/notchnook_icon_256.png',
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}
