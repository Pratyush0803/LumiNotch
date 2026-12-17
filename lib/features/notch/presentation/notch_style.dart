import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'liquid_notch.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/app_theme.dart';
import '../../media/presentation/moving_color_mesh.dart';
import 'smooth_notch_painter.dart';

// -----------------------------------------------------------------------------
// Style enum
// -----------------------------------------------------------------------------

enum NotchStyle {
  /// Black body with curved wings that merge into the screen top (default).
  classic('Classic'),

  /// Fully rounded pill, detached a few pixels from the top edge while closed.
  island('Island'),

  /// Detached floating pill filled with slow moving colors taken from the album art.
  islandMesh('Artwork Island'),

  /// Smaller low-profile version of the closed notch.
  slim('Slim'),

  /// Refractive lens following the bezel and both concave wings.
  liquidGlass('Liquid Glass'),

  /// Body filled with slow moving colors taken from the album art.
  mesh('Artwork'),

  /// Black body with the edge drawn in the accent color.
  outline('Outline'),

  /// Floating detached pill rendered in Apple-style liquid glass.
  liquidGlassIsland('Liquid Island');

  final String label;
  const NotchStyle(this.label);

  static NotchStyle fromName(String? name) => NotchStyle.values.firstWhere(
        (s) => s.name == (name == 'glass' ? 'liquidGlass' : name),
        orElse: () => NotchStyle.classic,
      );
}

// -----------------------------------------------------------------------------
// Saved setting
// -----------------------------------------------------------------------------

const String _kNotchStyleKey = 'setting_notch_style';

class NotchStyleNotifier extends Notifier<NotchStyle> {
  @override
  NotchStyle build() {
    _load();
    return NotchStyle.classic;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      state = NotchStyle.fromName(prefs.getString(_kNotchStyleKey));
    } catch (_) {
      // Provider disposed before the load finished, or prefs unavailable.
    }
  }

  Future<void> select(NotchStyle style) async {
    state = style;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kNotchStyleKey, style.name);
    } catch (_) {}
  }
}

final notchStyleProvider = NotifierProvider<NotchStyleNotifier, NotchStyle>(
  NotchStyleNotifier.new,
);

// -----------------------------------------------------------------------------
// Renderer
// -----------------------------------------------------------------------------

/// Draws the notch body for the chosen [style] and lays [child] inside it.
///
/// Drop-in replacement for the CustomPaint + ClipPath + ColoredBox stack in
/// NotchShell. It must be given tight constraints (put it inside a SizedBox).
class NotchStyleBody extends StatelessWidget {
  final NotchStyle style;

  /// Wing radius at the top corners (already scaled).
  final double topWing;

  /// Bottom corner radius (already animated by the shell).
  final double bottomRadius;

  /// Border color the shell would normally use for the classic look.
  final Color borderColor;

  final Color accent;

  /// Dominant album-art color; falls back to [accent].
  final Color? artColor;
  final Uint8List? artwork;

  final bool isPlaying;

  /// idle, compact or hover peek.
  final bool isCollapsed;

  /// Plain closed idle state (the only state the Slim style shrinks).
  final bool isIdle;

  /// Sliver / hidden state. Always drawn Classic so the sliver stays intact.
  final bool isHidden;

  /// Size the notch content is laid out at.
  final Size contentSize;

  final double scale;
  final Widget child;

  const NotchStyleBody({
    super.key,
    required this.style,
    required this.topWing,
    required this.bottomRadius,
    required this.borderColor,
    required this.accent,
    required this.isPlaying,
    required this.isCollapsed,
    required this.contentSize,
    required this.child,
    this.artColor,
    this.artwork,
    this.isIdle = false,
    this.isHidden = false,
    this.scale = 1.0,
  });

  static const double _slimFactor = 0.78;
  static const double _islandGap = 5.0;

  NotchStyle get _style => isHidden ? NotchStyle.classic : style;

