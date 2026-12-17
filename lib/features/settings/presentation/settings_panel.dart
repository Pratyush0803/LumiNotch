import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:screen_retriever/screen_retriever.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/window/tray_service.dart';
import '../../../core/window/display_layout.dart';
import '../../../core/window/window_service.dart';
import '../domain/app_settings.dart';
import '../../companion/state/stash.dart';
import 'dart:io';
import '../state/settings_notifier.dart';
import '../../updater/presentation/update_view.dart';
import '../../media/presentation/visualizer_style_picker.dart';
import '../../notch/presentation/notch_style.dart';

class _TabDef {
  final String label;
  final IconData icon;
  const _TabDef(this.label, this.icon);
}

class SettingsPanel extends ConsumerStatefulWidget {
  final VoidCallback onClose;
  final ValueChanged<Offset>? onDragHeader;

  const SettingsPanel({
    super.key,
    required this.onClose,
    this.onDragHeader,
  });

  @override
  ConsumerState<SettingsPanel> createState() => _SettingsPanelState();
}

class _SettingsPanelState extends ConsumerState<SettingsPanel> {
  bool _monitorFailed = false;
  int _selectedTab = 0;
  late final _displays =
      ScreenRetriever.instance.getAllDisplays().catchError((_) => <Display>[]);

  static const List<_TabDef> _tabs = [
    _TabDef('General', Icons.tune_rounded),
    _TabDef('Notch', Icons.crop_landscape_rounded),
    _TabDef('Lyrics', Icons.lyrics_rounded),
    _TabDef('Tools', Icons.widgets_outlined),
    _TabDef('About', Icons.info_outline_rounded),
  ];

