// Ikona Chameo v lište pri hodinách (oblasť oznámení) – bez pluginov.
//
// Dart ju ovláda cez kanál "chameo/tray" (lib/src/platform_bridge.dart):
//   configure {tooltip, open, generator, quit, notice}  zobrazí ikonu a texty menu
//   hide {notice: bool}                                  skryje okno do lišty
//   remove                                               odstráni ikonu
//   quit                                                 odstráni ikonu a zavrie okno
// Natívna časť volá do Dartu:
//   open "generator"   položka menu Generátor hesiel
//   quit               položka menu Ukončiť (Dart vymaže schránku a heslo)
//
// Súbor pridáva tools/apply_branding.dart do flutter_window.cpp/.h a CMake.

#ifndef RUNNER_TRAY_ICON_H_
#define RUNNER_TRAY_ICON_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <memory>
#include <optional>
#include <string>

class TrayIcon {
 public:
  TrayIcon(HWND window, flutter::BinaryMessenger* messenger);
  ~TrayIcon();

  TrayIcon(const TrayIcon&) = delete;
  TrayIcon& operator=(const TrayIcon&) = delete;

  // Správy okna týkajúce sa ikony. Ak ich spracuje, vráti výsledok.
  std::optional<LRESULT> HandleMessage(HWND hwnd, UINT message, WPARAM wparam, LPARAM lparam);

 private:
  void Add();
  void Remove();
  void ShowNotice();
  void ShowMainWindow();
  void ShowMenu();

  HWND window_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  HICON icon_ = nullptr;
  bool added_ = false;
  UINT taskbar_created_ = 0;
  UINT show_request_ = 0;

  std::wstring tooltip_ = L"Chameo";
  std::wstring label_open_ = L"Open Chameo";
  std::wstring label_generator_ = L"Password generator";
  std::wstring label_quit_ = L"Quit";
  std::wstring notice_;
};

// Ak už Chameo beží (napr. skryté v lište), ukáže jeho okno a vráti true –
// nové spustenie sa potom hneď ukončí. Inak vráti false.
bool ActivateRunningInstance();

#endif  // RUNNER_TRAY_ICON_H_
