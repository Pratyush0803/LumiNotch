#include "media_manager.h"

#include <windows.h>
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Media.Control.h>
#include <winrt/Windows.Storage.Streams.h>

#include <flutter/event_channel.h>
#include <flutter/event_stream_handler_functions.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <algorithm>
#include <atomic>
#include <chrono>
#include <condition_variable>
#include <cstdint>
#include <deque>
#include <memory>
#include <mutex>
#include <optional>
#include <string>
#include <thread>
#include <variant>
#include <vector>

namespace {

namespace wmc = winrt::Windows::Media::Control;
using namespace std::chrono_literals;

constexpr std::chrono::milliseconds kAsyncTimeout = 4000ms;
constexpr int kMaxArtworkAttempts = 6;
constexpr uint64_t kMaxArtworkBytes = 15ull * 1024ull * 1024ull;

void LogError(const wchar_t* where, const winrt::hresult_error& error) {
  std::wstring message = L"[media] ";
  message += where;
  message += L": ";
  message += error.message().c_str();
  message += L"\n";
  ::OutputDebugStringW(message.c_str());
}

// Waits for a WinRT async operation, but never forever. A misbehaving media
// app can leave TryGetMediaPropertiesAsync pending; without a timeout the
// worker would hang and the UI would stop updating.
template <typename Async>
auto AwaitWithTimeout(Async const& operation, std::chrono::milliseconds timeout)
    -> std::optional<decltype(operation.GetResults())> {
  if (operation.wait_for(timeout) !=
      winrt::Windows::Foundation::AsyncStatus::Completed) {
    operation.Cancel();
    return std::nullopt;
  }
  return operation.GetResults();
}

uint64_t HashBytes(const std::vector<uint8_t>& bytes) {
  uint64_t hash = 1469598103934665603ull;  // FNV-1a 64
  for (uint8_t b : bytes) {
    hash ^= b;
    hash *= 1099511628211ull;
  }
  return hash == 0 ? 1 : hash;  // 0 is reserved for "no artwork"
}

enum class CommandType { kPlay, kPause, kToggle, kNext, kPrevious, kSeek };

struct Command {
  CommandType type;
  int64_t seek_ms;
};

// Shared between the worker, WinRT event handlers (which run on arbitrary
// threads) and the platform thread. Handlers capture a shared_ptr to this and
// never touch the manager itself, so a late event can't use freed memory.
struct Signal {
  std::mutex mutex;
  std::condition_variable cv;
  bool refresh = true;
  bool session_changed = true;
  bool shutdown = false;
  std::deque<Command> commands;

  void RequestRefresh() {
    {
      std::lock_guard<std::mutex> lock(mutex);
      refresh = true;
    }
    cv.notify_one();
  }

  void RequestSessionChange() {
    {
      std::lock_guard<std::mutex> lock(mutex);
      session_changed = true;
      refresh = true;
    }
    cv.notify_one();
  }

  void Push(const Command& command) {
    {
      std::lock_guard<std::mutex> lock(mutex);
      commands.push_back(command);
    }
    cv.notify_one();
  }

  void RequestShutdown() {
    {
      std::lock_guard<std::mutex> lock(mutex);
      shutdown = true;
    }
    cv.notify_all();
  }
};

bool ReadSeekPosition(const flutter::EncodableValue* arguments, int64_t* out) {
  if (!arguments) return false;
  const auto* map = std::get_if<flutter::EncodableMap>(arguments);
  if (!map) return false;
  auto it = map->find(flutter::EncodableValue("positionMs"));
  if (it == map->end()) return false;
  if (const auto* v32 = std::get_if<int32_t>(&it->second)) {
    *out = *v32;
  } else if (const auto* v64 = std::get_if<int64_t>(&it->second)) {
    *out = *v64;
  } else {
    return false;
  }
  if (*out < 0) *out = 0;
  return true;
}

class MediaManagerImpl {
 public:
  MediaManagerImpl(flutter::BinaryMessenger* messenger, HWND window_handle)
      : window_handle_(window_handle), signal_(std::make_shared<Signal>()) {
    SetupDefaultState();
    SetupChannels(messenger);
    worker_ = std::thread([this]() { WorkerMain(); });
  }

