# NotchNook

A macOS-style notch / Dynamic Island for the Windows desktop, built with
Flutter. It sits at the top-center of the primary display and shows
now-playing music with synced lyrics (LRCLIB) and a battery HUD. There is no
main window: the notch is the whole app, controlled from the tray icon.

## Run

```
flutter pub get
flutter run -d windows
flutter test
```

Requires Windows 10/11 and the Visual Studio "Desktop development with C++"
workload (the media integration is native C++/WinRT).

## Controls

- Hover (or click) the notch to expand it.
- Right-click the notch, the gear button, or the tray icon to open Settings.
- Tray menu: Settings, Pause/Resume, Quit. Alt+F4 does not close the notch.

## Layout

- `lib/core` - window, tray, theme, constants (`kAppName` is the single name).
- `lib/features/notch` - the shell, animation and modes.
- `lib/features/media` - media state, Windows service, views.
- `lib/features/lyrics` - LRC parser, LRCLIB client, cache, view.
- `lib/features/modules` - battery HUD.
- `lib/features/settings` - settings model, persistence, panel.
- `windows/runner/media_manager.cpp` - GSMTC (system media controls) bridge.
