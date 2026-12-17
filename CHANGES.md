# LumiNotch Change Log

## v1.2.0

- Added focus sessions, a stopwatch, tasks, local reminders and calendar file imports.
- Added a Windows file shelf, opt-in clipboard history and on-demand system monitoring.
- Replaced the Glass style with Liquid Glass and preserved existing style selections.
- Improved playback controls, display placement, startup reliability and background resource use.
- Added privacy controls for online track lookup and session-only clipboard monitoring.

## Phase 1: Scaled Dimensions, Settings Model, Richer Closed Notch, & Clock/Date (Verified)
- Centralized scaled dimensions in `NotchDimensions.sizeFor` and `radiusFor` (60% to 120%).
- Expanded `AppSettings` with full sanitization and persistence for slot configurations, clock format (12h/24h), date modes, scale, and weather.
- Implemented `ClosedNotchView` with configurable left and right slots flanking the camera hardware pill.
- Clock and date formatting with boundary-aligned timers (once per minute, or once per second if seconds enabled).
- Added unit tests in `test/settings_test.dart`, `test/clock_formatter_test.dart`, and `test/notch_dimensions_test.dart`.

Verification results:
- `flutter pub get`: Succeeded without conflicts.
- `flutter analyze`: 0 issues found.
- `flutter test`: 37/37 tests passed.
- `flutter build windows`: Built successfully (`build\windows\x64\runner\Release\NotchNook.exe`).