  ~MediaManagerImpl() { StopWorker(); }

  // Platform thread, while the engine (and so the messenger) is still alive.
  void Shutdown() {
    if (shut_down_) return;
    shut_down_ = true;

    window_handle_.store(nullptr);
    if (method_channel_) method_channel_->SetMethodCallHandler(nullptr);
    if (event_channel_) event_channel_->SetStreamHandler(nullptr);
    event_sink_.reset();

    StopWorker();
  }

  // Platform thread (via WM_USER+201 or the stream handler).
  void DispatchLatestStateToFlutter() {
    if (!event_sink_) return;
    event_sink_->Success(flutter::EncodableValue(BuildPayload(false)));
  }

  void ClearUpdatePosted() { update_posted_.store(false); }

 private:
  // ---- setup (platform thread) --------------------------------------------

  void SetupDefaultState() {
    std::lock_guard<std::mutex> lock(state_mutex_);
    latest_state_ = BuildStateMap(false, false, "", "", "", 0, 0, "");
  }

  static flutter::EncodableMap BuildStateMap(bool has_media, bool is_playing,
                                             const std::string& title,
                                             const std::string& artist,
                                             const std::string& album,
                                             int64_t duration_ms,
                                             int64_t position_ms,
                                             const std::string& source_app) {
    flutter::EncodableMap map;
    map[flutter::EncodableValue("hasMedia")] = flutter::EncodableValue(has_media);
    map[flutter::EncodableValue("isPlaying")] =
        flutter::EncodableValue(is_playing);
    map[flutter::EncodableValue("title")] = flutter::EncodableValue(title);
    map[flutter::EncodableValue("artist")] = flutter::EncodableValue(artist);
    map[flutter::EncodableValue("album")] = flutter::EncodableValue(album);
    map[flutter::EncodableValue("durationMs")] =
        flutter::EncodableValue(duration_ms);
    map[flutter::EncodableValue("positionMs")] =
        flutter::EncodableValue(position_ms);
    map[flutter::EncodableValue("sourceApp")] =
        flutter::EncodableValue(source_app);
    return map;
  }

  void SetupChannels(flutter::BinaryMessenger* messenger) {
    method_channel_ =
        std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
            messenger, "com.notchnook/media",
            &flutter::StandardMethodCodec::GetInstance());

    method_channel_->SetMethodCallHandler(
        [this](const flutter::MethodCall<flutter::EncodableValue>& call,
               std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                   result) { HandleMethodCall(call, std::move(result)); });

    event_channel_ =
        std::make_unique<flutter::EventChannel<flutter::EncodableValue>>(
            messenger, "com.notchnook/media_events",
            &flutter::StandardMethodCodec::GetInstance());

    auto handler = std::make_unique<
        flutter::StreamHandlerFunctions<flutter::EncodableValue>>(
        [this](const flutter::EncodableValue*,
               std::unique_ptr<flutter::EventSink<flutter::EncodableValue>>&&
                   events)
            -> std::unique_ptr<
                flutter::StreamHandlerError<flutter::EncodableValue>> {
          event_sink_ = std::move(events);
          {
            // A (re)subscribing listener has no artwork yet: resend it.
            std::lock_guard<std::mutex> lock(state_mutex_);
            artwork_sent_hash_ = 0;
          }
          DispatchLatestStateToFlutter();
          signal_->RequestRefresh();
          return nullptr;
        },
        [this](const flutter::EncodableValue*)
            -> std::unique_ptr<
                flutter::StreamHandlerError<flutter::EncodableValue>> {
          event_sink_ = nullptr;
          return nullptr;
        });

    event_channel_->SetStreamHandler(std::move(handler));
  }

  // ---- payloads (platform thread) -------------------------------------------

