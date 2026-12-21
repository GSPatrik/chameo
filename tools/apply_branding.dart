// Nastaví názov „Chameo“, tmavé štartovacie pozadie a prístup na internet
// (len pre tlačidlo „Skontrolovať aktualizácie“) v súboroch, ktoré
// vygeneruje `flutter create`. Dá sa spúšťať opakovane.
//
//   dart run tools/apply_branding.dart

import 'dart:io';

const appName = 'Chameo';
const launchBackground = '#FF16171C';

typedef Patch = (RegExp pattern, String Function(Match m) replace);

final Map<String, List<Patch>> patches = {
  'android/app/src/main/AndroidManifest.xml': [
    (RegExp(r'android:label="[^"]*"'), (_) => 'android:label="$appName"'),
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
int _insertOnce(String path, {required String marker, required String anchor, required String insert}) {
  final file = File(path);
  if (!file.existsSync()) return 0;
  final text = file.readAsStringSync();
  if (text.contains(marker)) return 0;
  final i = text.indexOf(anchor);
  if (i < 0) return 0;
  file.writeAsStringSync(text.substring(0, i) + insert + text.substring(i));
  stdout.writeln('  upravené: $path');
  return 1;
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
