#include "tray_icon.h"

#include <flutter/method_result_functions.h>
#include <flutter/standard_method_codec.h>
#include <shellapi.h>

#include "resource.h"

#pragma comment(lib, "shell32.lib")

namespace {

constexpr UINT kTrayMessage = WM_APP + 0x51;
constexpr UINT kQuitMessage = WM_APP + 0x52;
constexpr UINT kTrayId = 1;

constexpr UINT kMenuOpen = 1001;
constexpr UINT kMenuGenerator = 1002;
constexpr UINT kMenuQuit = 1003;

// Trieda okna z win32_window.cpp a názov okna z main.cpp ("Chameo").
constexpr wchar_t kWindowClass[] = L"FLUTTER_RUNNER_WIN32_WINDOW";
constexpr wchar_t kWindowTitle[] = L"Chameo";
constexpr wchar_t kMutexName[] = L"Local\\Chameo-SingleInstance-7c2e9a";
constexpr wchar_t kShowMessageName[] = L"Chameo.ShowWindow";

std::wstring Utf8ToWide(const std::string& text) {
  if (text.empty()) {
    return std::wstring();
  }
  const int length = static_cast<int>(text.size());
  const int size = MultiByteToWideChar(CP_UTF8, 0, text.data(), length, nullptr, 0);
  if (size <= 0) {
    return std::wstring();
  }
  std::wstring result(static_cast<size_t>(size), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, text.data(), length, result.data(), size);
  return result;
}

const flutter::EncodableValue* Find(const flutter::EncodableMap& map, const char* key) {
  const auto it = map.find(flutter::EncodableValue(std::string(key)));
  return it == map.end() ? nullptr : &it->second;
}

void ReadString(const flutter::EncodableMap& map, const char* key, std::wstring& target) {
  if (const auto* value = Find(map, key)) {
    if (const auto* text = std::get_if<std::string>(value)) {
      target = Utf8ToWide(*text);
    }
  }
}

}  // namespace

TrayIcon::TrayIcon(HWND window, flutter::BinaryMessenger* messenger) : window_(window) {
  taskbar_created_ = RegisterWindowMessageW(L"TaskbarCreated");
  show_request_ = RegisterWindowMessageW(kShowMessageName);
  icon_ = static_cast<HICON>(LoadImageW(GetModuleHandleW(nullptr), MAKEINTRESOURCEW(IDI_APP_ICON),
                                        IMAGE_ICON, GetSystemMetrics(SM_CXSMICON),
                                        GetSystemMetrics(SM_CYSMICON), LR_DEFAULTCOLOR));

  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "chameo/tray", &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        const std::string& method = call.method_name();
        const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
        if (method == "configure") {
          if (args != nullptr) {
            ReadString(*args, "tooltip", tooltip_);
            ReadString(*args, "open", label_open_);
            ReadString(*args, "generator", label_generator_);
            ReadString(*args, "quit", label_quit_);
            ReadString(*args, "notice", notice_);
          }
          Add();
          result->Success();
        } else if (method == "hide") {
          bool notice = false;
          if (args != nullptr) {
            if (const auto* value = Find(*args, "notice")) {
              if (const auto* flag = std::get_if<bool>(value)) {
                notice = *flag;
              }
            }
          }
          Add();
          if (!added_) {
            // Bez ikony by sa okno nedalo vrátiť – nechaj ho zatvoriť normálne.
            result->Error("no_tray", "Tray icon is not available");
            return;
          }
          ShowWindow(window_, SW_HIDE);
          if (notice) {
            ShowNotice();
          }
          result->Success();
        } else if (method == "remove") {
          Remove();
          result->Success();
        } else if (method == "quit") {
          Remove();
          result->Success();
          // Okno zavrieme až po návrate z tohto volania (mimo kanála Flutteru).
          PostMessageW(window_, kQuitMessage, 0, 0);
        } else {
          result->NotImplemented();
        }
      });
}

TrayIcon::~TrayIcon() {
  Remove();
  if (channel_) {
    channel_->SetMethodCallHandler(nullptr);
  }
  if (icon_ != nullptr) {
    DestroyIcon(icon_);
  }
}

void TrayIcon::Add() {
  NOTIFYICONDATAW data = {};
  data.cbSize = sizeof(data);
  data.hWnd = window_;
  data.uID = kTrayId;
  data.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP | NIF_SHOWTIP;
  data.uCallbackMessage = kTrayMessage;
  data.hIcon = icon_;
  wcsncpy_s(data.szTip, tooltip_.c_str(), _TRUNCATE);
  if (added_) {
    Shell_NotifyIconW(NIM_MODIFY, &data);
    return;
  }
  added_ = Shell_NotifyIconW(NIM_ADD, &data) == TRUE;
  if (added_) {
    data.uVersion = NOTIFYICON_VERSION_4;
    Shell_NotifyIconW(NIM_SETVERSION, &data);
  }
}