  // Same palette values already used by the old panel.
  static const Color _cardBg = Color(0xFF181820);
  static const Color _cardBorder = Color(0x22FFFFFF);
  static const Color _hairline = Color(0x14FFFFFF);
  static const Color _chipBg = Color(0xFF1C1C22);
  static const Color _subtle = Color(0xB8FFFFFF);
  static const Color _danger = Color(0xFFFF5252);

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final accent = settings.accentMode == 'artwork'
        ? AppColors.brandCoral
        : AppColors.resolveAccent(accentMode: settings.accentMode);

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(),
          const SizedBox(height: 8),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: 108, child: _buildSidebar(accent)),
                Container(
                  width: 1,
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  color: _hairline,
                ),
                Expanded(
                  child: KeyedSubtree(
                    key: ValueKey(_selectedTab),
                    child: switch (_selectedTab) {
                      0 => _buildGeneralTab(settings, notifier, accent),
                      1 => _buildNotchTab(settings, notifier, accent),
                      2 => _buildLyricsTab(settings, notifier, accent),
                      3 => _tools(settings, notifier, accent),
                      _ => _buildAboutTab(accent),
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Header + sidebar
  // ---------------------------------------------------------------------------

  Widget _buildHeader() {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanUpdate: (details) => widget.onDragHeader?.call(details.delta),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: Image.asset(
              'assets/branding/png/notchnook_icon_256.png',
              width: 20,
              height: 20,
              filterQuality: FilterQuality.medium,
            ),
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              '$kAppName settings',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 18),
            color: const Color(0x99FFFFFF),
            tooltip: 'Close settings',
            splashRadius: 14,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
            onPressed: widget.onClose,
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar(Color accent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < _tabs.length; i++) _buildSidebarItem(i, accent),
        const Spacer(),
        // Single place to quit the app.
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _confirmShutdown(context),
          child: Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: const Row(
              children: [
                Icon(Icons.power_settings_new_rounded,
                    size: 15, color: _danger),
                SizedBox(width: 8),
                Text(
                  'Quit',
                  style: TextStyle(
                    color: _danger,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSidebarItem(int index, Color accent) {
    final tab = _tabs[index];
    final selected = _selectedTab == index;
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _selectedTab = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color:
                selected ? accent.withValues(alpha: 0.16) : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            children: [
              Icon(
                tab.icon,
                size: 16,
                color: selected ? accent : const Color(0x99FFFFFF),
              ),
              const SizedBox(width: 8),
              Flexible(
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        tab.label,
                        style: TextStyle(
                          color:
                              selected ? Colors.white : const Color(0x99FFFFFF),
                          fontSize: 12.5,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ))),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Tab: General
  // ---------------------------------------------------------------------------

  Widget _buildGeneralTab(
    AppSettings settings,
    SettingsNotifier notifier,
    Color accent,
  ) {
    return ListView(
      padding: const EdgeInsets.only(right: 4),
      children: [
        _section('Behaviour', [
          _switchRow(
            'Launch at login',
            'Start $kAppName when you sign in',
            settings.launchAtStartup,
            (v) => notifier.setLaunchAtStartup(v),
            accent,
          ),
          _switchRow(
            'Expand on hover',
            'Open the notch when the cursor reaches it',
            settings.triggerOnHover,
            (v) => notifier.setTriggerOnHover(v),
            accent,
          ),
          _switchRow(
            'Double-tap to hide or show',
            'Double-tap the notch or the sliver',
            settings.doubleTapToHide,
            (v) =>
                notifier.updateSettings(settings.copyWith(doubleTapToHide: v)),
            accent,
          ),
          _switchRow(
              'Reduce motion',
              'Instant panel and notch transitions',
              settings.reduceMotion,
              (v) =>
                  notifier.updateSettings(settings.copyWith(reduceMotion: v)),
              accent),
          _row(
              title: 'Collapse after',
              trailing: Text('${settings.autoCollapseDelayMs} ms')),
          _slider(
              child: Slider(
                  min: 500,
                  max: 2500,
                  divisions: 20,
                  activeColor: accent,
                  value: settings.autoCollapseDelayMs.toDouble(),
                  onChanged: (v) => notifier.updateSettings(
                      settings.copyWith(autoCollapseDelayMs: v.round())))),
        ]),
        FutureBuilder<List<Display>>(
            future: _displays,
            builder: (context, snapshot) {
              final choices = {'primary': 'Main display'};
              for (final (i, d) in (snapshot.data ?? <Display>[]).indexed) {
                if (monitorKey(d).isNotEmpty) {
                  choices[monitorKey(d)] =
                      'Display ${i + 1} · ${d.size.width.round()} × ${d.size.height.round()}';
                }
              }
              if (choices.length <= 2 && settings.targetDisplay == 'primary') {
                return const SizedBox.shrink();
              }
              choices.putIfAbsent(settings.targetDisplay, () => 'Disconnected');
              return _section('Display', [
                _row(
                    title: 'Placement',
                    subtitle: 'Applies after closing overlays',
                    trailing: DropdownButton<String>(
                        value: settings.targetDisplay,
                        dropdownColor: _chipBg,
                        items: [
                          for (final c in choices.entries)
                            DropdownMenuItem(
                                value: c.key,
                                child: Text(c.value,
                                    style: const TextStyle(fontSize: 12)))
                        ],
                        onChanged: (id) => notifier.updateSettings(
                            settings.copyWith(targetDisplay: id))))
              ]);
            }),
        _section('Appearance', [
          _row(
            title: 'Accent',
            trailing: DropdownButton<String>(
                value: settings.accentMode,
                dropdownColor: _chipBg,
                isDense: true,
                items: [
                  for (final mode in kAccentModes)
                    DropdownMenuItem(
                        value: mode,
                        child: Text(mode,
                            style: TextStyle(
                                fontSize: 13,
                                color:
                                    AppColors.resolveAccent(accentMode: mode))))
                ],
                onChanged: (v) =>
                    notifier.updateSettings(settings.copyWith(accentMode: v))),
          ),
        ]),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Tab: Notch
  // ---------------------------------------------------------------------------

  Widget _buildNotchTab(
    AppSettings settings,
    SettingsNotifier notifier,
    Color accent,
  ) {
    return ListView(
      padding: const EdgeInsets.only(right: 4),
      children: [
        _buildPreview(settings, accent),
        const SizedBox(height: 12),
        _section('Size', [_sizeBlock(settings, notifier, accent)]),
        _section('Closed notch', [
          _row(
            title: 'Left slot',
            trailing: _slotDropdown(
              settings.closedLeft,
              (slot) =>
                  notifier.updateSettings(settings.copyWith(closedLeft: slot)),
            ),
          ),
          _row(
            title: 'Right slot',
            trailing: _slotDropdown(
              settings.closedRight,
              (slot) =>
                  notifier.updateSettings(settings.copyWith(closedRight: slot)),
            ),
          ),
          _switchRow(
            'Battery percentage',
            'Show the number next to the battery icon',
            settings.batteryShowPercentage,
            (v) => notifier
                .updateSettings(settings.copyWith(batteryShowPercentage: v)),
            accent,
          ),
          _row(
            title: 'Clock format',
            trailing: _segmented<ClockFormat>(
              options: const [
                (ClockFormat.h12, '12h'),
                (ClockFormat.h24, '24h'),
              ],
              value: settings.clockFormat,
              accent: accent,
              onChanged: (v) =>
                  notifier.updateSettings(settings.copyWith(clockFormat: v)),
            ),
          ),
        ]),
        _section('Style', [
          _pickerBlock(
            'Notch style',
            'Customize the look and shape of the notch',
            NotchStylePicker(accent: accent),
          ),
        ]),
        _section('Visualizer', [
          _pickerBlock(
            'Visualizer style',
            'Shown in the notch while music plays',
            VisualizerStylePicker(accent: accent),
          ),
        ]),
      ],
    );
  }

  /// Tiny live mock of the closed notch that reacts to scale, slots and accent.
  Widget _buildPreview(AppSettings s, Color accent) {
    final scale = s.scaleFactor.clamp(
      NotchDimensions.minScale,
      NotchDimensions.maxScale,
    );
    final activeSlots = [s.closedLeft, s.closedRight]
        .where((e) => e != ClosedSlotType.nothing)
        .length;
    final baseW = activeSlots >= 2
        ? NotchDimensions.richIdleWidth
        : (activeSlots == 1
            ? NotchDimensions.singleSlotIdleWidth
            : NotchDimensions.idleWidth);
    final baseH = activeSlots > 0
        ? NotchDimensions.richIdleHeight
        : NotchDimensions.idleHeight;
    final radius = (activeSlots > 0
            ? NotchDimensions.richIdleRadiusValue
            : NotchDimensions.idleRadiusValue) *
        scale;

    return Container(
      height: 74,
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _cardBorder, width: 0.8),
      ),
      child: Stack(
        children: [
          const Positioned(
            left: 10,
            top: 8,
            child: Text(
              'PREVIEW',
              style: TextStyle(
                color: _subtle,
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.8,
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.topCenter,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: baseW * scale,
                height: baseH * scale,
                padding: EdgeInsets.symmetric(horizontal: 14 * scale),
                decoration: BoxDecoration(
                  color: AppColors.notchBlack,
                  borderRadius:
                      BorderRadius.vertical(bottom: Radius.circular(radius)),
                  border: Border.all(color: AppColors.notchBorder, width: 0.8),
                ),
                child: Builder(
                  builder: (context) {
                    final leftSlot = s.closedLeft != ClosedSlotType.nothing
                        ? _previewSlot(s.closedLeft, s, accent, scale)
                        : null;
                    final rightSlot = s.closedRight != ClosedSlotType.nothing
                        ? _previewSlot(s.closedRight, s, accent, scale)
                        : null;
                    final centerBadge = Container(
                      width: 14 * scale,
                      height: 14 * scale,
                      decoration: BoxDecoration(
                        color: const Color(0x1AFFFFFF),
                        borderRadius: BorderRadius.circular(3.5 * scale),
                      ),
                      padding: EdgeInsets.all(1.5 * scale),
                      child: Image.asset(
                        'assets/branding/png/notchnook_icon_256.png',
                        fit: BoxFit.contain,
                      ),
                    );

                    if (leftSlot != null && rightSlot != null) {
                      return Row(
                        children: [
                          Expanded(
                              child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: leftSlot)),
                          centerBadge,
                          Expanded(
                              child: Align(
                                  alignment: Alignment.centerRight,
                                  child: rightSlot)),
                        ],
                      );
                    } else if (leftSlot == null && rightSlot != null) {
                      return Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            centerBadge,
                            SizedBox(width: 8 * scale),
                            rightSlot,
                          ],
                        ),
                      );
                    } else if (leftSlot != null && rightSlot == null) {
                      return Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            leftSlot,
                            SizedBox(width: 8 * scale),
                            centerBadge,
                          ],
                        ),
                      );
                    } else {
                      return Center(child: centerBadge);
                    }
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _previewSlot(
      ClosedSlotType type, AppSettings s, Color accent, double scale) {
    final iconSize = 12.0 * scale;
    final textStyle = TextStyle(
      color: Colors.white,
      fontSize: 10 * scale,
      fontWeight: FontWeight.w600,
    );
    switch (type) {
      case ClosedSlotType.battery:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.battery_full_rounded,
                size: iconSize, color: Colors.white),
            if (s.batteryShowPercentage) ...[
              SizedBox(width: 2 * scale),
              Text('87%', style: textStyle),
            ],
          ],
        );
      case ClosedSlotType.clockDate:
        return Text(s.clockFormat == ClockFormat.h12 ? '9:41' : '09:41',
            style: textStyle);
      case ClosedSlotType.visualizer:
        return Icon(Icons.graphic_eq_rounded,
            size: iconSize + 2, color: accent);
      case ClosedSlotType.weather:
        return Icon(Icons.wb_sunny_rounded,
            size: iconSize, color: Colors.white);
      case ClosedSlotType.nothing:
        return const SizedBox.shrink();
    }
  }

  Widget _sizeBlock(
    AppSettings settings,
    SettingsNotifier notifier,
    Color accent,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Notch size',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Scale for small or large displays',
                      style: TextStyle(color: _subtle, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                      color: accent.withValues(alpha: 0.4), width: 0.8),
                ),
                child: Text(
                  '${settings.notchScale}%',
                  style: TextStyle(
                    color: accent,
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Text('50%',
                  style: TextStyle(color: Color(0x66FFFFFF), fontSize: 9.5)),
              Expanded(
                child: _slider(
                  child: Slider(
                    value: settings.notchScale.toDouble().clamp(
                          AppSettings.minNotchScale.toDouble(),
                          AppSettings.maxNotchScale.toDouble(),
                        ),
                    min: AppSettings.minNotchScale.toDouble(),
                    max: AppSettings.maxNotchScale.toDouble(),
                    divisions: 22,
                    activeColor: accent,
                    inactiveColor: const Color(0x22FFFFFF),
                    onChanged: (v) => notifier.setNotchScale(v.round()),
                  ),
                ),
              ),
              const Text('160%',
                  style: TextStyle(color: Color(0x66FFFFFF), fontSize: 9.5)),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: _segmented<int>(
                  expand: true,
                  options: const [
                    (75, '75%'),
                    (100, '100%'),
                    (125, '125%'),
                    (150, '150%'),
                  ],
                  value: settings.notchScale,
                  accent: accent,
                  onChanged: (v) => notifier.setNotchScale(v),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () async {
                  double displayWidth = 1920.0;
                  try {
                    final display =
                        await WindowService.instance.currentDisplay();
                    displayWidth = display.size.width;
                  } catch (_) {}
                  notifier.setNotchScale(
                    AppSettings.recommendedScaleForDisplayWidth(displayWidth),
                  );
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF262632),
                    borderRadius: BorderRadius.circular(8),
                    border:
                        Border.all(color: const Color(0x33FFFFFF), width: 0.8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.auto_awesome_rounded, size: 12, color: accent),
                      const SizedBox(width: 4),
                      const Text(
                        'Auto',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pickerBlock(String title, String subtitle, Widget picker) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(subtitle, style: const TextStyle(color: _subtle, fontSize: 11)),
          const SizedBox(height: 8),
          picker,
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Tab: Lyrics (sync + floating mode)
  // ---------------------------------------------------------------------------

  Widget _buildLyricsTab(
    AppSettings settings,
    SettingsNotifier notifier,
    Color accent,
  ) {
    final offset = settings.lyricsOffsetMs;
    return ListView(
      padding: const EdgeInsets.only(right: 4),
      children: [
        _section('Sync', [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Lyrics sync offset',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${offset > 0 ? '+' : ''}$offset ms',
                      style: TextStyle(
                        color: accent,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () => notifier.setLyricsOffset(0),
                      child: Icon(
                        Icons.restart_alt_rounded,
                        size: 16,
                        color: offset == 0
                            ? const Color(0x33FFFFFF)
                            : const Color(0x99FFFFFF),
                      ),
                    ),
                  ],
                ),
                _slider(
                  child: Slider(
                    value: offset
                        .clamp(-AppSettings.maxLyricsOffsetMs,
                            AppSettings.maxLyricsOffsetMs)
                        .toDouble(),
                    min: -AppSettings.maxLyricsOffsetMs.toDouble(),
                    max: AppSettings.maxLyricsOffsetMs.toDouble(),
                    divisions: 30,
                    activeColor: accent,
                    inactiveColor: const Color(0x22FFFFFF),
                    onChanged: (v) => notifier.setLyricsOffset(v.round()),
                  ),
                ),
                const Text(
                  'Synced lyrics come from LRCLIB and are cached locally for offline playback.',
                  style: TextStyle(color: _subtle, fontSize: 12, height: 1.355),
                ),
              ],
            ),
          ),
        ]),
        _section('Floating lyrics', [
          _row(
            title: 'Desktop mode',
            subtitle:
                'Click-through overlay. Drag the lyrics to move them; double-tap the bezel notch to exit.',
            trailing: GestureDetector(
              onTap: () {
                widget.onClose();
                TrayService.instance.onToggleFloatingLyrics?.call();
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: accent.withValues(alpha: 0.5), width: 0.8),
                ),
                child: const Text(
                  'Start',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ]),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Tab: About
  // ---------------------------------------------------------------------------

  Widget _buildAboutTab(Color accent) {
    return ListView(
      padding: const EdgeInsets.only(right: 4, top: 4),
      children: [
        Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                'assets/branding/png/notchnook_icon_256.png',
                width: 40,
                height: 40,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    kAppName,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Version $kAppVersion',
                    style: TextStyle(color: Color(0x99FFFFFF), fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        const Text(
          'A modern desktop dynamic notch experience for Windows with synchronized lyrics and media intelligence.',
          style:
              TextStyle(color: Color(0xCCFFFFFF), fontSize: 11.5, height: 1.4),
        ),
        const SizedBox(height: 14),
        _section('Updates', [
          Padding(
            padding: const EdgeInsets.all(12),
            child: UpdateView(accent: accent),
          ),
        ]),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Building blocks
  // ---------------------------------------------------------------------------

  /// Uppercase header + rounded card whose children are split by hairlines.
  Widget _section(String title, List<Widget> children) {
    final items = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      if (i > 0) {
        items.add(const Divider(height: 1, thickness: 1, color: _hairline));
      }
      items.add(children[i]);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 0, 6),
            child: Text(
              title.toUpperCase(),
              style: const TextStyle(
                color: _subtle,
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.8,
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _cardBorder, width: 0.8),
            ),
            child: Column(children: items),
          ),
        ],
      ),
    );
  }

  Widget _row({
    required String title,
    String? subtitle,
    required Widget trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle,
                    style: const TextStyle(
                        color: _subtle, fontSize: 12, height: 1.35),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          trailing,
        ],
      ),
    );
  }

  Widget _switchRow(
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged,
    Color accent,
  ) {
    return _row(
      title: title,
      subtitle: subtitle,
      trailing: SizedBox(
        height: 26,
        child: FittedBox(
          child: Switch(
            value: value,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            activeThumbColor: Colors.white,
            activeTrackColor: accent,
            inactiveThumbColor: const Color(0xFFDDDDDD),
            inactiveTrackColor: const Color(0xFF33333A),
            onChanged: onChanged,
          ),
        ),
      ),
    );
  }

  Widget _tools(AppSettings s, SettingsNotifier n, Color accent) =>
      ListView(children: [
        _section('Live activities', [
          _switchRow(
              'Timer in closed notch',
              'Show progress and completion while collapsed',
              s.showTimer,
              (v) => n.updateSettings(s.copyWith(showTimer: v)),
              accent),
          _switchRow(
              'Timer and reminder sound',
              'Play a Windows sound when a timer or reminder is due',
              s.timerSound,
              (v) => n.updateSettings(s.copyWith(timerSound: v)),
              accent),
          _switchRow(
              'Battery status and alerts',
              'Show power changes on supported devices',
              s.batteryEnabled,
              (v) => n.updateSettings(s.copyWith(batteryEnabled: v)),
              accent),
          _switchRow(
              'Clock seconds',
              'Update the clock every second',
              s.clockShowSeconds,
              (v) => n.updateSettings(s.copyWith(clockShowSeconds: v)),
              accent),
        ]),
        _section('Privacy', [
          if (Platform.isWindows)
            _switchRow(
                'Automatic clipboard history',
                'This session only. Copied text and images may contain secrets.',
                ref.watch(monitorProvider), (enabled) async {
              final active =
                  await ref.read(monitorProvider.notifier).setEnabled(enabled);
              if (mounted && enabled && !active) {
                setState(() => _monitorFailed = true);
              }
            }, accent),
          if (_monitorFailed && !ref.watch(monitorProvider))
            const Text('Windows could not start clipboard history.',
                style: TextStyle(fontSize: 12)),
          _row(
              title: 'Clip limit',
              subtitle: 'Pins are kept when lowering the limit',
              trailing: _segmented<int>(
                  options: const [(5, '5'), (10, '10'), (20, '20'), (50, '50')],
                  value: s.clipLimit,
                  accent: accent,
                  onChanged: (v) =>
                      n.updateSettings(s.copyWith(clipLimit: v)))),
          _switchRow(
              'Expire shelf items',
              'Remove unpinned references after one hour',
              s.expireShelf,
              (v) => n.updateSettings(s.copyWith(expireShelf: v)),
              accent),
          _switchRow(
              'Online music lookup',
              'Send track details for lyrics and missing artwork',
              s.onlineLookup,
              (v) => n.updateSettings(s.copyWith(onlineLookup: v)),
              accent),
          const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                  'Automatic history starts off. Save clipboard imports one item. Clips, tasks, reminders and file paths stay in memory until you quit, including pins.',
                  style:
                      TextStyle(fontSize: 12, color: AppColors.textSecondary))),
        ]),
        _section('Controls', [
          const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                  'Click to open. Right-click for settings. Drop files onto the notch on Windows. While editing, use Ctrl + 1–7 to switch panels or Escape to collapse.',
                  style: TextStyle(fontSize: 12)))
        ])
      ]);

  Widget _slotDropdown(
    ClosedSlotType current,
    ValueChanged<ClosedSlotType> onChanged,
  ) {
    const names = <ClosedSlotType, String>{
      ClosedSlotType.battery: 'Battery',
      ClosedSlotType.clockDate: 'Clock/Date',
      ClosedSlotType.visualizer: 'Visualizer',
      ClosedSlotType.weather: 'Weather',
      ClosedSlotType.nothing: 'Nothing',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: _chipBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _cardBorder, width: 0.8),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<ClosedSlotType>(
          value: current,
          isDense: true,
          dropdownColor: _chipBg,
          borderRadius: BorderRadius.circular(8),
          icon: const Icon(Icons.keyboard_arrow_down_rounded,
              size: 16, color: Color(0x99FFFFFF)),
          style: const TextStyle(color: Colors.white, fontSize: 12),
          items: ClosedSlotType.values
              .where((s) => s != ClosedSlotType.weather)
              .map((s) =>
                  DropdownMenuItem(value: s, child: Text(names[s] ?? s.name)))
              .toList(),
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }

  /// Compact segmented control used instead of dropdowns for short choices.
  Widget _segmented<T>({
    required List<(T, String)> options,
    required T value,
    required Color accent,
    required ValueChanged<T> onChanged,
    bool expand = false,
  }) {
    final segments = options.map((o) {
      final selected = o.$1 == value;
      final seg = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(o.$1),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color:
                selected ? accent.withValues(alpha: 0.22) : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color:
                  selected ? accent.withValues(alpha: 0.7) : Colors.transparent,
              width: 0.8,
            ),
          ),
          child: Text(
            o.$2,
            style: TextStyle(
              color: selected ? Colors.white : AppColors.textSecondary,
              fontSize: 11,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      );
      return expand ? Expanded(child: seg) : seg;
    }).toList();

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: const Color(0x11FFFFFF),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          children: segments),
    );
  }

  Widget _slider({required Widget child}) {
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 2.5,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5.0),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 12.0),
      ),
      child: child,
    );
  }

  // ---------------------------------------------------------------------------
  // Shutdown dialog (unchanged)
  // ---------------------------------------------------------------------------

  void _confirmShutdown(BuildContext context) {
    showDialog(
      context: context,
      barrierColor: const Color(0x66000000),
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E26),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0x28FFFFFF), width: 0.8),
        ),
        titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
        contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        title: Row(
          children: const [
            Icon(Icons.power_settings_new_rounded, color: _danger, size: 20),
            SizedBox(width: 8),
            Text(
              'Shut Down $kAppName?',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        content: const Text(
          'Are you sure you want to quit $kAppName? This will close the notch overlay and all background services.',
          style:
              TextStyle(color: Color(0xCCFFFFFF), fontSize: 12.5, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Color(0x99FFFFFF), fontSize: 12.5),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _danger,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              TrayService.instance.quitApp();
            },
            child: const Text(
              'Shut Down',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
