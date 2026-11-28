#ifndef MEDIA_MANAGER_H_
#define MEDIA_MANAGER_H_

#include <flutter/binary_messenger.h>
#include <windows.h>

// Posted to the Flutter window when new media state is ready. Handled on the
// platform thread, which is the only thread allowed to talk to Flutter.
constexpr UINT kMediaUpdateMessage = WM_USER + 201;

class MediaManager {
 public:
  static void RegisterWithMessenger(flutter::BinaryMessenger* messenger,
                                    HWND window_handle);

  // Platform thread: forwards the latest state to Dart.
  static void OnMediaUpdate();

  // Platform thread, before the Flutter engine is destroyed. Unregisters the
  // channels and stops the worker thread. Safe to call more than once.
  static void Shutdown();
};

#endif  // MEDIA_MANAGER_H_
