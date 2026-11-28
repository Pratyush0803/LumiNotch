#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <memory>

#include "win32_window.h"

// A window that hosts a Flutter view and handles overlay hit testing.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

  void SetOverlayHitTest(bool enabled, bool is_locked,
                         double notch_l, double notch_t, double notch_r, double notch_b,
                         double lyrics_l, double lyrics_t, double lyrics_r, double lyrics_b,
                         bool settings_visible = false,
                         double settings_l = 0.0, double settings_t = 0.0,
                         double settings_r = 0.0, double settings_b = 0.0);
  void UpdateLyricsRect(double lyrics_l, double lyrics_t, double lyrics_r, double lyrics_b, bool is_locked);
  void UpdateSettingsRect(double settings_l, double settings_t, double settings_r, double settings_b, bool visible = true);

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // Method channel for overlay hit-test communication.
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> overlay_channel_;

  void SyncOverlayBounds();

  bool overlay_hit_test_enabled_ = false;
  bool lyrics_locked_ = true;
  double notch_left_ = 0.0;
  double notch_top_ = 0.0;
  double notch_right_ = 0.0;
  double notch_bottom_ = 0.0;

  double lyrics_left_ = 0.0;
  double lyrics_top_ = 0.0;
  double lyrics_right_ = 0.0;
  double lyrics_bottom_ = 0.0;

  bool settings_visible_ = false;
  double settings_left_ = 0.0;
  double settings_top_ = 0.0;
  double settings_right_ = 0.0;
  double settings_bottom_ = 0.0;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