  @override
  Widget build(BuildContext context) {
    final shrink = _style == NotchStyle.slim && isIdle;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: shrink ? _slimFactor : 1.0),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (context, f, _) {
        final body = _buildBody(f);
        if (f == 1.0) return body;
        return Align(
          alignment: Alignment.topCenter,
          child: FractionallySizedBox(
            widthFactor: f,
            heightFactor: f,
            child: body,
          ),
        );
      },
    );
  }

  Widget _content(double f, {required bool wingPadding}) {
    Widget content = OverflowBox(
      alignment: isCollapsed ? Alignment.center : Alignment.topCenter,
      minWidth: contentSize.width,
      maxWidth: contentSize.width,
      minHeight: contentSize.height,
      maxHeight: contentSize.height,
      child: child,
    );
    if (f != 1.0) content = Transform.scale(scale: f, child: content);
    if (wingPadding) {
      content = Padding(
        padding: EdgeInsets.symmetric(horizontal: topWing * f),
        child: content,
      );
    }
    return content;
  }

  Widget _buildBody(double f) {
    final wing = topWing * f;
    final radius = bottomRadius * f;

    switch (_style) {
      case NotchStyle.island:
        return _island();

      case NotchStyle.islandMesh:
        return _island(
          fill: MovingColorMesh(
            key: const ValueKey('island_mesh'),
            baseColor: artColor ?? accent,
            isPlaying: isPlaying,
            intensity: 0.7,
            child: const SizedBox.expand(),
          ),
        );

      case NotchStyle.liquidGlassIsland:
        return _island(isLiquid: true);

      case NotchStyle.liquidGlass:
        return ClipPath(
          clipper: SmoothNotchClipper(topRadius: wing, bottomRadius: radius),
          child: LiquidNotch(
            wing: wing,
            radius: radius,
            scale: scale,
            accent: artColor ?? accent,
            artwork: artwork,
            child: _content(f, wingPadding: true),
          ),
        );

      case NotchStyle.mesh:
        return _smooth(
          content: _content(f, wingPadding: true),
          wing: wing,
          radius: radius,
          fill: MovingColorMesh(
            key: const ValueKey('smooth_mesh'),
            baseColor: artColor ?? accent,
            isPlaying: isPlaying,
            intensity: 0.7,
            child: const SizedBox.expand(),
          ),
          border: borderColor,
          borderWidth: 0.8,
          borderOnTop: true,
        );

      case NotchStyle.outline:
        return _smooth(
          content: _content(f, wingPadding: true),
          wing: wing,
          radius: radius,
          fill: const ColoredBox(color: AppColors.notchBlack),
          border: accent.withValues(alpha: 0.9),
          borderWidth: 1.3,
          borderOnTop: true,
        );

      case NotchStyle.classic:
      case NotchStyle.slim:
        return _smooth(
          content: _content(f, wingPadding: true),
          wing: wing,
          radius: radius,
          fill: const ColoredBox(color: AppColors.notchBlack),
          border: borderColor,
          borderWidth: 0.8,
          borderOnTop: false,
        );
    }
  }

  /// Notch with the smooth concave wings, used by every style except island.
  Widget _smooth({
    required Widget content,
    required double wing,
    required double radius,
    required Widget fill,
    required Color border,
    required double borderWidth,
    required bool borderOnTop,
  }) {
    final painter = SmoothNotchBorderPainter(
      topRadius: wing,
      bottomRadius: radius,
      borderColor: border,
      strokeWidth: borderWidth,
    );

    return CustomPaint(
      painter: borderOnTop ? null : painter,
      foregroundPainter: borderOnTop ? painter : null,
      child: ClipPath(
        clipper: SmoothNotchClipper(topRadius: wing, bottomRadius: radius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(child: fill),
            content,
          ],
        ),
      ),
    );
  }

  /// Fully rounded pill. While closed it sits [_islandGap] below the top edge.
  Widget _island({Widget? fill, bool isLiquid = false}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return TweenAnimationBuilder<double>(
          tween: Tween<double>(
            end: _islandGap * scale,
          ),
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          builder: (context, gap, _) {
            final pillHeight =
                (constraints.maxHeight - gap).clamp(0.0, constraints.maxHeight);
            final fullRound = pillHeight / 2;
            final topR = isCollapsed ? fullRound : 22.0 * scale;
            final bottomR = isCollapsed ? fullRound : bottomRadius;
            final radius = BorderRadius.vertical(
              top: Radius.circular(topR),
              bottom: Radius.circular(bottomR),
            );

            final pillContent = Stack(
              fit: StackFit.expand,
              children: [
                if (fill != null) Positioned.fill(child: fill),
                _content(1.0, wingPadding: false),
              ],
            );

            Widget pillWidget;
            if (isLiquid) {
              pillWidget = GlassContainer(
                useOwnLayer: true,
                shape: LiquidRoundedSuperellipse(
                  borderRadius: topR,
                  side: const BorderSide(color: Color(0x66FFFFFF), width: 0.8),
                ),
                settings: const LiquidGlassSettings(
                  thickness: 30,
                  blur: 16,
                  refractiveIndex: 1.25,
                  glassColor: Color(0x3512121C),
                  specularSharpness: GlassSpecularSharpness.medium,
                ),
                child: pillContent,
              );
            } else {
              pillWidget = DecoratedBox(
                decoration: BoxDecoration(
                  color: fill == null ? AppColors.notchBlack : Colors.transparent,
                  borderRadius: radius,
                  border: Border.all(color: borderColor, width: 0.8),
                ),
                child: ClipRRect(
                  borderRadius: radius,
                  child: pillContent,
                ),
              );
            }

            return Padding(
              padding: EdgeInsets.only(top: gap, left: topWing, right: topWing),
              child: pillWidget,
            );
          },
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// Settings picker
// -----------------------------------------------------------------------------

/// Grid of live preview tiles, one per [NotchStyle]. Each tile is drawn by the
/// real [NotchStyleBody], so what you see is what the notch will look like.
class NotchStylePicker extends ConsumerWidget {
  final Color accent;

  const NotchStylePicker({super.key, required this.accent});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(notchStyleProvider);
    final notifier = ref.read(notchStyleProvider.notifier);

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final style in NotchStyle.values)
          _NotchStyleTile(
            style: style,
            accent: accent,
            selected: style == selected,
            onTap: () => notifier.select(style),
          ),
      ],
    );
  }
}