  // Artwork bytes are attached only when they changed since the last send (or
  // when explicitly requested). Position-only updates stay a few hundred bytes.
  flutter::EncodableMap BuildPayload(bool force_artwork) {
    std::lock_guard<std::mutex> lock(state_mutex_);
    flutter::EncodableMap payload = latest_state_;
    payload[flutter::EncodableValue("artworkHash")] =
        flutter::EncodableValue(static_cast<int64_t>(artwork_hash_));
    if (artwork_hash_ != 0 &&
        (force_artwork || artwork_hash_ != artwork_sent_hash_)) {
      payload[flutter::EncodableValue("artworkBytes")] =
          flutter::EncodableValue(artwork_);
      artwork_sent_hash_ = artwork_hash_;
    }
    return payload;
  }

  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
    const std::string& method = call.method_name();

    if (method == "getMediaState") {
      result->Success(flutter::EncodableValue(BuildPayload(true)));
      return;
    }

    Command command{CommandType::kPlay, 0};
    if (method == "play") {
      command.type = CommandType::kPlay;
    } else if (method == "pause") {
      command.type = CommandType::kPause;
    } else if (method == "togglePlayPause") {
      command.type = CommandType::kToggle;
    } else if (method == "next") {
      command.type = CommandType::kNext;
    } else if (method == "previous") {
      command.type = CommandType::kPrevious;
    } else if (method == "seek") {
      int64_t position_ms = 0;
      if (!ReadSeekPosition(call.arguments(), &position_ms)) {
        result->Error("bad_args", "seek requires an integer 'positionMs'");
        return;
      }
      command.type = CommandType::kSeek;
      command.seek_ms = position_ms;
    } else {
      result->NotImplemented();
      return;
    }

    if (!has_session_.load()) {
      result->Error("no_session", "No active media session");
      return;
    }

