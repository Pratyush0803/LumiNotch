import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:window_manager/window_manager.dart';
import '../constants/app_constants.dart';

class WindowService with WindowListener implements ScreenListener {
  WindowService._();
  static final WindowService instance = WindowService._();

  static const MethodChannel _overlayChannel =
      MethodChannel('notchnook/overlay');

  Size _currentSize = NotchDimensions.richIdleSize;

  /// Window moves are serialised so rapid transitions can't interleave.
  Future<void> _queue = Future<void>.value();
  Timer? _screenDebounce;

  Future<void> initialize() async {
    await windowManager.ensureInitialized();
    windowManager.addListener(this);
    ScreenRetriever.instance.addListener(this);

    final initialSize = Size(
      NotchDimensions.richIdleWidth + NotchDimensions.topWingRadius() * 2,
      NotchDimensions.richIdleHeight,
    );
    _currentSize = initialSize;

    final windowOptions = WindowOptions(
      size: initialSize,
      center: false,
      backgroundColor: Colors.transparent,
      skipTaskbar: true,
      titleBarStyle: TitleBarStyle.hidden,
      alwaysOnTop: true,
    );

    // The notch must never be closable via Alt+F4 / taskbar; quitting goes
    // through the tray menu (which calls windowManager.destroy()).
    await windowManager.setPreventClose(true);

    await windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.setAsFrameless();
      await windowManager.setHasShadow(false);
      await windowManager.setBackgroundColor(Colors.transparent);
      await windowManager.setAlwaysOnTop(true);
      await windowManager.setSkipTaskbar(true);
      await windowManager.setTitle(kAppName);

      await repositionToTopCenter(initialSize);

      // No focus(): the notch must not take keyboard focus from other apps.
      await windowManager.show();
    });
  }

  /// Positions the window at the top-center of the primary display.
  Future<void> repositionToTopCenter(Size size) {
    _currentSize = size;
    return _enqueue(() => _apply(size));
  }

  /// Update window size and recenter at the top edge.
  Future<void> updateSize(Size size) => repositionToTopCenter(size);

  Future<void> setVisible(bool visible) {
    return _enqueue(() async {
      try {
        if (visible) {
          await windowManager.show();
        } else {
          await windowManager.hide();
        }
      } catch (e) {
        debugPrint('Error changing $kAppName visibility: $e');
      }
    });
  }

  Future<void> _enqueue(Future<void> Function() job) {
    final next = _queue.then((_) => job());
    _queue = next.catchError((Object _) {});
    return next;
  }

  bool _isFloatingLyrics = false;
  bool get isFloatingLyrics => _isFloatingLyrics;

  ValueChanged<Offset>? onFloatingPositionChanged;

  /// Configures selective hit-testing in native C++ window proc.
  Future<void> updateOverlayHitTest({
    required bool enabled,
    bool isLocked = true,
    Rect? notchBounds,
    Rect? lyricsBounds,
    bool settingsVisible = false,
    Rect? settingsBounds,
  }) async {
    try {
      await _overlayChannel.invokeMethod('setOverlayHitTest', {
        'enabled': enabled,
        'isLocked': isLocked,
        'notchLeft': notchBounds?.left ?? 0.0,
        'notchTop': notchBounds?.top ?? 0.0,
        'notchRight': notchBounds?.right ?? 0.0,
        'notchBottom': notchBounds?.bottom ?? 0.0,
        'lyricsLeft': lyricsBounds?.left ?? 0.0,
        'lyricsTop': lyricsBounds?.top ?? 0.0,
        'lyricsRight': lyricsBounds?.right ?? 0.0,
        'lyricsBottom': lyricsBounds?.bottom ?? 0.0,
        'settingsVisible': settingsVisible,
        'settingsLeft': settingsBounds?.left ?? 0.0,
        'settingsTop': settingsBounds?.top ?? 0.0,
        'settingsRight': settingsBounds?.right ?? 0.0,
        'settingsBottom': settingsBounds?.bottom ?? 0.0,
      });
    } catch (e) {
      debugPrint('Error updating overlay hit-test: $e');
    }
  }

  /// Updates only the settings hit-test rect while dragging or repositioning.
  Future<void> updateSettingsHitTest(
    Rect settingsBounds, {
    bool visible = true,
  }) async {
    try {
      await _overlayChannel.invokeMethod('updateSettingsRect', {
        'settingsVisible': visible,
        'settingsLeft': settingsBounds.left,
        'settingsTop': settingsBounds.top,
        'settingsRight': settingsBounds.right,
        'settingsBottom': settingsBounds.bottom,
      });
    } catch (_) {}
  }

  /// Updates only the lyrics hit-test rect while dragging.
  Future<void> updateLyricsHitTest(
    Rect lyricsBounds, {
    bool isLocked = true,
  }) async {
    if (!_isFloatingLyrics) return;
    try {
      await _overlayChannel.invokeMethod('updateLyricsRect', {
        'isLocked': isLocked,
        'lyricsLeft': lyricsBounds.left,
        'lyricsTop': lyricsBounds.top,
        'lyricsRight': lyricsBounds.right,
        'lyricsBottom': lyricsBounds.bottom,
      });
    } catch (_) {}
  }

  /// Enters floating lyrics mode: expands the transparent window to cover the screen
  /// so both the Minimal Bezel Notch at the top and the Floating Lyrics overlay
  /// are visible with click-through elsewhere.
  Future<void> enterFloatingLyrics({
    required Rect notchBounds,
    required Rect lyricsBounds,
    bool isLocked = true,
  }) {
    _isFloatingLyrics = true;
    return _enqueue(() async {
      try {
        final display = await ScreenRetriever.instance.getPrimaryDisplay();
        // Cover primary display (subtracting 1 px height avoids Windows shell fullscreen heuristics)
        await windowManager.setBounds(
          Rect.fromLTWH(0, 0, display.size.width, display.size.height - 1),
        );
        await updateOverlayHitTest(
          enabled: true,
          isLocked: isLocked,
          notchBounds: notchBounds,
          lyricsBounds: lyricsBounds,
        );
      } catch (e) {
        debugPrint('Error entering floating lyrics: $e');
      }
    });
  }

  /// Exits floating lyrics mode and restores the window to top-center with [notchSize].
  Future<void> exitFloatingLyrics(Size notchSize) {
    _isFloatingLyrics = false;
    _currentSize = notchSize;
    return _enqueue(() async {
      try {
        await updateOverlayHitTest(enabled: false);
        await _apply(notchSize);
      } catch (e) {
        debugPrint('Error repositioning window on exit floating lyrics: $e');
      } finally {
        await updateOverlayHitTest(enabled: false);
      }
    });
  }

  bool _isModal = false;
  bool get isModal => _isModal;

  bool _isSettingsOpen = false;
  bool get isSettingsOpen => _isSettingsOpen;

  /// Enters settings overlay mode: expands the transparent window to cover the screen
  /// so both the Notch and the Settings card are visible with click-through elsewhere.
  Future<void> enterSettingsMode({
    required Rect notchBounds,
    required Rect settingsBounds,
    Rect? lyricsBounds,
    bool isLyricsLocked = true,
  }) {
    _isSettingsOpen = true;
    _isModal = true;
    return _enqueue(() async {
      try {
        final display = await ScreenRetriever.instance.getPrimaryDisplay();
        await windowManager.setBounds(
          Rect.fromLTWH(0, 0, display.size.width, display.size.height - 1),
        );
        await updateOverlayHitTest(
          enabled: true,
          isLocked: isLyricsLocked,
          notchBounds: notchBounds,
          lyricsBounds: lyricsBounds,
          settingsVisible: true,
          settingsBounds: settingsBounds,
        );
      } catch (e) {
        debugPrint('Error entering settings mode: $e');
      }
    });
  }

  /// Exits settings overlay mode and restores window to top-center with [size].
  Future<void> exitSettingsMode(Size size, {bool keepFloatingLyrics = false}) {
    _isSettingsOpen = false;
    _isModal = false;
    _currentSize = size;
    return _enqueue(() async {
      try {
        if (!keepFloatingLyrics) {
          await updateOverlayHitTest(enabled: false);
          await _apply(size);
        } else {
          await updateSettingsHitTest(Rect.zero, visible: false);
        }
      } catch (e) {
        debugPrint('Error exiting settings mode: $e');
      }
    });
  }

  /// Legacy modal helper.
  Future<void> enterModalMode() {
    _isModal = true;
    return _enqueue(() async {
      try {
        final display = await ScreenRetriever.instance.getPrimaryDisplay();
        await windowManager.setBounds(
          Rect.fromLTWH(0, 0, display.size.width, display.size.height - 1),
        );
      } catch (e) {
        debugPrint('Error entering modal mode: $e');
      }
    });
  }

  /// Legacy modal helper.
  Future<void> exitModalMode(Size size) => exitSettingsMode(size);

  Future<void> _apply(Size size) async {
    if (_isFloatingLyrics || _isModal) return;
    try {
      final display = await ScreenRetriever.instance.getPrimaryDisplay();

      // The primary display's origin is (0, 0). Use the full display width
      // and the physical top edge (not the work area), so the notch stays
      // flush with the top and centered regardless of where the taskbar is.
      final targetX = (display.size.width - size.width) / 2.0;
      const targetY = 0.0;

      await windowManager.setBounds(
        Rect.fromLTWH(targetX, targetY, size.width, size.height),
      );
    } catch (e) {
      debugPrint('Error repositioning $kAppName: $e');
    }
  }

  @override
  void onWindowClose() {
    // Intentionally ignored (preventClose is on). Quit via the tray menu.
  }

  @override
  void onWindowMoved() async {
    if (_isFloatingLyrics) {
      try {
        final pos = await windowManager.getPosition();
        onFloatingPositionChanged?.call(pos);
      } catch (_) {}
    }
  }

  @override
  void onScreenEvent(String eventType) {
    if (_isFloatingLyrics || _isModal) {
      // While in floating lyrics or modal dialog mode, do not forcibly reposition.
      return;
    }
    // Resolution, DPI or monitor layout changed. Debounce: Windows can fire
    // several events in a row while the layout settles.
    _screenDebounce?.cancel();
    _screenDebounce = Timer(const Duration(milliseconds: 300), () {
      repositionToTopCenter(_currentSize);
    });
  }
}
