import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';
import '../constants/app_constants.dart';

class TrayService with TrayListener {
  TrayService._();
  static final TrayService instance = TrayService._();

  VoidCallback? onOpenSettings;
  VoidCallback? onTogglePause;
  VoidCallback? onToggleFloatingLyrics;

  bool _paused = false;

  Future<void> initialize() async {
    trayManager.addListener(this);

    final iconPath = Platform.isWindows
        ? 'assets/branding/desktop/app_icon.ico'
        : 'assets/branding/tray/tray_black_32.png';
    try {
      await trayManager.setIcon(iconPath, isTemplate: true);
      await trayManager.setToolTip(kAppName);
      await _applyMenu();
    } catch (e) {
      debugPrint('Tray initialization error: $e');
    }
  }

  /// Updates the "Pause / Resume" label.
  Future<void> setPaused(bool paused) async {
    _paused = paused;
    try {
      await _applyMenu();
    } catch (e) {
      debugPrint('Tray menu update error: $e');
    }
  }

  Future<void> _applyMenu() {
    final menu = Menu(
      items: [
        MenuItem(
          key: 'app_header',
          label: kAppName,
          disabled: true,
        ),
        MenuItem.separator(),
        MenuItem(
          key: 'floating_lyrics',
          label: 'Floating Lyrics',
          disabled: false,
        ),
        MenuItem(
          key: 'settings',
          label: 'Settings',
          disabled: false,
        ),
        MenuItem(
          key: 'pause',
          label: _paused ? 'Resume $kAppName' : 'Pause $kAppName',
          disabled: false,
        ),
        MenuItem.separator(),
        MenuItem(
          key: 'quit',
          label: 'Quit $kAppName',
        ),
      ],
    );
    return trayManager.setContextMenu(menu);
  }

  @override
  void onTrayIconMouseDown() {
    // Left click opens Settings (the notch itself is always on screen).
    onOpenSettings?.call();
  }

  @override
  void onTrayIconRightMouseDown() {
    trayManager.popUpContextMenu();
  }

  /// Quits the entire application cleanly.
  Future<void> Function()? beforeQuit;

  Future<void> quitApp() async {
    await beforeQuit?.call();
    try {
      await trayManager.destroy();
    } catch (e) {
      debugPrint('Tray destroy error: $e');
    }
    try {
      await windowManager.destroy();
    } catch (e) {
      debugPrint('Window destroy error: $e');
    }
    exit(0);
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) async {
    switch (menuItem.key) {
      case 'quit':
        await quitApp();
        break;
      case 'floating_lyrics':
        onToggleFloatingLyrics?.call();
        break;
      case 'settings':
        onOpenSettings?.call();
        break;
      case 'pause':
        onTogglePause?.call();
        break;
    }
  }

  void dispose() {
    trayManager.removeListener(this);
  }
}