class _NotchStyleTile extends StatefulWidget {
  final NotchStyle style;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  const _NotchStyleTile({
    required this.style,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_NotchStyleTile> createState() => _NotchStyleTileState();
}

class _NotchStyleTileState extends State<_NotchStyleTile> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent;
    final selected = widget.selected;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 104,
          padding: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: selected
                ? const Color(0x22FFFFFF)
                : (_isHovered ? const Color(0x1AFFFFFF) : const Color(0x14FFFFFF)),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? accent
                  : (_isHovered ? Colors.white24 : const Color(0x1AFFFFFF)),
              width: selected ? 1.4 : 0.8,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.18),
                      blurRadius: 8,
                      spreadRadius: -1,
                    ),
                  ]
                : null,
          ),
          child: Column(
            children: [
              ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(9)),
                child: Container(
                  height: 44,
                  width: double.infinity,
                  color: const Color(0xFF2A2A36),
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: 92,
                    height: 26,
                    child: NotchStyleBody(
                      style: widget.style,
                      topWing: 5,
                      bottomRadius: 10,
                      borderColor: const Color(0x18FFFFFF),
                      accent: accent,
                      artColor: accent,
                      isPlaying: _isHovered,
                      isCollapsed: true,
                      isIdle: true,
                      contentSize: const Size(82, 26),
                      scale: 0.7,
                      child: _PreviewContent(accent: accent),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (selected) ...[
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
                      color: selected
                          ? AppColors.textPrimary
                          : (_isHovered
                              ? AppColors.textPrimary
                              : AppColors.textSecondary),
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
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

/// Tiny static stand-in for the closed notch content (art + bars).
class _PreviewContent extends StatelessWidget {
  final Color accent;

  const _PreviewContent({required this.accent});

  @override
  Widget build(BuildContext context) {
    Widget bar(double h) => Container(
          width: 2,
          height: h,
          margin: const EdgeInsets.only(left: 2),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(1),
          ),
        );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [bar(6), bar(10), bar(7), bar(9)],
          ),
        ],
      ),
    );
  }
}
