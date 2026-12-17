// Build as a separate Windows debug target. Run with --multi-instance.
// Preferences are in memory and online track lookup stays off.
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:notchnook/core/window/tray_service.dart';
import 'package:notchnook/core/window/window_service.dart';
import 'package:notchnook/features/companion/state/system.dart';
import 'package:notchnook/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

Future<void> main() async {
  final watchdog = Timer(const Duration(seconds: 35), () => exit(2));
  SharedPreferences.setMockInitialValues({
    'setting_onlineLookup': false,
    'setting_hover': false,
    'setting_media': false,
  });
  await app.main();
  final errors = <FlutterErrorDetails>[];
  FlutterError.onError = errors.add;
  final scope = ProviderContainer();
  try {
    await Future<void>.delayed(const Duration(seconds: 2));
    final idle = await windowManager.getSize();
    if (!await windowManager.isVisible()) exit(3);
    if (idle.height > 60) exit(7);
    WindowService.instance.onDrop!([r'C:\sample.txt']);
    await Future<void>.delayed(const Duration(seconds: 1));
    final expanded = await windowManager.getSize();
    if (expanded.height < 200 || expanded.width <= idle.width) exit(4);
    final usage = await scope.read(usageProvider.future);
    if (usage.ram == null || usage.disk == null) exit(5);
    if (errors.isNotEmpty) exit(6);
    await TrayService.instance.quitApp();
  } finally {
    scope.dispose();
    watchdog.cancel();
  }
}
