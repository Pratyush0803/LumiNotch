import 'dart:async';
import '../../companion/presentation/focus_panel.dart';
import '../../companion/state/session.dart';
import '../../companion/state/agenda.dart';
import '../../companion/state/stash.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/window/tray_service.dart';
import '../../../core/window/window_service.dart';
import '../../floating_lyrics/presentation/floating_lyrics_overlay.dart';
import '../../floating_lyrics/state/floating_lyrics_notifier.dart';
import '../../lyrics/state/lyrics_notifier.dart';
import '../../media/domain/media_state.dart';
import '../../media/presentation/media_compact_view.dart';
import '../../media/presentation/media_expanded_view.dart';
import '../../media/state/media_notifier.dart';
import '../../media/presentation/music_banner.dart';
import '../../modules/impl/battery_module.dart';
import '../../settings/domain/app_settings.dart';
import '../../settings/presentation/settings_panel.dart';
import '../../settings/state/settings_notifier.dart';
import '../../widgets/clock/clock_notifier.dart';
import '../state/notch_state.dart';
import 'closed_notch_view.dart';
import 'notch_style.dart';
import 'faded_marquee_text.dart';
import 'notch_center_banner.dart';
import 'smooth_notch_painter.dart';
import 'spring_curve.dart';

class NotchShell extends ConsumerStatefulWidget {
  const NotchShell({super.key});

  @override
  ConsumerState<NotchShell> createState() => _NotchShellState();
}

