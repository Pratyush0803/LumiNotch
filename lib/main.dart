import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:window_manager/window_manager.dart';
import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'core/window/tray_service.dart';
import 'core/window/window_service.dart';
import 'features/notch/presentation/notch_shell.dart';

Future<void> main() async {
  await runZonedGuarded<Future<void>>(() async {
    WidgetsFlutterBinding.ensureInitialized();

    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      debugPrint('[FlutterError] ${details.exceptionAsString()}');
    };

    // The native window stays hidden until Dart shows it, so if window setup
    // throws we must still show it, otherwise the app runs invisibly.
    try {
      await WindowService.instance.initialize();
    } catch (e, st) {
      debugPrint('[main] Window initialization failed: $e\n$st');
      try {
        await windowManager.show();
      } catch (_) {}
    }

    try {
      await TrayService.instance.initialize();
    } catch (e, st) {
      debugPrint('[main] Tray initialization failed: $e\n$st');
    }

    try {
      await LiquidGlassWidgets.initialize();
    } catch (e, st) {
      debugPrint('[main] LiquidGlassWidgets initialization failed: $e\n$st');
    }

    runApp(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: const ProviderScope(
          child: NotchNookApp(),
        ),
      ),
    );
  }, (error, stack) {
    debugPrint('[main] Unhandled error: $error\n$stack');
  });
}

class NotchNookApp extends StatelessWidget {
  const NotchNookApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: kAppName,
      theme: AppTheme.transparentTheme,
      home: const NotchShell(),
    );
  }
}
