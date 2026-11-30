#include "audio_capture_manager.h"

#include <audioclient.h>
#include <mmdeviceapi.h>
#include <windows.h>

#include <flutter/event_channel.h>
#include <flutter/event_stream_handler_functions.h>
#include <flutter/standard_method_codec.h>

#include <algorithm>
#include <atomic>
#include <chrono>
#include <cmath>
#include <complex>
#include <memory>
#include <mutex>
#include <thread>
#include <vector>

namespace notchnook {

namespace {

constexpr int kFftSize = 1024;
constexpr int kNumBands = 12;
constexpr double kPi = 3.14159265358979323846;

class AudioCaptureManagerImpl {
 public:
  AudioCaptureManagerImpl(flutter::BinaryMessenger* messenger, HWND window_handle)
      : window_handle_(window_handle) {
    SetupChannel(messenger);
    InitFftTables();
    worker_ = std::thread([this]() { WorkerMain(); });
  }

  ~AudioCaptureManagerImpl() {
    Shutdown();
  }

  void Shutdown() {
    if (shut_down_) return;
    shut_down_ = true;

    window_handle_.store(nullptr);
    if (event_channel_) {
      event_channel_->SetStreamHandler(nullptr);
    }
    {
      std::lock_guard<std::mutex> lock(sink_mutex_);
      event_sink_.reset();
    }

    if (worker_.joinable()) {
      worker_.join();
    }
  }

  void DispatchLatestStateToFlutter() {
    update_posted_.store(false);
    std::vector<double> bands;
    {
      std::lock_guard<std::mutex> lock(bands_mutex_);
      bands = latest_bands_;
    }

    std::lock_guard<std::mutex> lock(sink_mutex_);
    if (!event_sink_ || bands.empty()) return;

    flutter::EncodableList list;
    list.reserve(bands.size());
    for (double b : bands) {
      list.push_back(flutter::EncodableValue(b));
    }
    event_sink_->Success(flutter::EncodableValue(std::move(list)));
  }

  void ClearUpdatePosted() { update_posted_.store(false); }

 private:
  void SetupChannel(flutter::BinaryMessenger* messenger) {
    event_channel_ =
        std::make_unique<flutter::EventChannel<flutter::EncodableValue>>(
            messenger, "com.notchnook/audio_visualizer",
            &flutter::StandardMethodCodec::GetInstance());

    auto handler = std::make_unique<
        flutter::StreamHandlerFunctions<flutter::EncodableValue>>(
        [this](const flutter::EncodableValue* arguments,
               std::unique_ptr<flutter::EventSink<flutter::EncodableValue>>&&
                   events)
            -> std::unique_ptr<
                flutter::StreamHandlerError<flutter::EncodableValue>> {
          std::lock_guard<std::mutex> lock(sink_mutex_);
          event_sink_ = std::move(events);
          active_listeners_.store(true);
          return nullptr;
        },
        [this](const flutter::EncodableValue* arguments)
            -> std::unique_ptr<
                flutter::StreamHandlerError<flutter::EncodableValue>> {
          std::lock_guard<std::mutex> lock(sink_mutex_);
          event_sink_ = nullptr;
          active_listeners_.store(false);
          return nullptr;
        });

    event_channel_->SetStreamHandler(std::move(handler));
  }

  void InitFftTables() {
    hann_window_.resize(kFftSize);
    for (int i = 0; i < kFftSize; ++i) {
      hann_window_[i] =
          static_cast<float>(0.5 * (1.0 - std::cos(2.0 * kPi * i / (kFftSize - 1))));
    }

    bit_rev_.resize(kFftSize);
    int j = 0;
    for (int i = 0; i < kFftSize; ++i) {
      bit_rev_[i] = j;
      int bit = kFftSize >> 1;
      while (bit <= j && bit > 0) {
        j -= bit;
        bit >>= 1;
      }
      j += bit;
    }

    ring_buffer_.assign(kFftSize * 2, 0.0f);
    smoothed_bands_.assign(kNumBands, 0.0);
  }