class _NotchShellState extends ConsumerState<NotchShell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animationController;
  late final Animation<double> _animation;

  Size _startSize = NotchDimensions.idleSize;
  Size _targetSize = NotchDimensions.idleSize;

  Radius _startRadius = NotchDimensions.idleBottomRadius;
  Radius _targetRadius = NotchDimensions.idleBottomRadius;

  Timer? _collapseTimer;
  Timer? _trackChangeTakeoverTimer;
  Timer? _batteryHudTimer;
  String _lastTrackKey = '';

  bool _isHovered = false;
  bool _paused = false;
  bool _showBatteryHud = false;
  bool _isExitingFloatingLyrics = false;
  bool _isMinimalNotchHovered = false;
  bool _showSettingsDialog = false;
  Offset _settingsPosition = const Offset(200, 150);
  static const Size _settingsCardSize = Size(540.0, 440.0);

  /// Remembers the previous mode so double-clicking restores the exact expanded state.
  NotchMode? _lastExpandedMode;

  /// Incremented for every transition; lets an in-flight transition notice
  /// that a newer one superseded it.
  int _transitionSeq = 0;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );

    _animation = CurvedAnimation(
      parent: _animationController,
      curve: const NotchSpringCurve(),
    );

    TrayService.instance.beforeQuit =
        () => ref.read(settingsProvider.notifier).flush();
    TrayService.instance.onOpenSettings = _openSettings;
    WindowService.instance.onDrop = (paths) {
      if (!mounted ||
          _paused ||
          _showSettingsDialog ||
          ref.read(floatingLyricsProvider).isVisible) {
        return;
      }
      final shelf = ref.read(shelfProvider.notifier);
      for (final path in paths.reversed) {
        shelf.add(path);
      }
      ref.read(workspaceProvider.notifier).state = Workspace.shelf;
      _collapseTimer?.cancel();
      _batteryHudTimer?.cancel();
      _showBatteryHud = false;
      _transitionTo(NotchMode.expandedMedia);
    };
    ref.listenManual(settingsProvider.select((s) => s.clipLimit), (_, limit) {
      ref.read(clipsProvider.notifier).resize(limit);
    }, fireImmediately: true);
    ref.listenManual(settingsProvider.select((s) => s.expireShelf),
        (_, expire) {
      ref
          .read(shelfProvider.notifier)
          .expireAfter(expire ? const Duration(hours: 1) : null);
    }, fireImmediately: true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _transitionTo(ref.read(notchProvider).mode, force: true);
    });
    TrayService.instance.onTogglePause = _togglePause;
    TrayService.instance.onToggleFloatingLyrics = _toggleFloatingLyrics;

    ref.listenManual(settingsProvider.select((s) => s.targetDisplay), (_, id) {
      WindowService.instance.targetDisplay = id;
      if (mounted &&
          !_showSettingsDialog &&
          !ref.read(floatingLyricsProvider).isVisible) {
        WindowService.instance.updateSize(_windowSizeForMode(
            ref.read(notchProvider).mode, ref.read(settingsProvider)));
      }
    });
    WindowService.instance.onOverlayDisplayChange = () async {
      if (_showSettingsDialog) await _closeSettings();
      if (mounted && ref.read(floatingLyricsProvider).isVisible) {
        await _exitFloatingLyrics();
      }
    };

    // Create the lyrics provider up front so lyrics are fetched as soon as a
    // track starts, not only when the Lyrics tab is first opened.
    ref.read(lyricsProvider);
  }

  @override
  void dispose() {
    TrayService.instance.beforeQuit = null;
    WindowService.instance.onDrop = null;
    TrayService.instance.onOpenSettings = null;
    TrayService.instance.onTogglePause = null;
    TrayService.instance.onToggleFloatingLyrics = null;
    WindowService.instance.onOverlayDisplayChange = null;
    _collapseTimer?.cancel();
    _trackChangeTakeoverTimer?.cancel();
    _batteryHudTimer?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Sizing & Mode helpers
  // ---------------------------------------------------------------------------

  int _activeClosedSlotCount(AppSettings settings) {
    if (ref.read(dueProvider) != null ||
        settings.showTimer && ref.read(sessionProvider).active) {
      return 1;
    }
    int count = 0;
    if (settings.closedLeft != ClosedSlotType.nothing) {
      if (settings.closedLeft != ClosedSlotType.battery ||
          ref.read(batteryProvider).hasBattery) {
        count++;
      }
    }
    if (settings.closedRight != ClosedSlotType.nothing) {
      if (settings.closedRight != ClosedSlotType.battery ||
          ref.read(batteryProvider).hasBattery) {
        count++;
      }
    }
    final media = ref.read(mediaProvider);
    final isMediaActive =
        media.hasMedia && (media.isPlaying || media.title.isNotEmpty);
    // If media is playing, the notch always shows at least the compact music pill (1 slot = 120px)
    if (isMediaActive && count < 1) {
      return 1;
    }
    return count;
  }

  bool _hasClosedContent(AppSettings settings) {
    return _activeClosedSlotCount(settings) > 0;
  }

  Size _sizeForMode(NotchMode mode, AppSettings settings) {
    final slots = _activeClosedSlotCount(settings);
    return NotchDimensions.sizeFor(
      mode,
      scale: settings.scaleFactor,
      activeSlots: slots,
      hasClosedContent: slots > 0,
    );
  }

  Radius _radiusForMode(NotchMode mode, AppSettings settings) {
    final slots = _activeClosedSlotCount(settings);
    return NotchDimensions.radiusFor(
      mode,
      scale: settings.scaleFactor,
      activeSlots: slots,
      hasClosedContent: slots > 0,
    );
  }

  Size _windowSizeForMode(NotchMode mode, AppSettings settings) {
    final body = _sizeForMode(mode, settings);
    final wing = (mode == NotchMode.hidden
            ? NotchDimensions.sliverTopWingRadius
            : NotchDimensions.topWingRadiusValue) *
        settings.scaleFactor;
    return Size(body.width + wing * 2, body.height);
  }

  /// Where the notch rests when nothing is hovered: closed notch.
  NotchMode _restingMode() => NotchMode.idle;

  /// Where the notch goes after closing Settings.
  NotchMode _afterPanelMode() => NotchMode.idle;

  Size _currentAnimatedSize() {
    final t = _animation.value;
    return Size(
      _startSize.width + (_targetSize.width - _startSize.width) * t,
      _startSize.height + (_targetSize.height - _startSize.height) * t,
    );
  }

  Radius _currentAnimatedRadius() {
    final t = _animation.value;
    return Radius.circular(
      _startRadius.x + (_targetRadius.x - _startRadius.x) * t,
    );
  }

  // ---------------------------------------------------------------------------
  // Transitions
  // ---------------------------------------------------------------------------

  Future<void> _transitionTo(NotchMode newMode, {bool force = false}) async {
    if (_paused || !mounted) return;

    final settings = ref.read(settingsProvider);
    final currentMode = ref.read(notchProvider).mode;
    final targetSize = _sizeForMode(newMode, settings);
    if (!force &&
        currentMode == newMode &&
        targetSize == _targetSize &&
        !_animationController.isAnimating) {
      return;
    }

    if (newMode == NotchMode.expandedMedia &&
        ref.read(workspaceProvider) == null) {
      ref.read(workspaceProvider.notifier).state =
          ref.read(mediaProvider).hasMedia ? Workspace.player : Workspace.focus;
    }
    final seq = ++_transitionSeq;
    _animationController.duration =
        settings.reduceMotion || MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 380);

    // Start from wherever the previous animation currently is.
    final startSize = _currentAnimatedSize();
    final startRadius = _currentAnimatedRadius();

    final slots = _activeClosedSlotCount(settings);
    final hasContent = _hasClosedContent(settings);
    ref.read(notchProvider.notifier).setMode(
          newMode,
          scale: settings.scaleFactor,
          activeSlots: slots,
          hasClosedContent: hasContent,
          customSize: targetSize,
          customRadius: _radiusForMode(newMode, settings),
        );

    final targetWindowSize = _windowSizeForMode(newMode, settings);
    final targetRadius = _radiusForMode(newMode, settings);

    _startSize = startSize;
    _startRadius = startRadius;
    _targetSize = targetSize;
    _targetRadius = targetRadius;

    // Setting the value stops any running animation and rewinds to the start
    // pose, so the container doesn't jump while the window is being resized.
    _animationController.value = 0.0;

    final grows = targetSize.width >= startSize.width &&
        targetSize.height >= startSize.height;

    // Growing: enlarge the native window first, so the animation is never
    // clipped by a window that is still too small.
    if (grows) {
      await WindowService.instance.updateSize(targetWindowSize);
      if (!mounted || seq != _transitionSeq) return;
    }

    try {
      await _animationController.forward(from: 0.0).orCancel;
    } on TickerCanceled {
      return; // A newer transition took over.
    }
    if (!mounted || seq != _transitionSeq) return;

    // Shrinking: only now is it safe to make the native window smaller.
    if (!grows) {
      await WindowService.instance.updateSize(targetWindowSize);
    }
  }

  void _onScaleChanged() {
    if (!mounted) return;
    final mode = ref.read(notchProvider).mode;
    final settings = ref.read(settingsProvider);
    final targetSize = _sizeForMode(mode, settings);
    final targetRadius = _radiusForMode(mode, settings);

    final slots = _activeClosedSlotCount(settings);
    final hasContent = _hasClosedContent(settings);

    ref.read(notchProvider.notifier).setMode(
          mode,
          scale: settings.scaleFactor,
          activeSlots: slots,
          hasClosedContent: hasContent,
          customSize: targetSize,
          customRadius: targetRadius,
        );

    // Smoothly spring animate into the new scale or slot dimensions
    _transitionTo(mode, force: true);

    if (_showSettingsDialog) {
      _syncSettingsHitTest();
    }
  }

  // ---------------------------------------------------------------------------
  // Settings overlay hit-test sync & modal lifecycle
  // ---------------------------------------------------------------------------

  void _syncSettingsHitTest() {
    double displayWidth = 1920.0;
    try {
      displayWidth = MediaQuery.of(context).size.width;
    } catch (_) {}

    final settings = ref.read(settingsProvider);
    final scale = settings.scaleFactor;
    final topWing = NotchDimensions.topWingRadius(scale: scale);
    final hoverWidth = NotchDimensions.hoverPeekWidth * scale + topWing * 2;
    final notchSize = _sizeForMode(_restingMode(), settings);
    final notchTotalWidth = math.max(notchSize.width + topWing * 2, hoverWidth);
    final notchX = (displayWidth - notchTotalWidth) / 2.0;
    final notchBounds = Rect.fromLTWH(
      notchX,
      0,
      notchTotalWidth,
      math.max(notchSize.height, NotchDimensions.hoverPeekHeight * scale) + 8.0,
    );

    final settingsBounds = Rect.fromLTWH(
      _settingsPosition.dx,
      _settingsPosition.dy,
      _settingsCardSize.width,
      _settingsCardSize.height,
    );

    final floatingLyrics = ref.read(floatingLyricsProvider);
    Rect? lyricsBounds;
    if (floatingLyrics.isVisible) {
      const floatingSize = Size(740.0, 115.0);
      lyricsBounds = Rect.fromLTWH(
        floatingLyrics.position.dx,
        floatingLyrics.position.dy,
        floatingSize.width,
        floatingSize.height,
      );
    }

    WindowService.instance.updateOverlayHitTest(
      enabled: true,
      isLocked: floatingLyrics.isLocked,
      notchBounds: notchBounds,
      lyricsBounds: lyricsBounds,
      settingsVisible: true,
      settingsBounds: settingsBounds,
    );
  }

  Future<void> _openSettings() async {
    if (!mounted) return;
    if (_paused) {
      await _togglePause();
    }
    _collapseTimer?.cancel();
    _trackChangeTakeoverTimer?.cancel();
    _batteryHudTimer?.cancel();

    // If currently in expanded media or panel, remember it and collapse to normal resting mode
    // so the notch plays normally and is not in expanded view!
    final currentMode = ref.read(notchProvider).mode;
    if (currentMode == NotchMode.expandedMedia ||
        currentMode == NotchMode.largePanel) {
      _lastExpandedMode = currentMode;
      _transitionTo(_restingMode());
    }

    double displayWidth = 1920.0;
    double displayHeight = 1080.0;
    try {
      final display = await WindowService.instance.currentDisplay();
      displayWidth = display.size.width;
      displayHeight = display.size.height;
    } catch (_) {}

    _settingsPosition = Offset(
      (displayWidth - _settingsCardSize.width) / 2.0,
      (displayHeight - _settingsCardSize.height) / 2.0,
    );

    final settings = ref.read(settingsProvider);
    final scale = settings.scaleFactor;
    final topWing = NotchDimensions.topWingRadius(scale: scale);
    final hoverWidth = NotchDimensions.hoverPeekWidth * scale + topWing * 2;
    final notchSize = _sizeForMode(_restingMode(), settings);
    final notchTotalWidth = math.max(notchSize.width + topWing * 2, hoverWidth);
    final notchX = (displayWidth - notchTotalWidth) / 2.0;
    final notchBounds = Rect.fromLTWH(
      notchX,
      0,
      notchTotalWidth,
      math.max(notchSize.height, NotchDimensions.hoverPeekHeight * scale) + 8.0,
    );

    final settingsBounds = Rect.fromLTWH(
      _settingsPosition.dx,
      _settingsPosition.dy,
      _settingsCardSize.width,
      _settingsCardSize.height,
    );

    final floatingLyrics = ref.read(floatingLyricsProvider);
    Rect? lyricsBounds;
    if (floatingLyrics.isVisible) {
      const floatingSize = Size(740.0, 115.0);
      lyricsBounds = Rect.fromLTWH(
        floatingLyrics.position.dx,
        floatingLyrics.position.dy,
        floatingSize.width,
        floatingSize.height,
      );
    }

    await WindowService.instance.enterSettingsMode(
      notchBounds: notchBounds,
      settingsBounds: settingsBounds,
      lyricsBounds: lyricsBounds,
      isLyricsLocked: floatingLyrics.isLocked,
    );

    if (mounted) {
      setState(() => _showSettingsDialog = true);
    }
  }

  Future<void> _closeSettings() async {
    if (!mounted) return;
    setState(() => _showSettingsDialog = false);

    final settings = ref.read(settingsProvider);
    final floatingLyrics = ref.read(floatingLyricsProvider);

    if (floatingLyrics.isVisible) {
      await WindowService.instance.exitSettingsMode(
          _windowSizeForMode(_restingMode(), settings),
          keepFloatingLyrics: true);
      if (!mounted) return;
      _syncFloatingLyricsHitTest(isLocked: floatingLyrics.isLocked);
    } else {
      final targetMode = _restingMode();
      final windowSize = _windowSizeForMode(targetMode, settings);
      await WindowService.instance.exitSettingsMode(windowSize);
      if (mounted) {
        _transitionTo(targetMode, force: true);
      }
    }
  }

  Future<void> _enterFloatingLyrics() async {
    if (!mounted) return;
    _collapseTimer?.cancel();
    _trackChangeTakeoverTimer?.cancel();
    _batteryHudTimer?.cancel();

    final currentMode = ref.read(notchProvider).mode;
    if (currentMode == NotchMode.expandedMedia ||
        currentMode == NotchMode.largePanel) {
      _lastExpandedMode = currentMode;
    }

    final floatingNotifier = ref.read(floatingLyricsProvider.notifier);
    final floatingState = ref.read(floatingLyricsProvider);

    const floatingSize = Size(740.0, 115.0);
    var pos = floatingState.position;
    double displayWidth = 1920.0;

    try {
      final display = await WindowService.instance.currentDisplay();
      displayWidth = display.size.width;
      if (pos == const Offset(100, 100)) {
        final defaultX = (display.size.width - floatingSize.width) / 2.0;
        final defaultY = display.size.height * 0.72;
        pos = Offset(defaultX, defaultY);
      }
      pos = Offset(
          pos.dx.clamp(
              0.0, math.max(0.0, display.size.width - floatingSize.width)),
          pos.dy.clamp(
              0.0, math.max(0.0, display.size.height - floatingSize.height)));
      if (pos != floatingState.position) floatingNotifier.updatePosition(pos);
    } catch (_) {}

    final settings = ref.read(settingsProvider);
    final scale = settings.scaleFactor;
    final sliverBody = NotchDimensions.sliverWidth * scale;
    final sliverWing = NotchDimensions.sliverTopWingRadius * scale;
    final sliverTotalWidth = sliverBody + sliverWing * 2;
    final notchX = (displayWidth - sliverTotalWidth) / 2.0;

    final notchBounds = Rect.fromLTWH(
      notchX - 16.0,
      0,
      sliverTotalWidth + 32.0,
      36.0 * scale,
    );
    final lyricsBounds =
        Rect.fromLTWH(pos.dx, pos.dy, floatingSize.width, floatingSize.height);

    _transitionSeq++;
    _animationController.stop();

    await WindowService.instance.enterFloatingLyrics(
      notchBounds: notchBounds,
      lyricsBounds: lyricsBounds,
      isLocked: floatingState.isLocked,
    );
    floatingNotifier.show(initialPosition: pos);
  }

  /// Exits Floating Lyrics Mode:
  /// - Removes Floating Lyrics overlay.
  /// - Transitions directly to Standard Closed Notch (220 × 36 px resting idle).
  /// - Does not transition to Expanded Media Nook or Compact Activity HUD.
  Future<void> _exitFloatingLyrics() async {
    if (!mounted || _isExitingFloatingLyrics) return;
    _isExitingFloatingLyrics = true;
    _isMinimalNotchHovered = false;
    try {
      _transitionSeq++;
      _collapseTimer?.cancel();
      _trackChangeTakeoverTimer?.cancel();
      _batteryHudTimer?.cancel();

      ref.read(floatingLyricsProvider.notifier).hide();

      final settings = ref.read(settingsProvider);
      final targetMode = _restingMode(); // Standard Closed Notch
      final targetSize = _sizeForMode(targetMode, settings);
      final targetRadius = _radiusForMode(targetMode, settings);
      final targetWindowSize = _windowSizeForMode(targetMode, settings);

      _startSize = targetSize;
      _targetSize = targetSize;
      _startRadius = targetRadius;
      _targetRadius = targetRadius;
      _animationController.value = 1.0;

      ref.read(notchProvider.notifier).setMode(
            targetMode,
            scale: settings.scaleFactor,
            hasClosedContent: _hasClosedContent(settings),
          );

      await WindowService.instance.exitFloatingLyrics(targetWindowSize);
      if (mounted) setState(() {});
    } finally {
      _isExitingFloatingLyrics = false;
    }
  }

  void _toggleFloatingLyrics() {
    if (ref.read(floatingLyricsProvider).isVisible) {
      _exitFloatingLyrics();
    } else {
      _enterFloatingLyrics();
    }
  }

  Future<void> _togglePause() async {
    if (!mounted) return;

    _collapseTimer?.cancel();
    _trackChangeTakeoverTimer?.cancel();
    _batteryHudTimer?.cancel();

    final settings = ref.read(settingsProvider);

    if (!_paused) {
      await ref.read(monitorProvider.notifier).setEnabled(false);
      if (!mounted) return;
      // Snap back to the idle pose, then hide the window.
      _transitionSeq++;
      _animationController.value = 0.0;
      final idleSize = _sizeForMode(NotchMode.idle, settings);
      final idleWindowSize = _windowSizeForMode(NotchMode.idle, settings);
      final idleRadius = _radiusForMode(NotchMode.idle, settings);
      _startSize = idleSize;
      _targetSize = idleSize;
      _startRadius = idleRadius;
      _targetRadius = idleRadius;
      ref.read(notchProvider.notifier).setMode(
            NotchMode.idle,
            scale: settings.scaleFactor,
            hasClosedContent: _hasClosedContent(settings),
          );
      setState(() {
        _paused = true;
        _showBatteryHud = false;
      });
      ref.read(clockProvider.notifier).pause();
      TrayService.instance.setPaused(true);
      await WindowService.instance.updateSize(idleWindowSize);
      await WindowService.instance.setVisible(false);
    } else {
      setState(() => _paused = false);
      ref.read(clockProvider.notifier).resume();
      TrayService.instance.setPaused(false);
      await WindowService.instance.setVisible(true);
    }
  }

  // ---------------------------------------------------------------------------
  // Pointer handling
  // ---------------------------------------------------------------------------

  void _onMouseEnter() {
    _isHovered = true;
    _collapseTimer?.cancel();
    _trackChangeTakeoverTimer?.cancel();
    if (_paused) return;

    if (_showSettingsDialog) return;
    if (_showBatteryHud) {
      _batteryHudTimer?.cancel();
      setState(() => _showBatteryHud = false);
    }

    final currentMode = ref.read(notchProvider).mode;
    if (currentMode == NotchMode.hidden) {
      return; // Do not expand thin sliver on hover (double-tap restores)
    }
    if (currentMode == NotchMode.largePanel) return; // In settings
    if (currentMode == NotchMode.expandedMedia) return; // Already expanded
    if (currentMode == NotchMode.hoverPeek) {
      return; // Already in hover peek; avoid restart jitter
    }

    final settings = ref.read(settingsProvider);
    if (ref.read(dueProvider) != null ||
        settings.showTimer && ref.read(sessionProvider).active) {
      return;
    }
    if (!settings.triggerOnHover) return; // Click-only mode

    final media = ref.read(mediaProvider);
    if (media.hasMedia && media.isPlaying) {
      // Hover peek: widens and shows current lyric (Image 1 #2)
      _transitionTo(NotchMode.hoverPeek);
    } else {
      _transitionTo(
          media.hasMedia ? NotchMode.expandedMedia : NotchMode.compact);
    }
  }

  void _onMouseExit() {
    _isHovered = false;
    _collapseTimer?.cancel();
    _trackChangeTakeoverTimer?.cancel();

    final currentMode = ref.read(notchProvider).mode;
    if (currentMode == NotchMode.hidden) return;
    if (currentMode == NotchMode.largePanel) return; // Keep settings open

    if (currentMode == NotchMode.hoverPeek) {
      // Debounce exit from hoverPeek so resting at the boundary does not oscillate
      _collapseTimer = Timer(const Duration(milliseconds: 320), () {
        if (!_isHovered && mounted) {
          _transitionTo(_restingMode());
        }
      });
      return;
    }

    if (currentMode == NotchMode.expandedMedia &&
        FocusManager.instance.primaryFocus?.context
                ?.findAncestorStateOfType<EditableTextState>() !=
            null) {
      return;
    }
    final delay = Duration(
      milliseconds: ref.read(settingsProvider).autoCollapseDelayMs,
    );

    _collapseTimer = Timer(delay, () {
      if (!_isHovered && mounted) {
        _transitionTo(_restingMode());
      }
    });
  }

  /// Single-tap expands to full expanded nook.
  void _onNotchTap() {
    if (_paused) return;
    if (_showSettingsDialog) {
      // Keep notch in normal view while settings is open; tap toggles playback
      ref.read(mediaProvider.notifier).togglePlayPause();
      return;
    }
    final currentMode = ref.read(notchProvider).mode;
    if (currentMode == NotchMode.hidden) {
      return; // Double-tap brings back the sliver
    }

    if (currentMode == NotchMode.idle ||
        currentMode == NotchMode.compact ||
        currentMode == NotchMode.hoverPeek) {
      if (ref.read(dueProvider) != null) {
        ref.read(workspaceProvider.notifier).state = Workspace.agenda;
      } else if (ref.read(settingsProvider).showTimer &&
          ref.read(sessionProvider).active) {
        ref.read(workspaceProvider.notifier).state = Workspace.focus;
      }
      final target = _lastExpandedMode ?? NotchMode.expandedMedia;
      _transitionTo(target);
    }
  }

  /// Double-click behaviour:
  /// - When Settings is open: closes Settings.
  /// - When Floating Lyrics are active: closes Floating Lyrics and restores closed notch.
  /// - When Hidden (thin sliver): restores back to resting closed notch (Image 2 #3).
  /// - When Notch is displayed (idle, hoverPeek, or expanded): hides it into the thin sliver (Image 1 #1, Image 2 #3, Image 3 #4).
  void _onNotchDoubleTap() {
    if (_paused) return;

    if (_showSettingsDialog) {
      _closeSettings();
      return;
    }

    if (ref.read(floatingLyricsProvider).isVisible) {
      _exitFloatingLyrics();
      return;
    }

    final currentMode = ref.read(notchProvider).mode;
    if (currentMode == NotchMode.hidden) {
      // Restore from thin sliver to resting closed notch (Image 2 #3)
      _transitionTo(_restingMode());
      return;
    }

    final settings = ref.read(settingsProvider);
    if (settings.doubleTapToHide) {
      // Double tap hides notch into thin sliver at top edge (Image 1 #1, Image 2 #3, Image 3 #4)
      _lastExpandedMode = (currentMode == NotchMode.expandedMedia ||
              currentMode == NotchMode.largePanel)
          ? currentMode
          : null;
      _collapseTimer?.cancel();
      _transitionTo(NotchMode.hidden);
    } else {
      final isExpanded = currentMode == NotchMode.expandedMedia ||
          currentMode == NotchMode.largePanel;
      if (isExpanded) {
        _lastExpandedMode = currentMode;
        _collapseTimer?.cancel();
        _transitionTo(_restingMode());
      } else {
        final target = _lastExpandedMode ?? NotchMode.expandedMedia;
        _transitionTo(target);
      }
    }
  }

  void _onNotchSecondaryTap() {
    if (_paused) return;
    if (_showSettingsDialog) {
      _closeSettings();
    } else {
      _openSettings();
    }
  }

  // ---------------------------------------------------------------------------
  // Reactions to state changes
  // ---------------------------------------------------------------------------

  void _onMediaChanged(MediaState? previous, MediaState next) {
    if (!next.hasMedia || next.title.isEmpty) {
      _lastTrackKey = '';
      if (previous != null && (previous.isPlaying || previous.hasMedia)) {
        if (mounted && ref.read(notchProvider).mode == NotchMode.idle) {
          _onScaleChanged();
        }
      }
      return;
    }

    final key = '${next.artist}\u001f${next.title}';
    final isNewTrack = key != _lastTrackKey;
    _lastTrackKey = key;

    final playChanged =
        previous == null || previous.isPlaying != next.isPlaying;
    if (mounted &&
        (isNewTrack || playChanged) &&
        ref.read(notchProvider).mode == NotchMode.idle) {
      _onScaleChanged();
    }
  }

  void _onBatteryChanged(BatteryState? previous, BatteryState next) {
    if (previous == null) return;
    if (previous.hasBattery != next.hasBattery) {
      _onScaleChanged();
    }
    if (!previous.initialized || !next.initialized || !next.hasBattery) return;
    if (next.alert != BatteryAlert.none ||
        previous.isCharging != next.isCharging) {
      _showBatteryHudBriefly();
    }
  }

  void _showBatteryHudBriefly() {
    if (_paused ||
        _isHovered ||
        _showSettingsDialog ||
        ref.read(notchProvider).mode != NotchMode.idle) {
      return;
    }
    if (!ref.read(settingsProvider).batteryEnabled) return;
    if (ref.read(notchProvider).mode == NotchMode.largePanel) return;

    _trackChangeTakeoverTimer?.cancel();
    setState(() => _showBatteryHud = true);
    _transitionTo(NotchMode.compact);

    _batteryHudTimer?.cancel();
    _batteryHudTimer = Timer(const Duration(milliseconds: 2500), () {
      if (!mounted) return;
      setState(() => _showBatteryHud = false);
      if (!_isHovered && ref.read(notchProvider).mode != NotchMode.largePanel) {
        _transitionTo(_restingMode());
      }
    });
  }

  Color _resolveAccent(MediaState media, String mode) {
    return AppColors.resolveAccent(
      dominantColor: media.dominantColor,
      accentMode: mode,
    );
  }

  void _syncFloatingLyricsHitTest({required bool isLocked}) {
    final settings = ref.read(settingsProvider);
    final scale = settings.scaleFactor;
    final sliverBody = NotchDimensions.sliverWidth * scale;
    final sliverWing = NotchDimensions.sliverTopWingRadius * scale;
    final sliverTotalWidth = sliverBody + sliverWing * 2;
    const sliverHeight = 36.0;

    double displayWidth = 1920.0;
    try {
      displayWidth = MediaQuery.of(context).size.width;
    } catch (_) {}

    final notchX = (displayWidth - sliverTotalWidth) / 2.0;
    final notchBounds = Rect.fromLTWH(
      notchX - 16.0,
      0,
      sliverTotalWidth + 32.0,
      sliverHeight * scale + 8.0,
    );

    final floatingState = ref.read(floatingLyricsProvider);
    const floatingSize = Size(740.0, 115.0);
    final lyricsBounds = Rect.fromLTWH(
      floatingState.position.dx,
      floatingState.position.dy,
      floatingSize.width,
      floatingSize.height,
    );

    WindowService.instance.updateOverlayHitTest(
      enabled: true,
      isLocked: isLocked,
      notchBounds: notchBounds,
      lyricsBounds: lyricsBounds,
    );
  }

  Widget _buildMinimalBezelNotch(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final floatingLyrics = ref.watch(floatingLyricsProvider);
    final isLocked = floatingLyrics.isLocked;

    final scale = settings.scaleFactor;
    final topWing = NotchDimensions.sliverTopWingRadius * scale;
    final bottomRadius = _isMinimalNotchHovered
        ? 14.0 * scale
        : NotchDimensions.sliverRadiusValue * scale;
    final bodyWidth = _isMinimalNotchHovered
        ? (NotchDimensions.sliverWidth + 24.0) * scale
        : NotchDimensions.sliverWidth * scale;
    final bodyHeight = _isMinimalNotchHovered
        ? 28.0 * scale
        : NotchDimensions.sliverHeight * scale;
    final totalWidth = bodyWidth + topWing * 2;
    final totalHeight = bodyHeight;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isMinimalNotchHovered = true),
      onExit: (_) => setState(() => _isMinimalNotchHovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onDoubleTap: _exitFloatingLyrics,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          width: totalWidth,
          height: totalHeight,
          child: CustomPaint(
            painter: SmoothNotchBorderPainter(
              topRadius: topWing,
              bottomRadius: bottomRadius,
              borderColor: const Color(0x33FFFFFF),
              strokeWidth: 0.8,
            ),
            child: ClipPath(
              clipper: SmoothNotchClipper(
                topRadius: topWing,
                bottomRadius: bottomRadius,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Positioned.fill(
                    child: ColoredBox(
                      color: AppColors.notchBlack,
                    ),
                  ),
                  AnimatedOpacity(
                    opacity: _isMinimalNotchHovered ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 180),
                    child: _isMinimalNotchHovered
                        ? Center(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                final nextLocked = !isLocked;
                                ref
                                    .read(floatingLyricsProvider.notifier)
                                    .setLocked(nextLocked);
                                _syncFloatingLyricsHitTest(
                                    isLocked: nextLocked);
                              },
                              child: Tooltip(
                                message: isLocked
                                    ? 'Unlock Floating Lyrics (drag to reposition)'
                                    : 'Lock Floating Lyrics (click-through)',
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10.0, vertical: 4.0),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        isLocked
                                            ? Icons.lock_rounded
                                            : Icons.lock_open_rounded,
                                        size: 13.0 * scale,
                                        color: isLocked
                                            ? Colors.white
                                                .withValues(alpha: 0.9)
                                            : const Color(0xFF64B5F6),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        isLocked ? 'LOCKED' : 'UNLOCKED',
                                        style: TextStyle(
                                          fontSize: 9.0 * scale,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.8,
                                          color: isLocked
                                              ? Colors.white
                                                  .withValues(alpha: 0.85)
                                              : const Color(0xFF64B5F6),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final floatingLyrics = ref.watch(floatingLyricsProvider);
    final notchState = ref.watch(notchProvider);
    final media = ref.watch(mediaProvider);
    final settings = ref.watch(settingsProvider);
    final notchStyle = ref.watch(notchStyleProvider);

    ref.listen(dueProvider, (previous, next) {
      if (next != null && !_paused && settings.timerSound) {
        WindowService.timerSound();
      }
      if (ref.read(notchProvider).mode == NotchMode.idle) _onScaleChanged();
    });
    ref.listen(sessionProvider.select((s) => s.done), (_, done) {
      if (done && !_paused && settings.timerSound) WindowService.timerSound();
    });
    ref.listen(sessionProvider.select((s) => s.active), (_, __) {
      if (ref.read(notchProvider).mode == NotchMode.idle) _onScaleChanged();
    });
    ref.listen(settingsProvider.select((s) => s.showTimer),
        (_, __) => _onScaleChanged());
    ref.listen<MediaState>(mediaProvider, _onMediaChanged);
    ref.listen<BatteryState>(batteryProvider, _onBatteryChanged);
    ref.listen<int>(
      settingsProvider.select((s) => s.notchScale),
      (prev, next) {
        if (prev != null && prev != next) {
          _onScaleChanged();
        }
      },
    );
    ref.listen<(ClosedSlotType, ClosedSlotType)>(
      settingsProvider.select((s) => (s.closedLeft, s.closedRight)),
      (prev, next) {
        if (prev != null && prev != next) {
          _onScaleChanged();
        }
      },
    );
    ref.listen<bool>(
      settingsProvider.select((s) => s.batteryShowPercentage),
      (prev, next) {
        if (prev != null && prev != next) {
          _onScaleChanged();
        }
      },
    );

    final accent = _resolveAccent(media, settings.accentMode);
    final isPlaying = media.isPlaying && !_paused && !settings.reduceMotion;
    final contentSize = _sizeForMode(notchState.mode, settings);

    final content = _buildContent(notchState.mode, media, settings);

    final notchWidget = MouseRegion(
      onEnter: (_) => _onMouseEnter(),
      onExit: (_) => _onMouseExit(),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _onNotchTap,
        onDoubleTap: notchState.mode == NotchMode.expandedMedia
            ? null
            : _onNotchDoubleTap,
        onSecondaryTap: _onNotchSecondaryTap,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _animation,
            child: content,
            builder: (context, child) {
              final bodySize = _currentAnimatedSize();
              final radius = _currentAnimatedRadius();
              final topWing =
                  NotchDimensions.topWingRadius(scale: settings.scaleFactor);
              final isHidden = notchState.mode == NotchMode.hidden;
              final effectiveTopWing = isHidden
                  ? (NotchDimensions.sliverTopWingRadius * settings.scaleFactor)
                  : topWing;
              final totalWidth = bodySize.width + effectiveTopWing * 2;
              final totalHeight = bodySize.height;
              final isCollapsed = isHidden ||
                  notchState.mode == NotchMode.idle ||
                  notchState.mode == NotchMode.compact ||
                  notchState.mode == NotchMode.hoverPeek;
              final borderColor = (!isCollapsed && isPlaying)
                  ? accent.withValues(alpha: 0.35)
                  : (isHidden
                      ? const Color(0x33FFFFFF)
                      : const Color(0x18FFFFFF));

              return SizedBox(
                width: totalWidth,
                height: totalHeight,
                child: NotchStyleBody(
                  style: notchStyle,
                  topWing: effectiveTopWing,
                  bottomRadius: radius.x,
                  borderColor: borderColor,
                  accent: accent,
                  artColor: media.dominantColor,
                  artwork: media.artworkBytes,
                  isPlaying: isPlaying,
                  isCollapsed: isCollapsed,
                  isIdle: notchState.mode == NotchMode.idle,
                  isHidden: isHidden,
                  contentSize: contentSize,
                  scale: settings.scaleFactor,
                  child: child ?? const SizedBox.shrink(),
                ),
              );
            },
          ),
        ),
      ),
    );

    // Overlay mode: active when Settings Dialog or Floating Lyrics is open.
    if (_showSettingsDialog || floatingLyrics.isVisible) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            // 1. Top Center: Main Notch (plays normally when settings is open!)
            Align(
              alignment: Alignment.topCenter,
              child: (floatingLyrics.isVisible && !_showSettingsDialog)
                  ? _buildMinimalBezelNotch(context)
                  : notchWidget,
            ),

            // 2. Desktop Floating Lyrics (if visible)
            if (floatingLyrics.isVisible)
              Positioned(
                left: floatingLyrics.position.dx,
                top: floatingLyrics.position.dy,
                child: SizedBox(
                  width: 740.0,
                  height: 115.0,
                  child: FloatingLyricsOverlay(
                    onClose: _exitFloatingLyrics,
                    onPositionChanged: (delta) {
                      final newPos = floatingLyrics.position + delta;
                      ref
                          .read(floatingLyricsProvider.notifier)
                          .updatePosition(newPos);
                      WindowService.instance.updateLyricsHitTest(
                        Rect.fromLTWH(newPos.dx, newPos.dy, 740.0, 115.0),
                        isLocked: floatingLyrics.isLocked,
                      );
                    },
                  ),
                ),
              ),

            // 3. Standalone popup Settings Dialog card (fluid, non-blocking, draggable!)
            if (_showSettingsDialog)
              Positioned(
                left: _settingsPosition.dx,
                top: _settingsPosition.dy,
                child: CallbackShortcuts(
                  bindings: {
                    const SingleActivator(LogicalKeyboardKey.escape):
                        _closeSettings,
                  },
                  child: Focus(
                    autofocus: true,
                    child: Container(
                      width: _settingsCardSize.width,
                      height: _settingsCardSize.height,
                      decoration: BoxDecoration(
                        color: const Color(0xFF16161A),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: const Color(0x22FFFFFF),
                          width: 1.0,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x88000000),
                            blurRadius: 28,
                            offset: Offset(0, 14),
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: SettingsPanel(
                          onClose: _closeSettings,
                          onDragHeader: (delta) {
                            setState(() {
                              final size = MediaQuery.sizeOf(context);
                              final next = _settingsPosition + delta;
                              _settingsPosition = Offset(
                                  next.dx.clamp(
                                      0.0,
                                      math.max(
                                          0.0,
                                          size.width -
                                              _settingsCardSize.width)),
                                  next.dy.clamp(
                                      0.0,
                                      math.max(
                                          0.0,
                                          size.height -
                                              _settingsCardSize.height)));
                            });
                            WindowService.instance.updateSettingsHitTest(
                              Rect.fromLTWH(
                                _settingsPosition.dx,
                                _settingsPosition.dy,
                                _settingsCardSize.width,
                                _settingsCardSize.height,
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    // Normal notch mode: standard top-center window
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Align(
        alignment: Alignment.topCenter,
        child: TickerMode(enabled: !_paused, child: notchWidget),
      ),
    );
  }

  Widget _buildContent(
    NotchMode mode,
    MediaState media,
    AppSettings settings,
  ) {
    final scale = settings.scaleFactor;
    switch (mode) {
      case NotchMode.hidden:
        return const SizedBox.shrink();

      case NotchMode.hoverPeek:
        final lyricsState = ref.watch(lyricsProvider);
        final lines = lyricsState.lyrics?.lines ?? const [];
        final activeIndex = lyricsState.activeLineIndex;
        String lineText = '';
        if (lines.isNotEmpty &&
            activeIndex >= 0 &&
            activeIndex < lines.length) {
          lineText = lines[activeIndex].text;
        } else if (media.hasMedia && media.title.isNotEmpty) {
          lineText = '${media.title} — ${media.artist}';
        } else {
          lineText = 'Current lyric line appears here as it plays';
        }

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10.0),
          child: Row(
            children: [
              // Left music banner
              MusicBanner(
                size: 24,
                media: media,
                borderRadius: BorderRadius.circular(6),
              ),
              const SizedBox(width: 8),
              // Center lyric text (auto-scrolling with faded edges when long)
              Expanded(
                child: FadedMarqueeText(
                  text: lineText,
                  textAlign: TextAlign.center,
                  fadeWidth: 16.0,
                  pixelsPerSecond: 35.0,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Spacer matching the left banner so the lyric text stays centered
              const SizedBox(width: 24),
            ],
          ),
        );

      case NotchMode.largePanel:
        return SettingsPanel(
          onClose: () => _transitionTo(_afterPanelMode()),
        );

      case NotchMode.expandedMedia:
        return FittedBox(
            child: SizedBox.fromSize(
                size: NotchDimensions.mediaSize,
                child: MediaExpandedView(
                  media: media,
                  onTogglePlayPause: () =>
                      ref.read(mediaProvider.notifier).togglePlayPause(),
                  onNext: () => ref.read(mediaProvider.notifier).next(),
                  onPrevious: () => ref.read(mediaProvider.notifier).previous(),
                  onSeek: (pos) => ref.read(mediaProvider.notifier).seek(pos),
                  onOpenSettings: _openSettings,
                  onCollapse: () => _transitionTo(_restingMode()),
                  onToggleFloatingLyrics: _toggleFloatingLyrics,
                )));

      case NotchMode.compact:
        if (_showBatteryHud) {
          return BatteryHudView(state: ref.read(batteryProvider));
        }
        if (media.hasMedia) {
          return MediaCompactView(
            media: media,
            onTogglePlayPause: () =>
                ref.read(mediaProvider.notifier).togglePlayPause(),
          );
        }
        return FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.touch_app_outlined,
                  size: 16, color: _resolveAccent(media, settings.accentMode)),
              const SizedBox(width: 8),
              const Text('Click for focus and tools',
                  style: TextStyle(fontSize: 13)),
            ]));

      case NotchMode.idle:
        if (ref.watch(dueProvider) != null) {
          return const Center(
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.notifications_active_outlined,
                        color: AppColors.brandCoral, size: 16),
                    SizedBox(width: 6),
                    Text('Reminder',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600))
                  ])));
        }
        if (settings.showTimer &&
            ref.watch(sessionProvider.select((s) => s.active))) {
          return Center(
              child: SessionBadge(_resolveAccent(media, settings.accentMode)));
        }
        final hasContent = _hasClosedContent(settings);
        return hasContent
            ? ClosedNotchView(scale: scale)
            : Center(child: NotchCenterBanner(scale: scale, media: media));
    }
  }
}
