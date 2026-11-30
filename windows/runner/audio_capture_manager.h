#pragma once

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/event_channel.h>
#include <windows.h>
#include <memory>

constexpr UINT kAudioVisualizerUpdateMessage = WM_USER + 202;

namespace notchnook {

class AudioCaptureManager {
 public:
  static void RegisterWithMessenger(flutter::BinaryMessenger* messenger,
                                    HWND window_handle);
  static void OnAudioVisualizerUpdate();
  static void Shutdown();
};

}  // namespace notchnook