  void PostUpdateMessage() {
    HWND hwnd = window_handle_.load();
    if (!hwnd) return;
    if (update_posted_.exchange(true)) return;
    if (!::PostMessage(hwnd, kAudioVisualizerUpdateMessage, 0, 0)) {
      update_posted_.store(false);
    }
  }

  void InPlaceFft(std::vector<std::complex<float>>& a) {
    const int n = static_cast<int>(a.size());
    for (int i = 0; i < n; ++i) {
      int rev = bit_rev_[i];
      if (i < rev) {
        std::swap(a[i], a[rev]);
      }
    }

    for (int len = 2; len <= n; len <<= 1) {
      const double ang = -2.0 * kPi / len;
      const std::complex<float> wlen(static_cast<float>(std::cos(ang)),
                                     static_cast<float>(std::sin(ang)));
      for (int i = 0; i < n; i += len) {
        std::complex<float> w(1.0f, 0.0f);
        for (int j = 0; j < len / 2; ++j) {
          const auto u = a[i + j];
          const auto v = a[i + j + len / 2] * w;
          a[i + j] = u + v;
          a[i + j + len / 2] = u - v;
          w *= wlen;
        }
      }
    }
  }

  void ProcessAudioBlock(const float* samples, size_t count, int sample_rate) {
    if (count == 0) return;

    // Push into ring buffer
    for (size_t i = 0; i < count; ++i) {
      ring_buffer_[ring_head_] = samples[i];
      ring_head_ = (ring_head_ + 1) % ring_buffer_.size();
    }

    // Prepare FFT input with Hann window
    std::vector<std::complex<float>> fft_in(kFftSize);
    size_t start = (ring_head_ + ring_buffer_.size() - kFftSize) % ring_buffer_.size();
    for (int i = 0; i < kFftSize; ++i) {
      float s = ring_buffer_[(start + i) % ring_buffer_.size()];
      fft_in[i] = std::complex<float>(s * hann_window_[i], 0.0f);
    }

    InPlaceFft(fft_in);

    // Compute bin frequencies: bin_k = k * sample_rate / kFftSize
    const float bin_width = static_cast<float>(sample_rate) / kFftSize;

    // 12 logarithmic / musical frequency bands (Hz boundaries)
    // Specifically tuned to highlight the beat (kick drum in bands 0-1)
    static const float kBandEdges[kNumBands + 1] = {
        25.0f,    // 0: Sub-bass kick (25 - 65 Hz)
        65.0f,    // 1: Bass punch (65 - 130 Hz)
        130.0f,   // 2: Upper bass (130 - 250 Hz)
        250.0f,   // 3: Low mids (250 - 480 Hz)
        480.0f,   // 4: Mids (480 - 900 Hz)
        900.0f,   // 5: Mid high (900 - 1800 Hz)
        1800.0f,  // 6: Upper mid (1800 - 3200 Hz)
        3200.0f,  // 7: High mid (3200 - 5200 Hz)
        5200.0f,  // 8: Treble (5200 - 7800 Hz)
        7800.0f,  // 9: High treble (7800 - 11000 Hz)
        11000.0f, // 10: Air (11000 - 14500 Hz)
        14500.0f, // 11: Brilliance (14500 - 18500 Hz)
        18500.0f,
    };

    // Frequency sensitivity equal loudness curve weights
    // (High frequencies have much lower electrical amplitude in audio tracks)
    static const float kBandGains[kNumBands] = {
        1.35f, 1.40f, 1.25f, 1.15f, 1.10f, 1.20f,
        1.35f, 1.55f, 1.80f, 2.20f, 2.60f, 3.20f,
    };

    std::vector<double> current_bands(kNumBands, 0.0);

    for (int b = 0; b < kNumBands; ++b) {
      float low_f = kBandEdges[b];
      float high_f = kBandEdges[b + 1];

      int start_bin = std::max(1, static_cast<int>(low_f / bin_width));
      int end_bin = std::min(kFftSize / 2 - 1, static_cast<int>(high_f / bin_width));
      if (end_bin < start_bin) end_bin = start_bin;

      float sum_mag = 0.0f;
      int count_bins = 0;
      for (int k = start_bin; k <= end_bin; ++k) {
        float mag = std::abs(fft_in[k]) / (kFftSize * 0.5f);
        sum_mag += mag;
        count_bins++;
      }

      float avg_mag = (count_bins > 0) ? (sum_mag / count_bins) : 0.0f;
      float weighted = avg_mag * kBandGains[b];

      // Logarithmic dB compression: map audio range into 0.0 to 1.0
      double val = 0.0;
      if (weighted > 0.0001f) {
        val = std::log10(1.0 + weighted * 35.0) / 1.5;
        if (val > 1.0) val = 1.0;
        if (val < 0.0) val = 0.0;
      }

      // Fast attack on beats, smooth decay release
      if (val > smoothed_bands_[b]) {
        // Attack: jump up instantly to the beat
        smoothed_bands_[b] = val * 0.85 + smoothed_bands_[b] * 0.15;
      } else {
        // Release: smooth decay falloff
        smoothed_bands_[b] = smoothed_bands_[b] * 0.86;
        if (smoothed_bands_[b] < 0.01) smoothed_bands_[b] = 0.0;
      }

      current_bands[b] = smoothed_bands_[b];
    }

    {
      std::lock_guard<std::mutex> lock(bands_mutex_);
      latest_bands_ = std::move(current_bands);
    }

    PostUpdateMessage();
  }

