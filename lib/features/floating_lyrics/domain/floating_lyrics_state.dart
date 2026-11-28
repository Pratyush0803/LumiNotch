import 'dart:ui';

import 'package:flutter/foundation.dart';

@immutable
class FloatingLyricsState {
  final bool isVisible;
  final bool isLocked;
  final Offset position;
  final bool isHovered;

  const FloatingLyricsState({
    this.isVisible = false,
    this.isLocked = true,
    this.position = const Offset(100, 100),
    this.isHovered = false,
  });

  FloatingLyricsState copyWith({
    bool? isVisible,
    bool? isLocked,
    Offset? position,
    bool? isHovered,
  }) {
    return FloatingLyricsState(
      isVisible: isVisible ?? this.isVisible,
      isLocked: isLocked ?? this.isLocked,
      position: position ?? this.position,
      isHovered: isHovered ?? this.isHovered,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FloatingLyricsState &&
          runtimeType == other.runtimeType &&
          isVisible == other.isVisible &&
          isLocked == other.isLocked &&
          position == other.position &&
          isHovered == other.isHovered;

  @override
  int get hashCode => Object.hash(isVisible, isLocked, position, isHovered);
}
