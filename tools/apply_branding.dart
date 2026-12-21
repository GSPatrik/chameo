// Nastaví názov „Chameo“, tmavé štartovacie pozadie a prístup na internet
// (len pre tlačidlo „Skontrolovať aktualizácie“) v súboroch, ktoré
// vygeneruje `flutter create`. Pridá aj zdieľanie a dlaždicu na Androide
// a ikonu v lište na Windows (windows/runner/tray_icon.cpp).
// Dá sa spúšťať opakovane. Ak sa šablóna Flutteru zmení tak, že sa niečo
// nedá vložiť, skončí s chybou (aby funkcia potichu nezmizla).
//
//   dart run tools/apply_branding.dart

import 'dart:io';

const appName = 'Chameo';
const launchBackground = '#FF16171C';

typedef Patch = (RegExp pattern, String Function(Match m) replace);

final Map<String, List<Patch>> patches = {
  'android/app/src/main/AndroidManifest.xml': [
    // Len názov appky (<application>) – nie napr. dlaždice, tá má vlastný.
    (RegExp(r'(<application\b[^>]*?android:label=")[^"]*(")'), (m) => '${m[1]}$appName${m[2]}'),
  ],
  // Štartovacia obrazovka Androidu: tmavá namiesto bielej.
  'android/app/src/main/res/drawable/launch_background.xml': [
    (
      RegExp(r'<item android:drawable="(?:@android:color/white|\?android:colorBackground)"\s*/>'),
      (_) => '<item><color android:color="$launchBackground" /></item>',
    ),
  ],
  'android/app/src/main/res/drawable-v21/launch_background.xml': [
    (
      RegExp(r'<item android:drawable="(?:@android:color/white|\?android:colorBackground)"\s*/>'),
      (_) => '<item><color android:color="$launchBackground" /></item>',
    ),
  ],
  'android/app/src/main/res/values/styles.xml': [
    (RegExp(r'@android:style/Theme\.Light\.NoTitleBar'), (_) => '@android:style/Theme.Black.NoTitleBar'),
  ],
  'ios/Runner/Info.plist': [
    (
      RegExp(r'(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)'),
      (m) => '${m[1]}$appName${m[2]}',
    ),
  ],
  'windows/runner/main.cpp': [
    (RegExp(r'window\.Create\(L"[^"]*"'), (_) => 'window.Create(L"$appName"'),
    // Okno dosť široké na pravý stĺpec s kartami.
    (RegExp(r'Win32Window::Size size\(\d+, \d+\)'), (_) => 'Win32Window::Size size(1320, 820)'),
  ],
  'windows/runner/Runner.rc': [
    (
      RegExp(r'(VALUE "(?:FileDescription|ProductName)", )"[^"]*"'),
      (m) => '${m[1]}"$appName"',
    ),
  ],
  'linux/runner/my_application.cc': [
    (
      RegExp(r'(gtk_(?:header_bar|window)_set_title\([^,]+, )"[^"]*"'),
      (m) => '${m[1]}"$appName"',
    ),
  ],
  'linux/my_application.cc': [
    (
      RegExp(r'(gtk_(?:header_bar|window)_set_title\([^,]+, )"[^"]*"'),
      (m) => '${m[1]}"$appName"',
    ),
  ],
  'macos/Runner/Configs/AppInfo.xcconfig': [
    (RegExp(r'PRODUCT_NAME = .*'), (_) => 'PRODUCT_NAME = $appName'),
  ],
};

/// Vloží [insert] pred prvý výskyt [anchor], ak tam [marker] ešte nie je.
int _insertOnce(String path, {required String marker, required String anchor, required String insert}) =>
    _patch(path, marker: marker, anchor: RegExp(RegExp.escape(anchor)), insert: insert);

/// Vloží [insert] pred (alebo za, ak [after]) prvú zhodu [anchor], ak tam
/// [marker] ešte nie je. Zvláda CRLF aj LF. Ak súbor existuje a miesto sa
/// nenájde, nastaví chybový kód.
int _patch(
  String path, {
  required String marker,
  required RegExp anchor,
  required String insert,
  bool after = false,
}) {
  final file = File(path);
  if (!file.existsSync()) return 0;
  final raw = file.readAsStringSync();
  if (raw.contains(marker)) return 0;
  final crlf = raw.contains('\r\n');
  final text = raw.replaceAll('\r\n', '\n');
  final match = anchor.firstMatch(text);
  if (match == null) {
    stderr.writeln('  CHYBA: v $path sa nenašlo miesto pre „$marker“.');
    exitCode = 1;
    return 0;
  }
  final at = after ? match.end : match.start;
  var out = text.substring(0, at) + insert + text.substring(at);
  if (crlf) out = out.replaceAll('\n', '\r\n');
  file.writeAsStringSync(out);
  stdout.writeln('  upravené: $path');
  return 1;
}

