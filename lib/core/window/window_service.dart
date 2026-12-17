import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:window_manager/window_manager.dart';
import '../constants/app_constants.dart';
import 'display_layout.dart';

class WindowService with WindowListener implements ScreenListener {
  WindowService._();
  static final WindowService instance = WindowService._();

  static const MethodChannel _overlayChannel =
      MethodChannel('notchnook/overlay');

  ValueChanged<List<String>>? onDrop;
  VoidCallback? onClipboardChange;
  static Future<bool> monitor(bool enabled) async =>
      await _overlayChannel.invokeMethod<bool>('watchClipboard', enabled) ??
      false;
  static Future<Object?> readClip() =>
      _overlayChannel.invokeMethod<Object>('readClip');
  static Future<bool> copyImage(Uint8List dib) async =>
      await _overlayChannel.invokeMethod<bool>('copyImage', dib) ?? false;

  static Future<void> volume({required bool up}) async {
    try {
      await _overlayChannel.invokeMethod<void>(up ? 'volumeUp' : 'volumeDown');
    } on PlatformException {
      debugPrint('Volume control unavailable');
    }
  }

  static Future<void> timerSound() async {
    if (defaultTargetPlatform != TargetPlatform.windows) return;
    try {
      await _overlayChannel.invokeMethod<void>('timerSound');
    } on PlatformException {
      debugPrint('Timer sound unavailable');
    }
  }

  static Future<void> editText() async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      try {
        await _overlayChannel.invokeMethod<void>('editText');
      } on PlatformException {
        debugPrint('Unable to activate editor');
      }
    }
  }

  static Future<bool> dragCopy(String path) async {
    try {
      return await _overlayChannel.invokeMethod<bool>('dragCopy', path) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Size _currentSize = NotchDimensions.richIdleSize;

  /// Window moves are serialised so rapid transitions can't interleave.
  Future<void> _queue = Future<void>.value();
  Timer? _screenDebounce;

  Future<void> initialize() async {
    _overlayChannel.setMethodCallHandler((call) async {
      if (call.method == 'clipboardChanged') onClipboardChange?.call();
      if (call.method == 'filesDropped') {
        onDrop?.call((call.arguments as List).cast<String>());
      }
    });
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

    // The plugin's optional callback is void and cannot await async setup.
    await windowManager.waitUntilReadyToShow(windowOptions);
    await windowManager.setAsFrameless();
    await windowManager.setHasShadow(false);
    await windowManager.setBackgroundColor(Colors.transparent);
    await windowManager.setAlwaysOnTop(true);
    await windowManager.setSkipTaskbar(true);
    await windowManager.setTitle(kAppName);
    await repositionToTopCenter(initialSize);
    await windowManager.show(inactive: true);
    // Windows may honor the launcher's hidden startup flag on the first show.
    if (!await windowManager.isVisible()) {
      await windowManager.show(inactive: true);
    }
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

  VoidCallback? onOverlayDisplayChange;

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
        await _place(null);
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
        await _place(null);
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
        await _place(null);
      } catch (e) {
        debugPrint('Error entering modal mode: $e');
      }
    });
  }

  /// Legacy modal helper.
  Future<void> exitModalMode(Size size) => exitSettingsMode(size);

  String targetDisplay = 'primary';

  Future<Display> currentDisplay() async {
    if (targetDisplay != 'primary') {
      final all = await ScreenRetriever.instance.getAllDisplays();
      for (final display in all) {
        if (monitorKey(display) == targetDisplay) return display;
      }
    }
    return ScreenRetriever.instance.getPrimaryDisplay();
  }

  Future<void> _place(Size? size) async {
    final display = await currentDisplay();
    final ratio =
        WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio;
    await windowManager.setBounds(displayBounds(display, size, ratio));
  }

  Future<void> _apply(Size size) async {
    if (_isFloatingLyrics || _isModal) return;
    try {
      await _place(size);
    } catch (e) {
      debugPrint('Error repositioning $kAppName: $e');
    }
  }

  @override
  void onWindowClose() {
    // Intentionally ignored (preventClose is on). Quit via the tray menu.
  }

  @override
  void onScreenEvent(String eventType) {
    // Resolution, DPI or monitor layout changed. Debounce: Windows can fire
    // several events in a row while the layout settles.
    _screenDebounce?.cancel();
    _screenDebounce = Timer(const Duration(milliseconds: 300), () {
      if (_isFloatingLyrics || _isModal) {
        onOverlayDisplayChange?.call();
      } else {
        repositionToTopCenter(_currentSize);
      }
    });
  }
}
