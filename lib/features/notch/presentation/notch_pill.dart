import 'package:flutter/material.dart';
import '../../media/domain/media_state.dart';
import 'notch_center_banner.dart';

/// Legacy alias for [NotchCenterBanner]. The fake hardware camera cutout
/// has been removed and replaced by the dynamic music banner and brand badge.
class NotchPill extends StatelessWidget {
  final double scale;
  final MediaState? media;

  const NotchPill({
    super.key,
    this.scale = 1.0,
    this.media,
  });

  @override
  Widget build(BuildContext context) {
    return NotchCenterBanner(
      scale: scale,
      media: media,
    );
  }
}
