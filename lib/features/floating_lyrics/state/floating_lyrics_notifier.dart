import 'dart:ui';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/floating_lyrics_state.dart';

final floatingLyricsProvider =
    StateNotifierProvider<FloatingLyricsNotifier, FloatingLyricsState>((ref) {
  return FloatingLyricsNotifier();
});

class FloatingLyricsNotifier extends StateNotifier<FloatingLyricsState> {
  FloatingLyricsNotifier() : super(const FloatingLyricsState()) {
    _loadFromPrefs();
  }

  static const String _keyX = 'setting_floating_lyrics_x';
  static const String _keyY = 'setting_floating_lyrics_y';
  static const String _keyLocked = 'setting_floating_lyrics_locked';

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final x = prefs.getDouble(_keyX);
      final y = prefs.getDouble(_keyY);
      final locked = prefs.getBool(_keyLocked) ?? true;

      if (x != null && y != null) {
        state = state.copyWith(
          position: Offset(x, y),
          isLocked: locked,
        );
      } else {
        state = state.copyWith(isLocked: locked);
      }
    } catch (_) {}
  }

  void show({Offset? initialPosition}) {
    if (initialPosition != null && state.position == const Offset(100, 100)) {
      state = state.copyWith(
        isVisible: true,
        position: initialPosition,
      );
      _savePosition(initialPosition);
    } else {
      state = state.copyWith(isVisible: true);
    }
  }

  void hide() {
    state = state.copyWith(isVisible: false, isHovered: false);
  }

  void toggleVisibility() {
    if (state.isVisible) {
      hide();
    } else {
      show();
    }
  }

  void toggleLock() {
    final next = !state.isLocked;
    state = state.copyWith(isLocked: next);
    _saveLocked(next);
  }

  void setLocked(bool locked) {
    if (state.isLocked == locked) return;
    state = state.copyWith(isLocked: locked);
    _saveLocked(locked);
  }

  void updatePosition(Offset newPosition) {
    if (state.position == newPosition) return;
    state = state.copyWith(position: newPosition);
    _savePosition(newPosition);
  }

  void setHovered(bool hovered) {
    if (state.isHovered == hovered) return;
    state = state.copyWith(isHovered: hovered);
  }

  Future<void> _savePosition(Offset pos) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_keyX, pos.dx);
      await prefs.setDouble(_keyY, pos.dy);
    } catch (_) {}
  }

  Future<void> _saveLocked(bool locked) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyLocked, locked);
    } catch (_) {}
  }
}