void TrayIcon::Remove() {
  if (!added_) {
    return;
  }
  NOTIFYICONDATAW data = {};
  data.cbSize = sizeof(data);
  data.hWnd = window_;
  data.uID = kTrayId;
  Shell_NotifyIconW(NIM_DELETE, &data);
  added_ = false;
}

void TrayIcon::ShowNotice() {
  if (!added_ || notice_.empty()) {
    return;
  }
  NOTIFYICONDATAW data = {};
  data.cbSize = sizeof(data);
  data.hWnd = window_;
  data.uID = kTrayId;
  data.uFlags = NIF_INFO;
  data.dwInfoFlags = NIIF_INFO | NIIF_NOSOUND;
  wcsncpy_s(data.szInfoTitle, L"Chameo", _TRUNCATE);
  wcsncpy_s(data.szInfo, notice_.c_str(), _TRUNCATE);
  Shell_NotifyIconW(NIM_MODIFY, &data);
}

void TrayIcon::ShowMainWindow() {
  ShowWindow(window_, IsIconic(window_) ? SW_RESTORE : SW_SHOW);
  SetForegroundWindow(window_);
}

void TrayIcon::ShowMenu() {
  HMENU menu = CreatePopupMenu();
  if (menu == nullptr) {
    return;
  }
  AppendMenuW(menu, MF_STRING, kMenuOpen, label_open_.c_str());
  AppendMenuW(menu, MF_STRING, kMenuGenerator, label_generator_.c_str());
  AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  AppendMenuW(menu, MF_STRING, kMenuQuit, label_quit_.c_str());
  SetMenuDefaultItem(menu, kMenuOpen, FALSE);

  POINT point = {};
  GetCursorPos(&point);
  // Bez toho by sa menu po kliknutí mimo neho nezavrelo.
  SetForegroundWindow(window_);
  const UINT command = static_cast<UINT>(TrackPopupMenu(
      menu, TPM_RETURNCMD | TPM_NONOTIFY | TPM_RIGHTBUTTON | TPM_BOTTOMALIGN, point.x, point.y, 0,
      window_, nullptr));
  PostMessageW(window_, WM_NULL, 0, 0);
  DestroyMenu(menu);

  switch (command) {
    case kMenuOpen:
      ShowMainWindow();
      break;
    case kMenuGenerator:
      ShowMainWindow();
      channel_->InvokeMethod("open",
                             std::make_unique<flutter::EncodableValue>(std::string("generator")));
      break;
    case kMenuQuit: {
      // Dart vymaže schránku a zapamätané heslo a potom zavolá "quit".
      // Ak Dart neodpovie (chyba), zavri appku aj tak.
      HWND window = window_;
      auto fallback = [window]() { PostMessageW(window, kQuitMessage, 0, 0); };
      channel_->InvokeMethod(
          "quit", nullptr,
          std::make_unique<flutter::MethodResultFunctions<flutter::EncodableValue>>(
              nullptr,
              [fallback](const std::string&, const std::string&, const flutter::EncodableValue*) {
                fallback();
              },
              [fallback]() { fallback(); }));
      break;
    }
    default:
      break;
  }
}

std::optional<LRESULT> TrayIcon::HandleMessage(HWND hwnd, UINT message, WPARAM wparam,
                                               LPARAM lparam) {
  if (message == kTrayMessage) {
    switch (LOWORD(lparam)) {
      case NIN_SELECT:
      case NIN_KEYSELECT:
        ShowMainWindow();
        break;
      case WM_CONTEXTMENU:
        ShowMenu();
        break;
      default:
        break;
    }
    return 0;
  }
  if (message == kQuitMessage) {
    Remove();
    DestroyWindow(hwnd);
    return 0;
  }
  if (message == WM_ENDSESSION && wparam != FALSE) {
    // Odhlásenie, vypnutie alebo inštalátor (Restart Manager) zatvára appky:
    // skončiť naozaj, nie len skryť do lišty.
    Remove();
    DestroyWindow(hwnd);
    return 0;
  }
  if (taskbar_created_ != 0 && message == taskbar_created_) {
    // Prieskumník sa reštartoval – ikonu treba pridať znova.
    if (added_) {
      added_ = false;
      Add();
    }
    return std::nullopt;
  }
  if (show_request_ != 0 && message == show_request_) {
    ShowMainWindow();
    return 0;
  }
  return std::nullopt;
}

bool ActivateRunningInstance() {
  // Mutex zámerne ostane otvorený, kým appka beží (uvoľní ho systém).
  HANDLE mutex = CreateMutexW(nullptr, FALSE, kMutexName);
  if (mutex == nullptr || GetLastError() != ERROR_ALREADY_EXISTS) {
    return false;
  }
  CloseHandle(mutex);
  HWND existing = FindWindowW(kWindowClass, kWindowTitle);
  if (existing == nullptr) {
    return false;
  }
  DWORD process_id = 0;
  GetWindowThreadProcessId(existing, &process_id);
  if (process_id != 0) {
    AllowSetForegroundWindow(process_id);
  }
  PostMessageW(existing, RegisterWindowMessageW(kShowMessageName), 0, 0);
  return true;
}
