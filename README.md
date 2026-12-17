<div align="center">

  <img src="assets/branding/png/notchnook_icon_256.png" width="96" height="96" alt="LumiNotch Logo" />

  # LumiNotch

  **A macOS-style Dynamic Notch & Dynamic Island experience for the Windows desktop.**

  [![Build & Release](https://github.com/Pratyush0803/LumiNotch/actions/workflows/release.yml/badge.svg)](https://github.com/Pratyush0803/LumiNotch/actions/workflows/release.yml)
  [![Platform](https://img.shields.io/badge/Platform-Windows%2010%20%7C%2011-0078D6?logo=windows&logoColor=white)](https://github.com/Pratyush0803/LumiNotch)
  [![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
  [![Native C++/WinRT](https://img.shields.io/badge/Native-C%2B%2B%20%2F%20WinRT-00599C?logo=c%2B%2B&logoColor=white)](https://learn.microsoft.com/en-us/windows/uwp/cpp-and-winrt-apis/)
  [![License](https://img.shields.io/badge/License-GPL--3.0-blue.svg)](LICENSE)

</div>

---

## 🌟 Overview

**LumiNotch** brings the fluid, interactive Dynamic Notch from macOS directly to Windows 10 and 11. Anchored to the top-center of your display, it gracefully morphs between a sleek hardware pill, an information-rich status HUD, an edge-faded scrolling lyric monitor, and a fully featured media playback nook.

There is no standard window frame, titlebar, or taskbar icon—the Notch itself is the entire app, floating seamlessly above your desktop and configured through a clean tray menu and settings panel.

---

## 🎨 App UI Showcase

### 1. Idle Closed Notch & Status Slots
Flanked by modular status slots showing battery HUD, 12h/24h clock, and live date:

<p align="center">
  <img src="docs/images/collapsed.png" alt="Idle Closed Notch" width="600" />
</p>

### 2. Hover Peek with Edge-Faded Auto-Scrolling Lyrics
Hovering the notch instantly expands it to reveal currently playing lyrics. Long sentences smoothly glide from start to finish with gradient fades at both edges:

<p align="center">
  <img src="docs/images/moving_lyrics.png" alt="Hover Peek Scrolling Lyrics" width="680" />
</p>

### 3. Expanded Media Nook (Now Playing)
Click to expand into full music playback controls with live album art, track details, interactive seek bar, and animated color mesh:

<p align="center">
  <img src="docs/images/playing.png" alt="Expanded Media Nook - Now Playing" width="700" />
</p>

### 4. Expanded Media Nook (Synchronized Lyrics)
Switch to the Lyrics tab for real-time karaoke-style synchronized LRCLIB lyrics that follow the song as it plays:

<p align="center">
  <img src="docs/images/lyrics.png" alt="Expanded Media Nook - Synchronized Lyrics" width="700" />
</p>

---

## Desktop companion

Click the notch for music, lyrics, focus timers, a session task list, a Windows file shelf, saved clipboard text and live system usage. [Read the controls, privacy details and platform limits](docs/companion.md). The screenshots above show the earlier media interface.

## ✨ Features

- **Dynamic Notch Morphing**: Uses spring curves and smooth Bézier fillets with top wings to fluidly transition between:
  - `Idle`: Minimal camera pill.
  - `Closed Notch`: Rich pill with configurable left/right slots.
  - `Hover Peek`: Expands on mouse hover with album art, visualizer, and auto-scrolling lyrics.
  - `Expanded Media`: Full music controller with animated color meshes and synchronized lyrics.
  - `Sliver / Hidden`: Double-tap to tuck away into an ultra-thin sliver.
- **Auto-Scrolling Faded Hover Lyrics**:
  - Intelligently detects whether lyric sentences fit within the notch width.
  - Short lines remain centered.
  - Long sentences auto-scroll at a readable speed (~35 px/sec) with pauses at start and end.
  - Horizontal gradient shader masks on both edges for a smooth, fade-in/fade-out aesthetic.
- **Native Windows GSMTC Media Intelligence**:
  - Deep C++/WinRT integration with Windows Global System Media Transport Controls.
  - Instant metadata and playback sync for Spotify, Apple Music, YouTube Music, Tidal, Chrome, Edge, and VLC.
- **Synchronized Lyrics via LRCLIB**:
  - Automatically fetches time-synced lyrics based on track title, artist, album, and duration.
  - Local caching for instant offline playback.
  - Configurable millisecond sync offset slider (-1500ms to +1500ms).
- **Desktop Floating Lyrics Overlay**:
  - Translucent lyrics widget that floats on top of all full-screen games and apps.
  - Click-through by default so your mouse clicks pass straight through to background apps.
  - Unlock mode lets you drag and reposition the lyrics anywhere on screen.
- **In-App Auto-Updater**:
  - Directly queries GitHub Releases (`Pratyush0803/LumiNotch`).
  - Resumable chunked file streaming with live speed (`MB/s`) and dynamic ETA calculations.
  - One-click installer extraction and automatic app restart.
  - Built-in simulation toggle ("Demo Mode") for testing all update UI states without an active release.
- **Personalization & Accessibility**:
  - Scalable dimensions: Scale the notch from 50% to 160% to fit any resolution or display scaling.
  - Customizable slots: Battery HUD (with optional percentage), 12h/24h Clock, Date, or Visualizer.
  - Dynamic accents: Adaptive album artwork color sampling or vibrant preset themes (Coral, Emerald, Blue, Purple).
  - Launch at startup integration with Windows Registry.

---

## 🚀 Installation & Download

### Prebuilt Binary (Recommended)
1. Head to the **[Releases](https://github.com/Pratyush0803/LumiNotch/releases)** tab.
2. Download the latest `LumiNotch-Windows-x64.zip` or `LumiNotch-Setup.exe`.
3. Extract the archive or run the setup installer.
4. Run `LumiNotch.exe`.

> **Tip**: Left-click the tray icon or right-click the notch to open **Settings**, then enable **"Launch at login"** to have LumiNotch start automatically when you sign in.

---

## 🛠️ Building from Source

### Prerequisites
- **Windows 10/11** (64-bit).
- **[Flutter SDK](https://docs.flutter.dev/get-started/install/windows)** (version 3.13.5 or higher).
- **[Visual Studio 2022](https://visualstudio.microsoft.com/)** with the **"Desktop development with C++"** workload and Windows 10/11 SDK installed.

### Steps
1. Clone the repository:
   ```powershell
   git clone https://github.com/Pratyush0803/LumiNotch.git
   cd LumiNotch
   ```

2. Fetch Flutter dependencies:
   ```powershell
   flutter pub get
   ```

3. Run the automated test suite:
   ```powershell
   flutter test
   ```

4. Launch in debug mode:
   ```powershell
   flutter run -d windows
   ```

5. Compile a standalone production release:
   ```powershell
   flutter build windows --release
   ```
   The compiled executable and required runtime libraries will be generated in:
   `build\windows\x64\runner\Release\`

---

## 🤖 Automated CI/CD Release Pipeline

LumiNotch features a continuous deployment workflow powered by **GitHub Actions** (`.github/workflows/release.yml`):

1. Pushing a version tag (e.g. `v1.1.0`) triggers an automated build on `windows-latest`.
2. The workflow verifies tests, compiles the native Windows binary, packages `LumiNotch-Windows-x64.zip` and `LumiNotch-Setup.exe`, and generates SHA-256 checksum files.
3. Automatically publishes a new GitHub Release with release notes and downloadable assets.
4. Existing LumiNotch installations automatically detect the new release and prompt the user to update.

---

## 📁 Project Architecture

```
luminotch/
├── .github/workflows/
│   └── release.yml                 # CI/CD Windows build & release workflow
├── assets/
│   └── branding/                   # Icons, tray icons, and desktop branding
├── lib/
│   ├── core/
│   │   ├── constants/              # Identity (kAppName, kAppVersion), dimensions
│   │   ├── theme/                  # Color palettes, dark glass aesthetics
│   │   └── window/                 # WindowManager and SystemTray services
│   ├── features/
│   │   ├── floating_lyrics/        # Translucent desktop floating lyrics overlay
│   │   ├── lyrics/                 # LRCLIB API client, LRC parser, local cache
│   │   ├── media/                  # WinRT GSMTC media bridge, visualizer, views
│   │   ├── modules/                # Battery and clock modular slots
│   │   ├── notch/                  # Bézier notch painter, morphing shell, marquee
│   │   ├── settings/               # App configuration, persistence, settings panel
│   │   └── updater/                # GitHub Releases client, Riverpod notifier, UI
│   └── main.dart                   # Application entry point
├── windows/
│   └── runner/
│       └── media_manager.cpp       # Native C++/WinRT GSMTC media controller
└── pubspec.yaml
```

---

## 🤝 Contributing

Contributions, issues, and feature requests are welcome!
Feel free to open an issue or submit a pull request on the [GitHub Repository](https://github.com/Pratyush0803/LumiNotch).

---

## 📄 License

This project is licensed under the terms of the [GNU General Public License v3.0](LICENSE).
