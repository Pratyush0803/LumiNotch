import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:launch_at_startup/launch_at_startup.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../domain/app_settings.dart';

class SettingsNotifier extends StateNotifier<AppSettings> {
  SettingsNotifier() : super(const AppSettings(onlineLookup: false)) {
    _load();
  }

  static const Duration _saveDelay = Duration(milliseconds: 400);

  Timer? _saveTimer;
  Future<void> _saveChain = Future<void>.value();

  /// What is currently stored on disk / in the registry.
  AppSettings _persisted = const AppSettings();

  Future<void> _load() async {
    try {
      launchAtStartup.setup(
        appName: kAppName,
        appPath: Platform.resolvedExecutable,
      );
    } catch (e) {
      debugPrint('[Settings] launchAtStartup.setup failed: $e');
    }

    try {
      final prefs = await SharedPreferences.getInstance();

      var startupEnabled = false;
      try {
        startupEnabled = await launchAtStartup.isEnabled();
      } catch (e) {
        debugPrint('[Settings] launchAtStartup.isEnabled failed: $e');
      }

      final loaded = AppSettings(
        mediaEnabled: prefs.getBool('setting_media') ?? true,
        batteryEnabled: prefs.getBool('setting_battery') ?? true,
        triggerOnHover: prefs.getBool('setting_hover') ?? true,
        doubleTapToHide: prefs.getBool('setting_double_tap_to_hide') ?? true,
        hideInFullscreen: prefs.getBool('setting_hide_in_fullscreen') ?? true,
        autoCollapseDelayMs: prefs.getInt('setting_collapse_delay') ?? 900,
        lyricsOffsetMs: prefs.getInt('setting_lyrics_offset') ?? 0,
        launchAtStartup: startupEnabled,
        accentMode: prefs.getString('setting_accent') ?? 'artwork',
        closedLeft: ClosedSlotType.fromString(
          prefs.getString('setting_closed_left'),
          ClosedSlotType.battery,
        ),
        closedRight: ClosedSlotType.fromString(
          prefs.getString('setting_closed_right'),
          ClosedSlotType.clockDate,
        ),
        batteryShowPercentage:
            prefs.getBool('setting_battery_show_percent') ?? true,
        clockFormat: ClockFormat.fromString(
          prefs.getString('setting_clock_format'),
          ClockFormat.h12,
        ),
        dateMode: DateMode.fromString(
          prefs.getString('setting_date_mode'),
          DateMode.day,
        ),
        clockShowSeconds: prefs.getBool('setting_clock_show_seconds') ?? false,
        notchScale: prefs.getInt('setting_notch_scale') ?? 100,
        targetDisplay: prefs.getString('setting_target_display') ?? 'primary',
        weatherEnabled: prefs.getBool('setting_weather_enabled') ?? false,
        weatherCity: prefs.getString('setting_weather_city') ?? '',
        weatherLat: prefs.getDouble('setting_weather_lat') ?? 0.0,
        weatherLon: prefs.getDouble('setting_weather_lon') ?? 0.0,
        weatherUnit: prefs.getString('setting_weather_unit') ?? 'celsius',
        reduceMotion: prefs.getBool('setting_reduceMotion') ?? false,
        expireShelf: prefs.getBool('setting_expireShelf') ?? false,
        timerSound: prefs.getBool('setting_timerSound') ?? false,
        clipLimit: prefs.getInt('setting_clipLimit') ?? 20,
        showTimer: prefs.getBool('setting_showTimer') ?? true,
        onlineLookup: prefs.getBool('setting_onlineLookup') ?? true,
        showAudioDevice: prefs.getBool('setting_show_audio_device') ?? true,
        visualizerStyle: VisualizerStyle.fromString(
          prefs.getString('setting_visualizer_style'),
          VisualizerStyle.mirror,
        ),
      ).sanitized();

      _persisted = loaded;
      if (mounted) state = loaded;
    } catch (e) {
      debugPrint('[Settings] load failed, using defaults: $e');
    }
  }

  /// Applies [newSettings] immediately and persists them shortly afterwards.
  /// Safe to call on every slider tick: writes are debounced, and only
  /// values that actually changed are written.
  Future<void> updateSettings(AppSettings newSettings) async {
    final next = newSettings.sanitized();
    if (next == state) return;
    state = next;
    _scheduleSave();
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(_saveDelay, flush);
  }

  Future<void> flush() {
    _saveTimer?.cancel();
    final snapshot = state;
    return _saveChain = _saveChain.then((_) => _persist(snapshot));
  }

