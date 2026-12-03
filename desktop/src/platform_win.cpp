// © 2026 Byleem Codex.
// Plataforma Windows (WebView2): diálogos IFileDialog, explorador, rutas del usuario, icono.
#include <windows.h>
#include <knownfolders.h>
#include <shellapi.h>
#include <shlobj.h>
#include <string>
#include <vector>
#include "platform.hpp"

namespace studio {
namespace plat {

static std::wstring widen(const std::string& s) {
  if (s.empty()) return std::wstring();
  const int n = MultiByteToWideChar(CP_UTF8, 0, s.data(), (int)s.size(), nullptr, 0);
  std::wstring w((size_t)n, L'\0');
  MultiByteToWideChar(CP_UTF8, 0, s.data(), (int)s.size(), w.data(), n);
  return w;
}
static std::string narrow(const std::wstring& w) {
  if (w.empty()) return std::string();
  const int n = WideCharToMultiByte(CP_UTF8, 0, w.data(), (int)w.size(), nullptr, 0, nullptr, nullptr);
  std::string s((size_t)n, '\0');
  WideCharToMultiByte(CP_UTF8, 0, w.data(), (int)w.size(), s.data(), n, nullptr, nullptr);
  return s;
}

template <class T> struct ComPtr {
  T* p = nullptr;
  ~ComPtr() { if (p) p->Release(); }
  T** operator&() { return &p; }
  T* operator->() { return p; }
};

static std::string show_dialog(void* window, bool save, bool folder, const std::string& title, const std::string& initial,
                               const std::string& suggested, const Filters& filters) {
  std::string result;
  const HRESULT hr0 = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
  ComPtr<IFileDialog> dlg;
  const HRESULT hr = save ? CoCreateInstance(CLSID_FileSaveDialog, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&dlg))
                          : CoCreateInstance(CLSID_FileOpenDialog, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&dlg));
  if (SUCCEEDED(hr)) {
    DWORD opts = 0;
    dlg->GetOptions(&opts);
    opts |= FOS_FORCEFILESYSTEM | FOS_PATHMUSTEXIST;
    if (folder) opts |= FOS_PICKFOLDERS;
    if (save) opts |= FOS_OVERWRITEPROMPT;
    dlg->SetOptions(opts);
    const std::wstring wt = widen(title);
    if (!wt.empty()) dlg->SetTitle(wt.c_str());
    if (!suggested.empty()) dlg->SetFileName(widen(suggested).c_str());
    if (!initial.empty()) {
      ComPtr<IShellItem> si;
      if (SUCCEEDED(SHCreateItemFromParsingName(widen(initial).c_str(), nullptr, IID_PPV_ARGS(&si)))) dlg->SetFolder(si.p);
    }
    std::vector<std::wstring> names, specs;
    std::vector<COMDLG_FILTERSPEC> fs;
    for (const auto& f : filters) { names.push_back(widen(f.first)); specs.push_back(widen(f.second)); }
    for (size_t i = 0; i < names.size(); i++) fs.push_back({names[i].c_str(), specs[i].c_str()});
    if (!fs.empty()) { dlg->SetFileTypes((UINT)fs.size(), fs.data()); dlg->SetFileTypeIndex(1); }
    if (SUCCEEDED(dlg->Show(static_cast<HWND>(window)))) {
      ComPtr<IShellItem> item;
      if (SUCCEEDED(dlg->GetResult(&item))) {
        PWSTR path = nullptr;
        if (SUCCEEDED(item->GetDisplayName(SIGDN_FILESYSPATH, &path)) && path) { result = narrow(path); CoTaskMemFree(path); }
      }
    }
  }
  if (SUCCEEDED(hr0)) CoUninitialize();
  return result;
}

std::string pick_folder(void* w, const std::string& title, const std::string& initial) { return show_dialog(w, false, true, title, initial, "", {}); }
std::string pick_open_file(void* w, const std::string& title, const std::string& initial, const Filters& f) { return show_dialog(w, false, false, title, initial, "", f); }
std::string pick_save_file(void* w, const std::string& title, const std::string& name, const Filters& f) { return show_dialog(w, true, false, title, "", name, f); }

bool open_folder(const std::string& path) {
  const HINSTANCE r = ShellExecuteW(nullptr, L"open", widen(path).c_str(), nullptr, nullptr, SW_SHOWNORMAL);
  return (INT_PTR)r > 32;
}

std::string exe_dir() {
  wchar_t buf[MAX_PATH * 2];
  const DWORD n = GetModuleFileNameW(nullptr, buf, (DWORD)(sizeof buf / sizeof buf[0]));
  std::wstring s(buf, n);
  const size_t k = s.find_last_of(L"\\/");
  return narrow(k == std::wstring::npos ? s : s.substr(0, k));
}
static std::string known(REFKNOWNFOLDERID id, const char* fallback) {
  PWSTR p = nullptr;
  std::string s = fallback;
  if (SUCCEEDED(SHGetKnownFolderPath(id, 0, nullptr, &p)) && p) { s = narrow(p); }
  if (p) CoTaskMemFree(p);
  return s;
}
std::string documents_dir() { return known(FOLDERID_Documents, "C:\\"); }
std::string config_dir() { return known(FOLDERID_RoamingAppData, "C:\\") + "\\Pixmotor Studio"; }
std::string platform_name() { return "Windows"; }

void init_window(void* window, const unsigned char*, size_t) {
  HWND hwnd = static_cast<HWND>(window);
  if (!hwnd) return;
  HINSTANCE inst = GetModuleHandleW(nullptr);
  HICON big = (HICON)LoadImageW(inst, MAKEINTRESOURCEW(1), IMAGE_ICON, GetSystemMetrics(SM_CXICON), GetSystemMetrics(SM_CYICON), LR_DEFAULTCOLOR);
  HICON icon_small = (HICON)LoadImageW(inst, MAKEINTRESOURCEW(1), IMAGE_ICON, GetSystemMetrics(SM_CXSMICON), GetSystemMetrics(SM_CYSMICON), LR_DEFAULTCOLOR);
  if (big) SendMessageW(hwnd, WM_SETICON, ICON_BIG, (LPARAM)big);
  if (icon_small) SendMessageW(hwnd, WM_SETICON, ICON_SMALL, (LPARAM)icon_small);
}
}  // namespace plat
}  // namespace studio
