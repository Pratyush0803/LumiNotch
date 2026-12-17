#include "flutter_window.h"

#include <cmath>
#include <optional>
#include <windows.h>
#include <windowsx.h>

#include "flutter/generated_plugin_registrant.h"
#include "media_manager.h"
#include "shelf.h"
#include "clipboard_history.h"
#include "audio_capture_manager.h"

namespace {

HHOOK g_mouse_hook = nullptr;
HWND g_flutter_hwnd = nullptr;
bool g_overlay_enabled = false;
bool g_lyrics_locked = true;

int g_notch_left = 0;
int g_notch_top = 0;
int g_notch_right = 0;
int g_notch_bottom = 0;

int g_lyrics_left = 0;
int g_lyrics_top = 0;
int g_lyrics_right = 0;
int g_lyrics_bottom = 0;

bool g_settings_visible = false;
int g_settings_left = 0;
int g_settings_top = 0;
int g_settings_right = 0;
int g_settings_bottom = 0;

void UpdateClickThroughState() {
  if (!g_flutter_hwnd || !g_overlay_enabled) return;

  POINT pt;
  if (!::GetCursorPos(&pt)) return;

  ::ScreenToClient(g_flutter_hwnd, &pt);

  bool inside_notch = (pt.x >= g_notch_left && pt.x <= g_notch_right &&
                       pt.y >= g_notch_top && pt.y <= g_notch_bottom);
  bool inside_lyrics = (!g_lyrics_locked) &&
                       (pt.x >= g_lyrics_left && pt.x <= g_lyrics_right &&
                        pt.y >= g_lyrics_top && pt.y <= g_lyrics_bottom);
  bool inside_settings = g_settings_visible &&
                         (pt.x >= g_settings_left && pt.x <= g_settings_right &&
                          pt.y >= g_settings_top && pt.y <= g_settings_bottom);

  bool should_be_interactive = inside_notch || inside_lyrics || inside_settings;

  // Don't suddenly become transparent if the user is holding left button down (e.g. dragging)
  bool is_lbutton_down = (::GetAsyncKeyState(VK_LBUTTON) & 0x8000) != 0;
  LONG_PTR ex_style = ::GetWindowLongPtr(g_flutter_hwnd, GWL_EXSTYLE);
  bool is_transparent = (ex_style & WS_EX_TRANSPARENT) != 0;

  if (is_lbutton_down && !is_transparent) {
    return;
  }

  if (should_be_interactive && is_transparent) {
    ::SetWindowLongPtr(g_flutter_hwnd, GWL_EXSTYLE, ex_style & ~WS_EX_TRANSPARENT);
    ::SetWindowPos(g_flutter_hwnd, nullptr, 0, 0, 0, 0,
                   SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_FRAMECHANGED | SWP_NOACTIVATE);
  } else if (!should_be_interactive && !is_transparent) {
    ::SetWindowLongPtr(g_flutter_hwnd, GWL_EXSTYLE, ex_style | WS_EX_TRANSPARENT);
    ::SetWindowPos(g_flutter_hwnd, nullptr, 0, 0, 0, 0,
                   SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_FRAMECHANGED | SWP_NOACTIVATE);
  }
}

LRESULT CALLBACK LowLevelMouseProc(int nCode, WPARAM wParam, LPARAM lParam) {
  if (nCode >= 0 && g_overlay_enabled && g_flutter_hwnd) {
    if (wParam == WM_MOUSEMOVE || wParam == WM_NCMOUSEMOVE ||
        wParam == WM_LBUTTONUP || wParam == WM_RBUTTONUP) {
      UpdateClickThroughState();
    }
  }
  return ::CallNextHookEx(g_mouse_hook, nCode, wParam, lParam);
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {
  if (g_mouse_hook) {
    ::UnhookWindowsHookEx(g_mouse_hook);
    g_mouse_hook = nullptr;
  }
  g_overlay_enabled = false;
  g_settings_visible = false;
  g_flutter_hwnd = nullptr;
}

void FlutterWindow::SetOverlayHitTest(bool enabled, bool is_locked,
                                      double notch_l, double notch_t,
                                      double notch_r, double notch_b,
                                      double lyrics_l, double lyrics_t,
                                      double lyrics_r, double lyrics_b,
                                      bool settings_visible,
                                      double settings_l, double settings_t,
                                      double settings_r, double settings_b) {
  overlay_hit_test_enabled_ = enabled;
  lyrics_locked_ = is_locked;
  notch_left_ = notch_l;
  notch_top_ = notch_t;
  notch_right_ = notch_r;
  notch_bottom_ = notch_b;
  lyrics_left_ = lyrics_l;
  lyrics_top_ = lyrics_t;
  lyrics_right_ = lyrics_r;
  lyrics_bottom_ = lyrics_b;
  settings_visible_ = settings_visible;
  settings_left_ = settings_l;
  settings_top_ = settings_t;
  settings_right_ = settings_r;
  settings_bottom_ = settings_b;

  SyncOverlayBounds();
}

void FlutterWindow::UpdateSettingsRect(double settings_l, double settings_t,
                                       double settings_r, double settings_b,
                                       bool visible) {
  settings_left_ = settings_l;
  settings_top_ = settings_t;
  settings_right_ = settings_r;
  settings_bottom_ = settings_b;
  settings_visible_ = visible;

  if (overlay_hit_test_enabled_) {
    SyncOverlayBounds();
  }
}

void FlutterWindow::UpdateLyricsRect(double lyrics_l, double lyrics_t,
                                     double lyrics_r, double lyrics_b,
                                     bool is_locked) {
  lyrics_left_ = lyrics_l;
  lyrics_top_ = lyrics_t;
  lyrics_right_ = lyrics_r;
  lyrics_bottom_ = lyrics_b;
  lyrics_locked_ = is_locked;

  if (overlay_hit_test_enabled_) {
    SyncOverlayBounds();
  }
}

void FlutterWindow::SyncOverlayBounds() {
  HWND hwnd = GetHandle();
  if (!hwnd) return;

  g_flutter_hwnd = hwnd;
  g_overlay_enabled = overlay_hit_test_enabled_;
  g_lyrics_locked = lyrics_locked_;

  // Ensure window region clipping is cleared so Flutter can render both notch and lyrics
  ::SetWindowRgn(hwnd, nullptr, TRUE);

  if (!overlay_hit_test_enabled_) {
    if (g_mouse_hook) {
      ::UnhookWindowsHookEx(g_mouse_hook);
      g_mouse_hook = nullptr;
    }
    LONG_PTR ex_style = ::GetWindowLongPtr(hwnd, GWL_EXSTYLE);
    if (ex_style & WS_EX_TRANSPARENT) {
      ::SetWindowLongPtr(hwnd, GWL_EXSTYLE, ex_style & ~WS_EX_TRANSPARENT);
      ::SetWindowPos(hwnd, nullptr, 0, 0, 0, 0,
                     SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_FRAMECHANGED | SWP_NOACTIVATE);
    }
    return;
  }

  UINT dpi = ::GetDpiForWindow(hwnd);
  double scale = (dpi > 0) ? (static_cast<double>(dpi) / 96.0) : 1.0;

  g_notch_left = static_cast<int>(std::floor(notch_left_ * scale));
  g_notch_top = static_cast<int>(std::floor(notch_top_ * scale));
  g_notch_right = static_cast<int>(std::ceil(notch_right_ * scale));
  g_notch_bottom = static_cast<int>(std::ceil(notch_bottom_ * scale));

  g_lyrics_left = static_cast<int>(std::floor(lyrics_left_ * scale));
  g_lyrics_top = static_cast<int>(std::floor(lyrics_top_ * scale));
  g_lyrics_right = static_cast<int>(std::ceil(lyrics_right_ * scale));
  g_lyrics_bottom = static_cast<int>(std::ceil(lyrics_bottom_ * scale));

  g_settings_visible = settings_visible_;
  g_settings_left = static_cast<int>(std::floor(settings_left_ * scale));
  g_settings_top = static_cast<int>(std::floor(settings_top_ * scale));
  g_settings_right = static_cast<int>(std::ceil(settings_right_ * scale));
  g_settings_bottom = static_cast<int>(std::ceil(settings_bottom_ * scale));

  LONG_PTR ex_style = ::GetWindowLongPtr(hwnd, GWL_EXSTYLE);
  if (!(ex_style & WS_EX_LAYERED)) {
    ::SetWindowLongPtr(hwnd, GWL_EXSTYLE, ex_style | WS_EX_LAYERED);
  }

  if (!g_mouse_hook) {
    g_mouse_hook = ::SetWindowsHookEx(WH_MOUSE_LL, LowLevelMouseProc,
                                      ::GetModuleHandle(nullptr), 0);
  }

  UpdateClickThroughState();
}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  const HWND hwnd = GetHandle();
  const wchar_t* cmd = ::GetCommandLineW();
  bool is_multi_instance = (cmd && (wcsstr(cmd, L"--multi-instance") != nullptr));
  if (!is_multi_instance) {
    // The notch is an overlay, not an application window: keep it out of
    // Alt+Tab and never let a click activate it (which would steal keyboard
    // focus from whatever the user is working in).
    const LONG_PTR ex_style = ::GetWindowLongPtr(hwnd, GWL_EXSTYLE);
    ::SetWindowLongPtr(hwnd, GWL_EXSTYLE,
                       ex_style | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE);
  }

  RECT frame = GetClientArea();

  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  MediaManager::RegisterWithMessenger(flutter_controller_->engine()->messenger(), GetHandle());
  notchnook::AudioCaptureManager::RegisterWithMessenger(flutter_controller_->engine()->messenger(), GetHandle());

  auto messenger = flutter_controller_->engine()->messenger();
  overlay_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          messenger, "notchnook/overlay",
          &flutter::StandardMethodCodec::GetInstance());

