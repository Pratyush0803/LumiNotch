import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import 'notch_mode.dart';

export 'notch_mode.dart';

@immutable
class NotchState {
  final NotchMode mode;
  final Size currentSize;
  final Radius currentRadius;

  const NotchState({
    required this.mode,
    required this.currentSize,
    required this.currentRadius,
  });

  NotchState copyWith({
    NotchMode? mode,
    Size? currentSize,
    Radius? currentRadius,
  }) {
    return NotchState(
      mode: mode ?? this.mode,
      currentSize: currentSize ?? this.currentSize,
      currentRadius: currentRadius ?? this.currentRadius,
    );
  }
}

class NotchNotifier extends StateNotifier<NotchState> {
  NotchNotifier()
      : super(
          NotchState(
            mode: NotchMode.idle,
            currentSize: NotchDimensions.sizeFor(
              NotchMode.idle,
              scale: 1.0,
              hasClosedContent: true,
            ),
            currentRadius: NotchDimensions.radiusFor(
              NotchMode.idle,
              scale: 1.0,
              hasClosedContent: true,
            ),
          ),
        );

  void setMode(
    NotchMode mode, {
    double scale = 1.0,
    bool hasClosedContent = true,
  }) {
    final targetSize = NotchDimensions.sizeFor(
      mode,
      scale: scale,
      hasClosedContent: hasClosedContent,
    );
    final targetRadius = NotchDimensions.radiusFor(
      mode,
      scale: scale,
      hasClosedContent: hasClosedContent,
    );
    state = state.copyWith(
      mode: mode,
      currentSize: targetSize,
      currentRadius: targetRadius,
    );
  }
}

final notchProvider = StateNotifierProvider<NotchNotifier, NotchState>((ref) {
  return NotchNotifier();
});
