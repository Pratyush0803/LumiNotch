// Run the real shell with isolated preferences and a taskbar entry for desktop QA.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:notchnook/core/window/window_service.dart';
import 'package:flutter/material.dart';
import 'package:notchnook/core/window/tray_service.dart';
import 'package:notchnook/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

Future<void> main() async {
  SharedPreferences.setMockInitialValues({
    'setting_onlineLookup': false,
    'setting_media': false,
    'setting_hover': false,
    'setting_notch_style': 'glass',
  });
  await app.main();
  await windowManager.setSkipTaskbar(false);
  await windowManager.setTitle('LumiNotch Review');
  Timer(const Duration(seconds: 25), TrayService.instance.quitApp);
  Future<void> capture(String name) async {
    await Future<void>.delayed(const Duration(seconds: 2));
    await WidgetsBinding.instance.endOfFrame;
    final view = WidgetsBinding.instance.renderViews.first;
    final layer = view.debugLayer! as OffsetLayer;
    final frame =
        await layer.toImage(Offset.zero & view.flutterView.physicalSize);
    final png = await frame.toByteData(format: ui.ImageByteFormat.png);
    frame.dispose();
    final directory = File(Platform.resolvedExecutable).parent;
    await File('${directory.path}/$name.png')
        .writeAsBytes(png!.buffer.asUint8List());
  }

  await capture('liquid-idle');
  WindowService.instance.onDrop!([r'C:\Examples\Release notes.txt']);
  await capture('liquid-expanded');
  await TrayService.instance.quitApp();
}