  void WorkerMain() {
    HRESULT hr = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
    const bool co_initialized = SUCCEEDED(hr);

    while (!shut_down_) {
      if (!active_listeners_.load()) {
        std::this_thread::sleep_for(std::chrono::milliseconds(100));
        continue;
      }

      IMMDeviceEnumerator* enumerator = nullptr;
      hr = CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL,
                            __uuidof(IMMDeviceEnumerator),
                            reinterpret_cast<void**>(&enumerator));
      if (FAILED(hr) || !enumerator) {
        std::this_thread::sleep_for(std::chrono::milliseconds(500));
        continue;
      }

      IMMDevice* device = nullptr;
      hr = enumerator->GetDefaultAudioEndpoint(eRender, eConsole, &device);
      enumerator->Release();
      if (FAILED(hr) || !device) {
        std::this_thread::sleep_for(std::chrono::milliseconds(500));
        continue;
      }

      IAudioClient* audio_client = nullptr;
      hr = device->Activate(__uuidof(IAudioClient), CLSCTX_ALL, nullptr,
                            reinterpret_cast<void**>(&audio_client));
      device->Release();
      if (FAILED(hr) || !audio_client) {
        std::this_thread::sleep_for(std::chrono::milliseconds(500));
        continue;
      }

      WAVEFORMATEX* wave_format = nullptr;
      hr = audio_client->GetMixFormat(&wave_format);
      if (FAILED(hr) || !wave_format) {
        audio_client->Release();
        std::this_thread::sleep_for(std::chrono::milliseconds(500));
        continue;
      }

      const int sample_rate = wave_format->nSamplesPerSec;
      const int channels = wave_format->nChannels;
      const bool is_float =
          (wave_format->wFormatTag == WAVE_FORMAT_IEEE_FLOAT) ||
          (wave_format->wFormatTag == WAVE_FORMAT_EXTENSIBLE &&
           reinterpret_cast<WAVEFORMATEXTENSIBLE*>(wave_format)->SubFormat ==
               KSDATAFORMAT_SUBTYPE_IEEE_FLOAT);

      // Initialize in WASAPI loopback mode
      REFERENCE_TIME buffer_duration = 1000000;  // 100 ms
      hr = audio_client->Initialize(
          AUDCLNT_SHAREMODE_SHARED,
          AUDCLNT_STREAMFLAGS_LOOPBACK,
          buffer_duration,
          0,
          wave_format,
          nullptr);

      CoTaskMemFree(wave_format);

      if (FAILED(hr)) {
        audio_client->Release();
        std::this_thread::sleep_for(std::chrono::milliseconds(500));
        continue;
      }

      IAudioCaptureClient* capture_client = nullptr;
      hr = audio_client->GetService(__uuidof(IAudioCaptureClient),
                                    reinterpret_cast<void**>(&capture_client));
      if (FAILED(hr) || !capture_client) {
        audio_client->Release();
        std::this_thread::sleep_for(std::chrono::milliseconds(500));
        continue;
      }

      audio_client->Start();

      std::vector<float> mono_samples;
      mono_samples.reserve(4096);

      // Capture loop
      while (!shut_down_ && active_listeners_.load()) {
        UINT32 packet_length = 0;
        hr = capture_client->GetNextPacketSize(&packet_length);
        if (FAILED(hr)) break;

        bool had_data = false;
        while (packet_length > 0) {
          BYTE* data = nullptr;
          UINT32 num_frames = 0;
          DWORD flags = 0;

          hr = capture_client->GetBuffer(&data, &num_frames, &flags, nullptr,
                                         nullptr);
          if (FAILED(hr)) break;

          had_data = true;
          if (flags & AUDCLNT_BUFFERFLAGS_SILENT) {
            // Silence: send zero levels
            mono_samples.assign(num_frames, 0.0f);
          } else if (data && num_frames > 0) {
            mono_samples.resize(num_frames);
            if (is_float) {
              const float* src = reinterpret_cast<const float*>(data);
              for (UINT32 i = 0; i < num_frames; ++i) {
                float sum = 0.0f;
                for (int c = 0; c < channels; ++c) {
                  sum += src[i * channels + c];
                }
                mono_samples[i] = sum / channels;
              }
            } else {
              // 16-bit integer PCM fallback
              const int16_t* src = reinterpret_cast<const int16_t*>(data);
              for (UINT32 i = 0; i < num_frames; ++i) {
                float sum = 0.0f;
                for (int c = 0; c < channels; ++c) {
                  sum += static_cast<float>(src[i * channels + c]) / 32768.0f;
                }
                mono_samples[i] = sum / channels;
              }
            }
          }

          capture_client->ReleaseBuffer(num_frames);

          if (!mono_samples.empty()) {
            ProcessAudioBlock(mono_samples.data(), mono_samples.size(),
                              sample_rate);
          }

          hr = capture_client->GetNextPacketSize(&packet_length);
          if (FAILED(hr)) break;
        }

        if (!had_data) {
          // If no new audio packets arrived this frame, smooth decay
          std::vector<float> silence(256, 0.0f);
          ProcessAudioBlock(silence.data(), silence.size(), sample_rate);
          std::this_thread::sleep_for(std::chrono::milliseconds(25));
        } else {
          // ~35-40 updates per second
          std::this_thread::sleep_for(std::chrono::milliseconds(22));
        }
      }

      audio_client->Stop();
      capture_client->Release();
      audio_client->Release();
    }

