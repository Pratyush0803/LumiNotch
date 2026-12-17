import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../settings/domain/app_settings.dart';
import '../../settings/state/settings_notifier.dart';
import '../data/audio_spectrum_service.dart';
import 'audio_visualizer.dart';

/// Grid of live-animated tiles, one per [VisualizerStyle]. Tapping a tile
/// selects it and saves the choice into [AppSettings].
class VisualizerStylePicker extends ConsumerWidget {
  final Color accent;

  const VisualizerStylePicker({super.key, required this.accent});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected =
        ref.watch(settingsProvider.select((s) => s.visualizerStyle));
    final notifier = ref.read(settingsProvider.notifier);

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final style in VisualizerStyle.values)
          _StyleTile(
            style: style,
            accent: accent,
            selected: style == selected,
            onTap: () => notifier.setVisualizerStyle(style),
          ),
      ],
    );
  }
}

class _StyleTile extends StatefulWidget {
  final VisualizerStyle style;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  const _StyleTile({
    required this.style,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_StyleTile> createState() => _StyleTileState();
}

class _StyleTileState extends State<_StyleTile> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.ensureVisibleAccent(widget.accent);
    final isSelected = widget.selected;

    Color bg;
    if (isSelected) {
      bg = accent.withValues(alpha: 0.15);
    } else if (_isHovered) {
      bg = const Color(0x1EFFFFFF);
    } else {
      bg = const Color(0x0EFFFFFF);
    }

    Color borderColor;
    if (isSelected) {
      borderColor = accent;
    } else if (_isHovered) {
      borderColor = Colors.white.withValues(alpha: 0.28);
    } else {
      borderColor = const Color(0x18FFFFFF);
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          width: 82,
          height: 72,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: borderColor,
              width: isSelected ? 1.5 : 0.8,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.22),
                      blurRadius: 10,
                      spreadRadius: -1,
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Center(
                  child: widget.style == VisualizerStyle.off
                      ? const Icon(
                          Icons.visibility_off_rounded,
                          size: 19,
                          color: AppColors.textMuted,
                        )
                      : AudioVisualizer(
                          isPlaying: _isHovered,
                          barColor: isSelected ? accent : Colors.white70,
                          height: 22,
                          barWidth: 2.8,
                          style: widget.style,
                          spectrum: AudioSpectrumService.instance.spectrum,
                        ),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isSelected) ...[
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    widget.style.label,
                    style: TextStyle(
                      color: isSelected
                          ? AppColors.textPrimary
                          : (_isHovered
                              ? AppColors.textPrimary
                              : AppColors.textSecondary),
                      fontSize: 11,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                      letterSpacing: -0.1,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