  Future<void> _persist(AppSettings current) async {
    final previous = _persisted;
    if (current == previous) return;

    try {
      final prefs = await SharedPreferences.getInstance();

      if (current.mediaEnabled != previous.mediaEnabled) {
        await prefs.setBool('setting_media', current.mediaEnabled);
      }
      if (current.batteryEnabled != previous.batteryEnabled) {
        await prefs.setBool('setting_battery', current.batteryEnabled);
      }
      if (current.triggerOnHover != previous.triggerOnHover) {
        await prefs.setBool('setting_hover', current.triggerOnHover);
      }
      if (current.doubleTapToHide != previous.doubleTapToHide) {
        await prefs.setBool(
            'setting_double_tap_to_hide', current.doubleTapToHide);
      }
      if (current.hideInFullscreen != previous.hideInFullscreen) {
        await prefs.setBool(
            'setting_hide_in_fullscreen', current.hideInFullscreen);
      }
      if (current.autoCollapseDelayMs != previous.autoCollapseDelayMs) {
        await prefs.setInt(
            'setting_collapse_delay', current.autoCollapseDelayMs);
      }
      if (current.lyricsOffsetMs != previous.lyricsOffsetMs) {
        await prefs.setInt('setting_lyrics_offset', current.lyricsOffsetMs);
      }
      if (current.accentMode != previous.accentMode) {
        await prefs.setString('setting_accent', current.accentMode);
      }
      if (current.closedLeft != previous.closedLeft) {
        await prefs.setString('setting_closed_left', current.closedLeft.name);
      }
      if (current.closedRight != previous.closedRight) {
        await prefs.setString('setting_closed_right', current.closedRight.name);
      }
      if (current.batteryShowPercentage != previous.batteryShowPercentage) {
        await prefs.setBool(
          'setting_battery_show_percent',
          current.batteryShowPercentage,
        );
      }
      if (current.clockFormat != previous.clockFormat) {
        await prefs.setString('setting_clock_format', current.clockFormat.name);
      }
      if (current.dateMode != previous.dateMode) {
        await prefs.setString('setting_date_mode', current.dateMode.name);
      }
      if (current.clockShowSeconds != previous.clockShowSeconds) {
        await prefs.setBool(
          'setting_clock_show_seconds',
          current.clockShowSeconds,
        );
      }
      if (current.notchScale != previous.notchScale) {
        await prefs.setInt('setting_notch_scale', current.notchScale);
      }
      if (current.targetDisplay != previous.targetDisplay) {
        await prefs.setString('setting_target_display', current.targetDisplay);
      }
      if (current.weatherEnabled != previous.weatherEnabled) {
        await prefs.setBool('setting_weather_enabled', current.weatherEnabled);
      }
      if (current.weatherCity != previous.weatherCity) {
        await prefs.setString('setting_weather_city', current.weatherCity);
      }
      if (current.weatherLat != previous.weatherLat) {
        await prefs.setDouble('setting_weather_lat', current.weatherLat);
      }
      if (current.weatherLon != previous.weatherLon) {
        await prefs.setDouble('setting_weather_lon', current.weatherLon);
      }
      if (current.weatherUnit != previous.weatherUnit) {
        await prefs.setString('setting_weather_unit', current.weatherUnit);
      }
      if (current.reduceMotion != previous.reduceMotion) {
        await prefs.setBool('setting_reduceMotion', current.reduceMotion);
      }
      if (current.expireShelf != previous.expireShelf) {
        await prefs.setBool('setting_expireShelf', current.expireShelf);
      }
      if (current.timerSound != previous.timerSound) {
        await prefs.setBool('setting_timerSound', current.timerSound);
      }
      if (current.clipLimit != previous.clipLimit) {
        await prefs.setInt('setting_clipLimit', current.clipLimit);
      }
      if (current.showTimer != previous.showTimer) {
        await prefs.setBool('setting_showTimer', current.showTimer);
      }
      if (current.onlineLookup != previous.onlineLookup) {
        await prefs.setBool('setting_onlineLookup', current.onlineLookup);
      }
      if (current.showAudioDevice != previous.showAudioDevice) {
        await prefs.setBool(
          'setting_show_audio_device',
          current.showAudioDevice,
        );
      }

      if (current.visualizerStyle != previous.visualizerStyle) {
        await prefs.setString(
          'setting_visualizer_style',
          current.visualizerStyle.name,
        );
      }

      // Registry write only when the toggle really changed.
      if (current.launchAtStartup != previous.launchAtStartup) {
        if (current.launchAtStartup) {
          await launchAtStartup.enable();
        } else {
          await launchAtStartup.disable();
        }
      }

      _persisted = current;
    } catch (e) {
      debugPrint('[Settings] save failed: $e');
    }
  }

  Future<void> setTriggerOnHover(bool hover) =>
      updateSettings(state.copyWith(triggerOnHover: hover));

  Future<void> setLyricsOffset(int offsetMs) =>
      updateSettings(state.copyWith(lyricsOffsetMs: offsetMs));

  Future<void> setLaunchAtStartup(bool enable) =>
      updateSettings(state.copyWith(launchAtStartup: enable));

  Future<void> setNotchScale(int scale) =>
      updateSettings(state.copyWith(notchScale: scale));

  Future<void> setVisualizerStyle(VisualizerStyle style) =>
      updateSettings(state.copyWith(visualizerStyle: style));

  @override
  void dispose() {
    flush();
    super.dispose();
  }
}

final settingsProvider =
    StateNotifierProvider<SettingsNotifier, AppSettings>((ref) {
  return SettingsNotifier();
});