    if (co_initialized) {
      CoUninitialize();
    }
  }

  std::atomic<HWND> window_handle_{nullptr};
  std::atomic<bool> shut_down_{false};
  std::atomic<bool> active_listeners_{false};
  std::atomic<bool> update_posted_{false};

  std::unique_ptr<flutter::EventChannel<flutter::EncodableValue>> event_channel_;
  std::unique_ptr<flutter::EventSink<flutter::EncodableValue>> event_sink_;
  std::mutex sink_mutex_;

  std::thread worker_;
  std::vector<float> ring_buffer_;
  size_t ring_head_ = 0;
  std::vector<float> hann_window_;
  std::vector<int> bit_rev_;
  std::vector<double> smoothed_bands_;

  std::vector<double> latest_bands_;
  std::mutex bands_mutex_;
};

std::unique_ptr<AudioCaptureManagerImpl> g_audio_capture_manager;

}  // namespace

void AudioCaptureManager::RegisterWithMessenger(
    flutter::BinaryMessenger* messenger, HWND window_handle) {
  g_audio_capture_manager.reset();
  g_audio_capture_manager =
      std::make_unique<AudioCaptureManagerImpl>(messenger, window_handle);
}

void AudioCaptureManager::OnAudioVisualizerUpdate() {
  if (g_audio_capture_manager) {
    g_audio_capture_manager->ClearUpdatePosted();
    g_audio_capture_manager->DispatchLatestStateToFlutter();
  }
}

void AudioCaptureManager::Shutdown() {
  if (g_audio_capture_manager) {
    g_audio_capture_manager->Shutdown();
    g_audio_capture_manager.reset();
  }
}

}  // namespace notchnook
