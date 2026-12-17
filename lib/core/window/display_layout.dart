import 'dart:ui';
import 'package:screen_retriever/screen_retriever.dart';

/// The screen plugin returns each origin in that monitor's logical units.
/// window_manager accepts coordinates in the current window's units.
Rect displayBounds(Display monitor, Size? notch, double currentDpiScale) {
  final scale = (monitor.scaleFactor ?? currentDpiScale) / currentDpiScale;
  final origin = monitor.visiblePosition ?? Offset.zero;
  final size = notch ?? Size(monitor.size.width, monitor.size.height - 1);
  return Rect.fromLTWH(
      (origin.dx + (monitor.size.width - size.width) / 2) * scale,
      origin.dy * scale,
      size.width * scale,
      size.height * scale);
}

String monitorKey(Display display) =>
    display.name?.isNotEmpty == true ? display.name! : display.id;
