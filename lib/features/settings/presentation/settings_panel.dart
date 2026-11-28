import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../domain/app_settings.dart';
import '../state/settings_notifier.dart';

class SettingsPanel extends ConsumerStatefulWidget {
  final VoidCallback onClose;

  const SettingsPanel({
    super.key,
    required this.onClose,
  });

  @override
  ConsumerState<SettingsPanel> createState() => _SettingsPanelState();
}

class _SettingsPanelState extends ConsumerState<SettingsPanel> {
  int _selectedTab = 0;

  final List<String> _tabs = [
    'General',
    'Lyrics',
    'Floating',
    'Appearance',
    'About',
  ];

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final accent = settings.accentMode == 'artwork'
        ? AppColors.brandCoral
        : AppColors.resolveAccent(accentMode: settings.accentMode);

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Row: App Logo + "NotchNook settings" on left, 'X' on right
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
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
                  const Text(
                    'NotchNook settings',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                color: const Color(0x99FFFFFF),
                splashRadius: 14,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                onPressed: widget.onClose,
              ),
            ],
          ),
          const SizedBox(height: 6),
          // Tab bar with pink underline indicator matching Image 5
          _buildTabBar(accent),
          const SizedBox(height: 6),
          // Content Area
          Expanded(
            child: IndexedStack(
              index: _selectedTab,
              children: [
                _buildGeneralTab(settings, notifier, accent),
                _buildLyricsTab(settings, notifier, accent),
                _buildFloatingTab(settings, notifier, accent),
                _buildAppearanceTab(settings, notifier, accent),
                _buildAboutTab(settings, notifier, accent),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar(Color accent) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Color(0x18FFFFFF), width: 1.0),
        ),
      ),
      child: Row(
        children: List.generate(_tabs.length, (index) {
          final isSelected = _selectedTab == index;
          return GestureDetector(
            onTap: () => setState(() => _selectedTab = index),
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: isSelected ? accent : Colors.transparent,
                    width: 2.2,
                  ),
                ),
              ),
              child: Text(
                _tabs[index],
                style: TextStyle(
                  color: isSelected ? Colors.white : const Color(0x99FFFFFF),
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 1: General (Matching Image 5)
  // ---------------------------------------------------------------------------

  Widget _buildGeneralTab(
    AppSettings settings,
    SettingsNotifier notifier,
    Color accent,
  ) {
    return ListView(
      padding: const EdgeInsets.only(top: 4),
      children: [
        _buildSwitchRow(
          'Launch at login',
          'Start NotchNook when you sign in',
          settings.launchAtStartup,
          (val) => notifier.setLaunchAtStartup(val),
          accent: accent,
        ),
        _buildSwitchRow(
          'Expand on hover',
          'Open the notch when the cursor reaches it',
          settings.triggerOnHover,
          (val) => notifier.setTriggerOnHover(val),
          accent: accent,
        ),
        _buildSwitchRow(
          'Double-tap to hide or show',
          'Double-tap the notch or the sliver',
          settings.doubleTapToHide,
          (val) => notifier.updateSettings(
            settings.copyWith(doubleTapToHide: val),
          ),
          accent: accent,
        ),
        _buildSwitchRow(
          'Hide in fullscreen apps',
          'Temporarily hide when an app is fullscreen',
          settings.hideInFullscreen,
          (val) => notifier.updateSettings(
            settings.copyWith(hideInFullscreen: val),
          ),
          accent: accent,
        ),
        const SizedBox(height: 6),
        // Show on display dropdown (matching Image 5)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Show on display',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF1C1C22),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0x22FFFFFF), width: 0.8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Text(
                      'Main display',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    SizedBox(width: 6),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: Color(0x99FFFFFF),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 2: Lyrics
  // ---------------------------------------------------------------------------

  Widget _buildLyricsTab(
    AppSettings settings,
    SettingsNotifier notifier,
    Color accent,
  ) {
    return ListView(
      padding: const EdgeInsets.only(top: 8),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Lyrics Sync Offset',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              '${settings.lyricsOffsetMs > 0 ? '+' : ''}${settings.lyricsOffsetMs} ms',
              style: TextStyle(
                color: accent,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        Slider(
          value: settings.lyricsOffsetMs
              .clamp(
                -AppSettings.maxLyricsOffsetMs,
                AppSettings.maxLyricsOffsetMs,
              )
              .toDouble(),
          min: -AppSettings.maxLyricsOffsetMs.toDouble(),
          max: AppSettings.maxLyricsOffsetMs.toDouble(),
          divisions: 30,
          activeColor: accent,
          onChanged: (val) {
            notifier.setLyricsOffset(val.round());
          },
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0x11FFFFFF),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Text(
            'Synchronized lyrics are automatically retrieved from LRCLIB and cached locally for offline playback.',
            style: TextStyle(color: Color(0xAAFFFFFF), fontSize: 11.5, height: 1.4),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 3: Floating
  // ---------------------------------------------------------------------------

  Widget _buildFloatingTab(
    AppSettings settings,
    SettingsNotifier notifier,
    Color accent,
  ) {
    return ListView(
      padding: const EdgeInsets.only(top: 8),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0x11FFFFFF),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0x18FFFFFF)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text(
                'Floating Lyrics Desktop Mode',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 6),
              Text(
                '• Transparent overlay displays synchronized music lyrics anywhere on your screen.\n'
                '• Click-through by default so all underlying applications remain interactable.\n'
                '• Click and hold directly on the lyrics to reposition across the monitor.\n'
                '• Double-tap the Minimal Bezel Notch at the top edge anytime to exit.',
                style: TextStyle(
                  color: Color(0xAAFFFFFF),
                  fontSize: 11.5,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 4: Appearance
  // ---------------------------------------------------------------------------

  Widget _buildAppearanceTab(
    AppSettings settings,
    SettingsNotifier notifier,
    Color accent,
  ) {
    return ListView(
      padding: const EdgeInsets.only(top: 4),
      children: [
        // Scale slider
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Notch Scale: ${settings.notchScale}%',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Expanded(
                child: Slider(
                  value: settings.notchScale.toDouble(),
                  min: AppSettings.minNotchScale.toDouble(),
                  max: AppSettings.maxNotchScale.toDouble(),
                  divisions: 12,
                  activeColor: accent,
                  onChanged: (val) {
                    notifier.setNotchScale(val.round());
                  },
                ),
              ),
            ],
          ),
        ),
        // Slots configuration
        _buildSlotSelector(
          title: 'Left Slot',
          current: settings.closedLeft,
          onChanged: (slot) =>
              notifier.updateSettings(settings.copyWith(closedLeft: slot)),
        ),
        _buildSlotSelector(
          title: 'Right Slot',
          current: settings.closedRight,
          onChanged: (slot) =>
              notifier.updateSettings(settings.copyWith(closedRight: slot)),
        ),
        _buildSwitchRow(
          'Show Battery Percentage',
          'Display percent number next to battery icon',
          settings.batteryShowPercentage,
          (val) => notifier.updateSettings(
            settings.copyWith(batteryShowPercentage: val),
          ),
          accent: accent,
        ),
        // Clock settings
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Clock Format',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Row(
                children: [
                  _buildSegmentButton(
                    label: '12h',
                    isSelected: settings.clockFormat == ClockFormat.h12,
                    accent: accent,
                    onTap: () => notifier.updateSettings(
                      settings.copyWith(clockFormat: ClockFormat.h12),
                    ),
                  ),
                  const SizedBox(width: 4),
                  _buildSegmentButton(
                    label: '24h',
                    isSelected: settings.clockFormat == ClockFormat.h24,
                    accent: accent,
                    onTap: () => notifier.updateSettings(
                      settings.copyWith(clockFormat: ClockFormat.h24),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 5: About
  // ---------------------------------------------------------------------------

  Widget _buildAboutTab(
    AppSettings settings,
    SettingsNotifier notifier,
    Color accent,
  ) {
    return ListView(
      padding: const EdgeInsets.only(top: 8),
      children: [
        Center(
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset(
                  'assets/branding/png/notchnook_icon_256.png',
                  width: 48,
                  height: 48,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                kAppName,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'Version $kAppVersion',
                style: TextStyle(
                  color: Color(0x99FFFFFF),
                  fontSize: 11.5,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0x11FFFFFF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'A modern desktop dynamic notch experience for Windows with synchronized lyrics and media intelligence.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xCCFFFFFF),
                    fontSize: 11.5,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Helper Widgets
  // ---------------------------------------------------------------------------

  Widget _buildSlotSelector({
    required String title,
    required ClosedSlotType current,
    required ValueChanged<ClosedSlotType> onChanged,
  }) {
    const slotNames = <ClosedSlotType, String>{
      ClosedSlotType.battery: 'Battery',
      ClosedSlotType.clockDate: 'Clock/Date',
      ClosedSlotType.visualizer: 'Visualizer',
      ClosedSlotType.weather: 'Weather',
      ClosedSlotType.nothing: 'Nothing',
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          DropdownButton<ClosedSlotType>(
            value: current,
            dropdownColor: AppColors.notchBlack,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
            ),
            isDense: true,
            underline: const SizedBox.shrink(),
            items: ClosedSlotType.values.map((slot) {
              return DropdownMenuItem<ClosedSlotType>(
                value: slot,
                child: Text(slotNames[slot] ?? slot.name),
              );
            }).toList(),
            onChanged: (val) {
              if (val != null) onChanged(val);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentButton({
    required String label,
    required bool isSelected,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0x33FFFFFF) : const Color(0x11FFFFFF),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected ? accent : Colors.transparent,
            width: 0.8,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : AppColors.textSecondary,
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }

  Widget _buildSwitchRow(
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged, {
    required Color accent,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Color(0x88FFFFFF),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: Colors.white,
            activeTrackColor: accent,
            inactiveThumbColor: const Color(0xFFDDDDDD),
            inactiveTrackColor: const Color(0xFF33333A),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
