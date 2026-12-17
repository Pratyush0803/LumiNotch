#pragma once
#include <flutter/standard_method_codec.h>
#include <windows.h>
#include <shellapi.h>
#include <shlobj.h>
#include <wrl/client.h>

namespace shelf {
inline flutter::EncodableList ReadDrop(HDROP drop) {
  flutter::EncodableList files;
  const UINT count = DragQueryFileW(drop, 0xFFFFFFFF, nullptr, 0);
  for (UINT i = 0; i < count && files.size() < 50; ++i) {
    const UINT length = DragQueryFileW(drop, i, nullptr, 0);
    std::wstring path(length + 1, L'\0');
    if (!DragQueryFileW(drop, i, path.data(), length + 1)) continue;
    const int bytes = WideCharToMultiByte(CP_UTF8, 0, path.data(),
        static_cast<int>(length), nullptr, 0, nullptr, nullptr);
    if (bytes <= 0) continue;
    std::string utf8(bytes, '\0');
    WideCharToMultiByte(CP_UTF8, 0, path.data(), static_cast<int>(length),
                        utf8.data(), bytes, nullptr, nullptr);
    files.emplace_back(utf8);
  }
  DragFinish(drop);
  return files;
}

// Only offer a copy to the destination. Never execute a dropped path.
inline bool DragCopy(HWND owner, const std::string& utf8) {
  const int size = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS,
                                       utf8.c_str(), -1, nullptr, 0);
  if (size <= 1) return false;
  std::wstring path(size, L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(), -1, path.data(), size);
  Microsoft::WRL::ComPtr<IShellItem> item;
  Microsoft::WRL::ComPtr<IDataObject> data;
  if (FAILED(SHCreateItemFromParsingName(path.c_str(), nullptr,
                                          IID_PPV_ARGS(&item))) ||
      FAILED(item->BindToHandler(nullptr, BHID_DataObject, IID_PPV_ARGS(&data)))) {
    return false;
  }
  DWORD effect = 0;
  return SUCCEEDED(SHDoDragDrop(owner, data.Get(), nullptr, DROPEFFECT_COPY, &effect));
}
}  // namespace shelf