/// Android: zdieľanie textu do Chameo a dlaždica generátora.
int _patchAndroidManifest() {
  const manifest = 'android/app/src/main/AndroidManifest.xml';
  var changed = 0;
  changed += _patch(
    manifest,
    marker: 'android.intent.action.SEND',
    anchor: RegExp(r'\n(\s*)</activity>'),
    insert: '''

            <!-- Zdieľať → Chameo: text z inej appky -->
            <intent-filter>
                <action android:name="android.intent.action.SEND"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <data android:mimeType="text/plain"/>
            </intent-filter>''',
  );
  changed += _patch(
    manifest,
    marker: 'GeneratorTileService',
    anchor: RegExp(r'\n(\s*)</application>'),
    insert: '''

        <!-- Dlaždica v rýchlych nastaveniach: otvorí generátor hesiel -->
        <service
            android:name=".GeneratorTileService"
            android:exported="true"
            android:icon="@drawable/ic_tile_generator"
            android:label="@string/chameo_tile_label"
            android:permission="android.permission.BIND_QUICK_SETTINGS_TILE">
            <intent-filter>
                <action android:name="android.service.quicksettings.action.QS_TILE"/>
            </intent-filter>
        </service>''',
  );
  return changed;
}

/// Windows: ikona v lište (tray_icon.cpp) a jedna spustená kópia appky.
int _patchWindowsRunner() {
  var changed = 0;
  changed += _patch(
    'windows/runner/CMakeLists.txt',
    marker: 'tray_icon.cpp',
    anchor: RegExp(r'"flutter_window\.cpp"\n'),
    after: true,
    insert: '  "tray_icon.cpp"\n',
  );
  const header = 'windows/runner/flutter_window.h';
  changed += _patch(
    header,
    marker: '#include "tray_icon.h"',
    anchor: RegExp(r'#include "win32_window\.h"\n'),
    after: true,
    insert: '#include "tray_icon.h"\n',
  );
  changed += _patch(
    header,
    marker: 'std::unique_ptr<TrayIcon> tray_',
    anchor: RegExp(r'\n};\s*\n\s*#endif'),
    insert: '\n\n  // Ikona v lište pri hodinách (Chameo).\n  std::unique_ptr<TrayIcon> tray_;',
  );
  const window = 'windows/runner/flutter_window.cpp';
  changed += _patch(
    window,
    marker: 'std::make_unique<TrayIcon>',
    anchor: RegExp(r'  SetChildContent\('),
    insert: '  tray_ = std::make_unique<TrayIcon>(GetHandle(), flutter_controller_->engine()->messenger());\n',
  );
  changed += _patch(
    window,
    marker: 'tray_ = nullptr',
    anchor: RegExp(r'void FlutterWindow::OnDestroy\(\) \{\n'),
    after: true,
    insert: '  // Ikona a jej kanál musia zaniknúť skôr ako Flutter.\n  tray_ = nullptr;\n',
  );
  changed += _patch(
    window,
    marker: 'tray_->HandleMessage',
    anchor: RegExp(r'FlutterWindow::MessageHandler\([^)]*\)[^{]*\{\n'),
    after: true,
    insert: '''  if (tray_) {
    std::optional<LRESULT> tray_result = tray_->HandleMessage(hwnd, message, wparam, lparam);
    if (tray_result) {
      return *tray_result;
    }
  }

''',
  );
  const mainCpp = 'windows/runner/main.cpp';
  changed += _patch(
    mainCpp,
    marker: '#include "tray_icon.h"',
    anchor: RegExp(r'#include "flutter_window\.h"\n'),
    after: true,
    insert: '#include "tray_icon.h"\n',
  );
  changed += _patch(
    mainCpp,
    marker: 'ActivateRunningInstance()',
    anchor: RegExp(r'wWinMain\([^)]*\)\s*\{\n'),
    after: true,
    insert: '''  // Chameo už beží (napr. skryté v lište) – ukáž ho namiesto druhej kópie.
  if (ActivateRunningInstance()) {
    return EXIT_SUCCESS;
  }

''',
  );
  return changed;
}

void main() {
  var changed = 0;

  // Android: release verzia nemá povolený internet – updater ho potrebuje.
  changed += _insertOnce(
    'android/app/src/main/AndroidManifest.xml',
    marker: 'android.permission.INTERNET',
    anchor: '<application',
    insert: '<uses-permission android:name="android.permission.INTERNET"/>\n    ',
  );
  // macOS sandbox: odchádzajúce spojenia (len updater).
  for (final path in [
    'macos/Runner/Release.entitlements',
    'macos/Runner/DebugProfile.entitlements',
  ]) {
    changed += _insertOnce(
      path,
      marker: 'com.apple.security.network.client',
      anchor: '</dict>',
      insert: '\t<key>com.apple.security.network.client</key>\n\t<true/>\n',
    );
  }

  changed += _patchAndroidManifest();
  changed += _patchWindowsRunner();

  for (final entry in patches.entries) {
    final file = File(entry.key);
    if (!file.existsSync()) continue;
    final original = file.readAsStringSync();
    var text = original;
    for (final (pattern, replace) in entry.value) {
      text = text.replaceAllMapped(pattern, replace);
    }
    if (text != original) {
      file.writeAsStringSync(text);
      changed++;
      stdout.writeln('  upravené: ${entry.key}');
    }
  }
  stdout.writeln(changed == 0 ? '  branding už je nastavený' : '  hotovo ($changed súborov)');
}