  overlay_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        if (call.method_name() == "watchClipboard") {
          const auto* enabled = call.arguments() ? std::get_if<bool>(call.arguments()) : nullptr;
          if (enabled && *enabled) {
            result->Success(flutter::EncodableValue(AddClipboardFormatListener(GetHandle()) != FALSE));
          } else {
            RemoveClipboardFormatListener(GetHandle());
            result->Success(flutter::EncodableValue(false));
          }
          return;
        }
        if (call.method_name() == "readClip") {
          result->Success(history::Read(GetHandle()));
          return;
        }
        if (call.method_name() == "copyImage") {
          const auto* data = call.arguments() ? std::get_if<std::vector<uint8_t>>(call.arguments()) : nullptr;
          result->Success(flutter::EncodableValue(data && history::CopyImage(GetHandle(),*data)));
          return;
        }
        if (call.method_name() == "volumeUp" || call.method_name() == "volumeDown") {
          const int command = call.method_name() == "volumeUp"
              ? APPCOMMAND_VOLUME_UP : APPCOMMAND_VOLUME_DOWN;
          ::DefWindowProcW(GetHandle(), WM_APPCOMMAND,
                           reinterpret_cast<WPARAM>(GetHandle()), MAKELPARAM(0, command));
          result->Success();
          return;
        }
        if (call.method_name() == "timerSound") {
          ::MessageBeep(MB_ICONINFORMATION);
          result->Success();
          return;
        }
        if (call.method_name() == "dragCopy") {
          const auto* path = call.arguments() ?
              std::get_if<std::string>(call.arguments()) : nullptr;
          result->Success(flutter::EncodableValue(path && shelf::DragCopy(GetHandle(), *path)));
          return;
        }
        if (call.method_name() == "editText") {
          ::SetForegroundWindow(GetHandle());
          ::SetFocus(flutter_controller_->view()->GetNativeWindow());
          result->Success();
          return;
        }
        if (call.method_name() == "setOverlayHitTest") {
          const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
          if (args) {
            auto get_double = [args](const std::string& key, double def = 0.0) -> double {
              auto it = args->find(flutter::EncodableValue(key));
              if (it != args->end()) {
                if (std::holds_alternative<double>(it->second)) {
                  return std::get<double>(it->second);
                } else if (std::holds_alternative<int32_t>(it->second)) {
                  return static_cast<double>(std::get<int32_t>(it->second));
                } else if (std::holds_alternative<int64_t>(it->second)) {
                  return static_cast<double>(std::get<int64_t>(it->second));
                }
              }
              return def;
            };
            auto get_bool = [args](const std::string& key, bool def = false) -> bool {
              auto it = args->find(flutter::EncodableValue(key));
              if (it != args->end() && std::holds_alternative<bool>(it->second)) {
                return std::get<bool>(it->second);
              }
              return def;
            };

            bool enabled = get_bool("enabled");
            bool is_locked = get_bool("isLocked", true);
            double nl = get_double("notchLeft");
            double nt = get_double("notchTop");
            double nr = get_double("notchRight");
            double nb = get_double("notchBottom");
            double ll = get_double("lyricsLeft");
            double lt = get_double("lyricsTop");
            double lr = get_double("lyricsRight");
            double lb = get_double("lyricsBottom");
            bool settings_visible = get_bool("settingsVisible", false);
            double sl = get_double("settingsLeft");
            double st = get_double("settingsTop");
            double sr = get_double("settingsRight");
            double sb = get_double("settingsBottom");

            SetOverlayHitTest(enabled, is_locked, nl, nt, nr, nb, ll, lt, lr, lb,
                              settings_visible, sl, st, sr, sb);
          }
          result->Success();
        } else if (call.method_name() == "updateSettingsRect") {
          const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
          if (args) {
            auto get_double = [args](const std::string& key, double def = 0.0) -> double {
              auto it = args->find(flutter::EncodableValue(key));
              if (it != args->end()) {
                if (std::holds_alternative<double>(it->second)) {
                  return std::get<double>(it->second);
                } else if (std::holds_alternative<int32_t>(it->second)) {
                  return static_cast<double>(std::get<int32_t>(it->second));
                } else if (std::holds_alternative<int64_t>(it->second)) {
                  return static_cast<double>(std::get<int64_t>(it->second));
                }
              }
              return def;
            };
            auto get_bool = [args](const std::string& key, bool def = true) -> bool {
              auto it = args->find(flutter::EncodableValue(key));
              if (it != args->end() && std::holds_alternative<bool>(it->second)) {
                return std::get<bool>(it->second);
              }
              return def;
            };
            bool visible = get_bool("settingsVisible", true);
            double sl = get_double("settingsLeft");
            double st = get_double("settingsTop");
            double sr = get_double("settingsRight");
            double sb = get_double("settingsBottom");
            UpdateSettingsRect(sl, st, sr, sb, visible);
          }
          result->Success();
        } else if (call.method_name() == "updateLyricsRect") {
          const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
          if (args) {
            auto get_double = [args](const std::string& key, double def = 0.0) -> double {
              auto it = args->find(flutter::EncodableValue(key));
              if (it != args->end()) {
                if (std::holds_alternative<double>(it->second)) {
                  return std::get<double>(it->second);
                } else if (std::holds_alternative<int32_t>(it->second)) {
                  return static_cast<double>(std::get<int32_t>(it->second));
                } else if (std::holds_alternative<int64_t>(it->second)) {
                  return static_cast<double>(std::get<int64_t>(it->second));
                }
              }
              return def;
            };
            auto get_bool = [args](const std::string& key, bool def = true) -> bool {
              auto it = args->find(flutter::EncodableValue(key));
              if (it != args->end() && std::holds_alternative<bool>(it->second)) {
                return std::get<bool>(it->second);
              }
              return def;
            };
            bool is_locked = get_bool("isLocked", true);
            double ll = get_double("lyricsLeft");
            double lt = get_double("lyricsTop");
            double lr = get_double("lyricsRight");
            double lb = get_double("lyricsBottom");
            UpdateLyricsRect(ll, lt, lr, lb, is_locked);
          }
          result->Success();
        } else {
          result->NotImplemented();
        }
      });

  DragAcceptFiles(GetHandle(), TRUE);
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    // Hidden on startup so window_manager can configure size, position, and transparency
    // before making the window visible.
  });

  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  RemoveClipboardFormatListener(GetHandle());
  MediaManager::Shutdown();
  notchnook::AudioCaptureManager::Shutdown();

  if (g_mouse_hook) {
    ::UnhookWindowsHookEx(g_mouse_hook);
    g_mouse_hook = nullptr;
  }
  g_overlay_enabled = false;
  g_settings_visible = false;
  g_flutter_hwnd = nullptr;

  if (overlay_channel_) {
    overlay_channel_->SetMethodCallHandler(nullptr);
    overlay_channel_ = nullptr;
  }

  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (message == WM_CLIPBOARDUPDATE && overlay_channel_ && GetClipboardOwner() != hwnd) {
    overlay_channel_->InvokeMethod("clipboardChanged", nullptr);
    return 0;
  }
  if (message == WM_DROPFILES) {
    auto files = shelf::ReadDrop(reinterpret_cast<HDROP>(wparam));
    if (overlay_channel_ && !files.empty()) {
      overlay_channel_->InvokeMethod("filesDropped",
          std::make_unique<flutter::EncodableValue>(std::move(files)));
    }
    return 0;
  }
  if (message == WM_SIZE && overlay_hit_test_enabled_) {
    LRESULT result = Win32Window::MessageHandler(hwnd, message, wparam, lparam);
    SyncOverlayBounds();
    return result;
  }

  if (message == WM_DPICHANGED && overlay_hit_test_enabled_) {
    LRESULT result = Win32Window::MessageHandler(hwnd, message, wparam, lparam);
    SyncOverlayBounds();
    return result;
  }

  if (message == WM_NCHITTEST && overlay_hit_test_enabled_) {
    POINT pt = { GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam) };
    ::ScreenToClient(hwnd, &pt);

    UINT dpi = ::GetDpiForWindow(hwnd);
    double scale = (dpi > 0) ? (static_cast<double>(dpi) / 96.0) : 1.0;
    double lx = pt.x / scale;
    double ly = pt.y / scale;

    bool inside_notch = (lx >= notch_left_ && lx <= notch_right_ &&
                         ly >= notch_top_ && ly <= notch_bottom_);
    bool inside_lyrics = (lx >= lyrics_left_ && lx <= lyrics_right_ &&
                          ly >= lyrics_top_ && ly <= lyrics_bottom_);

    if (inside_notch || inside_lyrics) {
      return HTCLIENT;
    }
    return HTTRANSPARENT;
  }

  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      if (flutter_controller_) {
        flutter_controller_->engine()->ReloadSystemFonts();
      }
      break;
    case WM_MOUSEACTIVATE:
      // Clicks are delivered to the notch without activating it.
      return MA_NOACTIVATE;
    case kMediaUpdateMessage:
      MediaManager::OnMediaUpdate();
      return 0;
    case kAudioVisualizerUpdateMessage:
      notchnook::AudioCaptureManager::OnAudioVisualizerUpdate();
      return 0;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