    signal_->Push(command);
    result->Success(flutter::EncodableValue(true));
  }

  void PostUpdateMessage() {
    HWND hwnd = window_handle_.load();
    if (!hwnd) return;
    // Coalesce: at most one pending message, however many refreshes finish.
    if (update_posted_.exchange(true)) return;
    if (!::PostMessage(hwnd, kMediaUpdateMessage, 0, 0)) {
      update_posted_.store(false);
    }
  }

  void StopWorker() {
    signal_->RequestShutdown();
    if (worker_.joinable()) worker_.join();
  }

  // ---- worker thread --------------------------------------------------------
  // Everything below runs on worker_ only (except where noted).

  void WorkerMain() {
    try {
      winrt::init_apartment(winrt::apartment_type::multi_threaded);
    } catch (const winrt::hresult_error& e) {
      LogError(L"init_apartment", e);
      return;
    }

    const std::shared_ptr<Signal> signal = signal_;
    wmc::GlobalSystemMediaTransportControlsSessionManager manager{nullptr};
    winrt::event_token manager_token{};

    while (true) {
      // (Re)acquire the session manager; retry every 5s if that fails.
      if (!manager) {
        try {
          auto request =
              wmc::GlobalSystemMediaTransportControlsSessionManager::
                  RequestAsync();
          auto acquired = AwaitWithTimeout(request, 10000ms);
          if (acquired) manager = *acquired;
          if (manager) {
            manager_token = manager.CurrentSessionChanged(
                [signal](auto const&, auto const&) {
                  signal->RequestSessionChange();
                });
          }
        } catch (const winrt::hresult_error& e) {
          LogError(L"session manager", e);
          manager = nullptr;
        }

        if (!manager) {
          std::unique_lock<std::mutex> lock(signal->mutex);
          signal->cv.wait_for(lock, 5s, [&signal]() { return signal->shutdown; });
          if (signal->shutdown) break;
          continue;
        }
      }

      std::deque<Command> commands;
      bool refresh = false;
      bool session_changed = false;
      {
        std::unique_lock<std::mutex> lock(signal->mutex);
        signal->cv.wait(lock, [&signal]() {
          return signal->shutdown || signal->refresh ||
                 signal->session_changed || !signal->commands.empty();
        });
        if (signal->shutdown) break;

        commands.swap(signal->commands);
        refresh = signal->refresh;
        session_changed = signal->session_changed;
        // Cleared *before* doing the work: an event arriving while we refresh
        // sets the flag again and triggers another pass (no lost wake-ups).
        signal->refresh = false;
        signal->session_changed = false;
      }

      try {
        if (session_changed) {
          ResubscribeSession(manager, signal);
          refresh = true;
        }
        for (const Command& command : commands) {
          ExecuteCommand(command);
          refresh = true;
        }
        if (refresh) RefreshOnce();
      } catch (const winrt::hresult_error& e) {
        LogError(L"worker loop", e);
      } catch (const std::exception&) {
        ::OutputDebugStringW(L"[media] worker loop: std::exception\n");
      }
    }

    // Orderly teardown on the thread that created the subscriptions.
    UnsubscribeSession();
    try {
      if (manager && manager_token.value != 0) {
        manager.CurrentSessionChanged(manager_token);
      }
    } catch (const winrt::hresult_error& e) {
      LogError(L"unsubscribe manager", e);
    }
  }

  void ResubscribeSession(
      const wmc::GlobalSystemMediaTransportControlsSessionManager& manager,
      const std::shared_ptr<Signal>& signal) {
    UnsubscribeSession();

    try {
      session_ = manager.GetCurrentSession();
    } catch (const winrt::hresult_error& e) {
      LogError(L"GetCurrentSession", e);
      session_ = nullptr;
    }

    has_session_.store(static_cast<bool>(session_));
    if (!session_) return;

    try {
      props_token_ = session_.MediaPropertiesChanged(
          [this, signal](auto const&, auto const&) {
            artwork_attempts_ = 0;
            signal->RequestRefresh();
          });
      playback_token_ = session_.PlaybackInfoChanged(
          [signal](auto const&, auto const&) { signal->RequestRefresh(); });
      timeline_token_ = session_.TimelinePropertiesChanged(
          [signal](auto const&, auto const&) { signal->RequestRefresh(); });
    } catch (const winrt::hresult_error& e) {
      LogError(L"subscribe session", e);
    }
  }

  void UnsubscribeSession() {
    if (session_) {
      try {
        if (props_token_.value != 0) {
          session_.MediaPropertiesChanged(props_token_);
        }
        if (playback_token_.value != 0) {
          session_.PlaybackInfoChanged(playback_token_);
        }
        if (timeline_token_.value != 0) {
          session_.TimelinePropertiesChanged(timeline_token_);
        }
      } catch (const winrt::hresult_error& e) {
        LogError(L"unsubscribe session", e);
      }
    }
    props_token_ = {};
    playback_token_ = {};
    timeline_token_ = {};
    session_ = nullptr;
    has_session_.store(false);
  }

  void ExecuteCommand(const Command& command) {
    if (!session_) return;
    try {
      switch (command.type) {
        case CommandType::kPlay:
          (void)AwaitWithTimeout(session_.TryPlayAsync(), kAsyncTimeout);
          break;
        case CommandType::kPause:
          (void)AwaitWithTimeout(session_.TryPauseAsync(), kAsyncTimeout);
          break;
        case CommandType::kToggle: {
          bool toggled = false;
          try {
            auto res = AwaitWithTimeout(session_.TryTogglePlayPauseAsync(), kAsyncTimeout);
            toggled = (res && *res);
          } catch (...) {}
          if (!toggled) {
            // Fallback for players (Chrome/Edge/Spotify) that do not support toggle directly
            try {
              auto playback = session_.GetPlaybackInfo();
              if (playback) {
                if (playback.PlaybackStatus() ==
                    wmc::GlobalSystemMediaTransportControlsSessionPlaybackStatus::Playing) {
                  (void)AwaitWithTimeout(session_.TryPauseAsync(), kAsyncTimeout);
                } else {
                  (void)AwaitWithTimeout(session_.TryPlayAsync(), kAsyncTimeout);
                }
              }
            } catch (const winrt::hresult_error& e) {
              LogError(L"toggle fallback", e);
            }
          }
          break;
        }
        case CommandType::kNext:
          (void)AwaitWithTimeout(session_.TrySkipNextAsync(), kAsyncTimeout);
          break;
        case CommandType::kPrevious:
          (void)AwaitWithTimeout(session_.TrySkipPreviousAsync(), kAsyncTimeout);
          break;
        case CommandType::kSeek:
          // Windows expects 100ns ticks.
          (void)AwaitWithTimeout(
              session_.TryChangePlaybackPositionAsync(command.seek_ms * 10000),
              kAsyncTimeout);
          break;
      }
      if (signal_) {
        signal_->RequestRefresh();
      }
    } catch (const winrt::hresult_error& e) {
      LogError(L"command", e);
    }
  }

  void SetArtwork(std::vector<uint8_t> bytes) {
    std::lock_guard<std::mutex> lock(state_mutex_);
    artwork_ = std::move(bytes);
    artwork_hash_ = artwork_.empty() ? 0 : HashBytes(artwork_);
  }

  bool HasArtwork() {
    std::lock_guard<std::mutex> lock(state_mutex_);
    return !artwork_.empty();
  }

  size_t ArtworkSize() {
    std::lock_guard<std::mutex> lock(state_mutex_);
    return artwork_.size();
  }

  std::vector<uint8_t> ReadThumbnail(
      const wmc::GlobalSystemMediaTransportControlsSessionMediaProperties&
          props) {
    std::vector<uint8_t> bytes;
    try {
      auto thumbnail = props.Thumbnail();
      if (!thumbnail) return bytes;

      auto stream_result =
          AwaitWithTimeout(thumbnail.OpenReadAsync(), kAsyncTimeout);
      if (!stream_result) return bytes;
      auto stream = *stream_result;

      const uint64_t size = stream.Size();
      if (size == 0 || size > kMaxArtworkBytes) return bytes;

      winrt::Windows::Storage::Streams::Buffer buffer(
          static_cast<uint32_t>(size));
      auto read_result = AwaitWithTimeout(
          stream.ReadAsync(buffer, static_cast<uint32_t>(size),
                           winrt::Windows::Storage::Streams::InputStreamOptions::
                               None),
          kAsyncTimeout);
      if (!read_result) return bytes;

      auto data_reader =
          winrt::Windows::Storage::Streams::DataReader::FromBuffer(
              *read_result);
      bytes.resize(data_reader.UnconsumedBufferLength());
      if (!bytes.empty()) data_reader.ReadBytes(bytes);
    } catch (const winrt::hresult_error& e) {
      LogError(L"thumbnail", e);
      bytes.clear();
    }
    return bytes;
  }

  void RefreshOnce() {
    if (!session_) {
      cur_title_.clear();
      cur_artist_.clear();
      cur_album_.clear();
      track_key_.clear();
      artwork_attempts_ = 0;
      SetArtwork({});

      std::lock_guard<std::mutex> lock(state_mutex_);
      latest_state_ = BuildStateMap(false, false, "", "", "", 0, 0, "");
    } else {
      std::string source_app;
      bool is_playing = false;
      int64_t position_ms = 0;
      int64_t duration_ms = 0;

      try {
        source_app = winrt::to_string(session_.SourceAppUserModelId());
      } catch (const winrt::hresult_error& e) {
        LogError(L"SourceAppUserModelId", e);
      }

      try {
        auto playback = session_.GetPlaybackInfo();
        if (playback) {
          is_playing = playback.PlaybackStatus() ==
                       wmc::GlobalSystemMediaTransportControlsSessionPlaybackStatus::
                           Playing;
        }
      } catch (const winrt::hresult_error& e) {
        LogError(L"PlaybackInfo", e);
      }

      try {
        auto timeline = session_.GetTimelineProperties();
        if (timeline) {
          const auto to_ms = [](auto duration) -> int64_t {
            return std::chrono::duration_cast<std::chrono::milliseconds>(
                       duration)
                .count();
          };
          const int64_t start_ms = to_ms(timeline.StartTime());
          const int64_t end_ms = to_ms(timeline.EndTime());
          duration_ms = std::max<int64_t>(0, end_ms - start_ms);
          position_ms = to_ms(timeline.Position());

          // Position is the value at LastUpdatedTime, not "now". Extrapolate
          // while playing so a late read or a player that updates rarely
          // doesn't report a stale position.
          if (is_playing) {
            const int64_t elapsed_ms =
                to_ms(winrt::clock::now() - timeline.LastUpdatedTime());
            if (elapsed_ms > 0 && elapsed_ms < 10 * 60 * 1000) {
              position_ms += elapsed_ms;
            }
          }
          if (duration_ms > 0 && position_ms > duration_ms) {
            position_ms = duration_ms;
          }
          if (position_ms < 0) position_ms = 0;
        }
      } catch (const winrt::hresult_error& e) {
        LogError(L"TimelineProperties", e);
      }

      try {
        auto request = session_.TryGetMediaPropertiesAsync();
        auto props_result = AwaitWithTimeout(request, kAsyncTimeout);
        if (props_result && *props_result) {
          auto props = *props_result;
          cur_title_ = winrt::to_string(props.Title());
          cur_artist_ = winrt::to_string(props.Artist());
          cur_album_ = winrt::to_string(props.AlbumTitle());

          // Artwork is read once per track (with a few retries, since some
          // players publish the thumbnail a moment after the title), not on
          // every timeline tick.
          const std::string key =
              cur_title_ + '\x1f' + cur_artist_ + '\x1f' + cur_album_;
          if (key != track_key_) {
            track_key_ = key;
            artwork_attempts_ = 0;
            SetArtwork({});
          }
          const bool is_small_artwork = HasArtwork() && ArtworkSize() <= 4096;
          if ((!HasArtwork() || is_small_artwork) && artwork_attempts_ < kMaxArtworkAttempts) {
            ++artwork_attempts_;
            std::vector<uint8_t> bytes = ReadThumbnail(props);
            if (!bytes.empty()) {
              if (!HasArtwork() || bytes.size() > ArtworkSize() || HashBytes(bytes) != artwork_hash_) {
                SetArtwork(std::move(bytes));
              }
            }
          }
        }
        // On timeout, keep the last known title/artist/album.
      } catch (const winrt::hresult_error& e) {
        LogError(L"MediaProperties", e);
      }

      flutter::EncodableMap map =
          BuildStateMap(true, is_playing, cur_title_, cur_artist_, cur_album_,
                        duration_ms, position_ms, source_app);

      std::lock_guard<std::mutex> lock(state_mutex_);
      latest_state_ = std::move(map);
    }

    PostUpdateMessage();
  }

  // ---- members --------------------------------------------------------------

  std::atomic<HWND> window_handle_;
  std::shared_ptr<Signal> signal_;
  std::thread worker_;
  bool shut_down_ = false;  // platform thread only

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      method_channel_;
  std::unique_ptr<flutter::EventChannel<flutter::EncodableValue>>
      event_channel_;
  std::unique_ptr<flutter::EventSink<flutter::EncodableValue>> event_sink_;

  // Guarded by state_mutex_.
  std::mutex state_mutex_;
  flutter::EncodableMap latest_state_;
  std::vector<uint8_t> artwork_;
  uint64_t artwork_hash_ = 0;
  uint64_t artwork_sent_hash_ = 0;

  // Worker thread only.
  wmc::GlobalSystemMediaTransportControlsSession session_{nullptr};
  winrt::event_token props_token_{};
  winrt::event_token playback_token_{};
  winrt::event_token timeline_token_{};
  std::string cur_title_;
  std::string cur_artist_;
  std::string cur_album_;
  std::string track_key_;
  int artwork_attempts_ = 0;

  std::atomic<bool> has_session_{false};
  std::atomic<bool> update_posted_{false};
};

std::unique_ptr<MediaManagerImpl> g_media_manager;

}  // namespace

void MediaManager::RegisterWithMessenger(flutter::BinaryMessenger* messenger,
                                         HWND window_handle) {
  g_media_manager.reset();
  g_media_manager =
      std::make_unique<MediaManagerImpl>(messenger, window_handle);
}

void MediaManager::OnMediaUpdate() {
  if (g_media_manager) {
    g_media_manager->ClearUpdatePosted();
    g_media_manager->DispatchLatestStateToFlutter();
  }
}

void MediaManager::Shutdown() {
  if (g_media_manager) {
    g_media_manager->Shutdown();
    g_media_manager.reset();
  }
}
