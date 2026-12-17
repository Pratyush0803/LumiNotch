#pragma once
#include <flutter/standard_method_codec.h>
#include <windows.h>
#include <algorithm>
#include <vector>

namespace history {
constexpr size_t kMaxImage = 12 * 1024 * 1024;
class ClipboardScope {
 public:
  explicit ClipboardScope(HWND hwnd) : opened(OpenClipboard(hwnd) != FALSE) {}
  ~ClipboardScope() { if (opened) CloseClipboard(); }
  const bool opened;
};

inline bool Excluded() {
  static const UINT excluded = RegisterClipboardFormatW(L"ExcludeClipboardContentFromMonitorProcessing");
  static const UINT allowed = RegisterClipboardFormatW(L"CanIncludeInClipboardHistory");
  static const UINT private_format = RegisterClipboardFormatW(L"Clipboard Viewer Ignore");
  if (IsClipboardFormatAvailable(excluded) || IsClipboardFormatAvailable(private_format)) return true;
  if (!IsClipboardFormatAvailable(allowed)) return false;
  HANDLE handle = GetClipboardData(allowed);
  if (!handle || GlobalSize(handle) < sizeof(DWORD)) return true;
  const auto* value = static_cast<const DWORD*>(GlobalLock(handle));
  if (!value) return true;
  const bool skip = *value != 1;
  GlobalUnlock(handle);
  return skip;
}

// Copy only bounded, terminated text or uncomplicated, uncompressed DIBs.
// Never forward allocator padding or unrelated clipboard formats.
inline flutter::EncodableValue Read(HWND hwnd) {
  ClipboardScope clipboard(hwnd);
  if (!clipboard.opened || Excluded()) return {};
  if (IsClipboardFormatAvailable(CF_UNICODETEXT)) {
    HANDLE handle = GetClipboardData(CF_UNICODETEXT);
    if (!handle) return {};
    const size_t length = (std::min)(GlobalSize(handle)/sizeof(wchar_t), size_t{65537});
    const auto* data = static_cast<const wchar_t*>(GlobalLock(handle));
    if (!data) return {};
    const auto end = std::find(data, data + length, L'\0');
    std::string text;
    if (end != data + length && end != data) {
      const int count = static_cast<int>(end-data);
      const int bytes = WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, data,count,nullptr,0,nullptr,nullptr);
      if (bytes > 0) {
        text.resize(bytes);
        WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS,data,count,text.data(),bytes,nullptr,nullptr);
      }
    }
    GlobalUnlock(handle);
    return flutter::EncodableValue(text);
  }
  if (!IsClipboardFormatAvailable(CF_DIB)) return {};
  HANDLE handle = GetClipboardData(CF_DIB);
  if (!handle || GlobalSize(handle) < sizeof(BITMAPINFOHEADER)) return {};
  const auto* header = static_cast<const BITMAPINFOHEADER*>(GlobalLock(handle));
  if (!header) return {};
  std::vector<uint8_t> dib;
  if (header->biSize == sizeof(BITMAPINFOHEADER) && header->biCompression == BI_RGB &&
      header->biPlanes == 1 && header->biClrUsed == 0 &&
      (header->biBitCount == 24 || header->biBitCount == 32) &&
      header->biWidth > 0 && header->biWidth <= 8192 && header->biHeight != 0 &&
      header->biHeight >= -8192 && header->biHeight <= 8192) {
    const size_t stride = ((header->biWidth * header->biBitCount + 31) / 32) * 4;
    const size_t bytes = sizeof(BITMAPINFOHEADER) + stride * std::abs(header->biHeight);
    if (bytes <= kMaxImage && bytes <= GlobalSize(handle)) {
      auto start = reinterpret_cast<const uint8_t*>(header);
      dib.assign(start, start + bytes);
    }
  }
  GlobalUnlock(handle);
  if (dib.empty()) return {};
  return flutter::EncodableValue(std::move(dib));
}

inline bool CopyImage(HWND hwnd, const std::vector<uint8_t>& data) {
  if (data.size() <= sizeof(BITMAPINFOHEADER) || data.size() > kMaxImage) return false;
  ClipboardScope clipboard(hwnd);
  if (!clipboard.opened) return false;
  HGLOBAL block = GlobalAlloc(GMEM_MOVEABLE, data.size());
  if (!block) return false;
  void* ptr = GlobalLock(block);
  if (!ptr) { GlobalFree(block); return false; }
  memcpy(ptr, data.data(), data.size());
  GlobalUnlock(block);
  if (EmptyClipboard() && SetClipboardData(CF_DIB,block)) return true;
  GlobalFree(block);
  return false;
}
}  // namespace history
