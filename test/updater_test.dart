import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:chameo/src/updater.dart';

void main() {
  test('verzia v kóde sedí s pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(r'^version:\s*([0-9.]+)', multiLine: true).firstMatch(pubspec);
    expect(match?.group(1), appVersion);
  });

  test('porovnanie verzií', () {
    expect(Updater.isNewer('1.3.1', '1.3.0'), isTrue);
    expect(Updater.isNewer('1.10.0', '1.9.9'), isTrue);
    expect(Updater.isNewer('2.0.0', '1.99.99'), isTrue);
    expect(Updater.isNewer('1.3.0', '1.3.0'), isFalse);
    expect(Updater.isNewer('1.2.9', '1.3.0'), isFalse);
    expect(Updater.isNewer('1.4', '1.3.0'), isTrue);
  });

  test('odpoveď GitHubu sa správne prečíta', () {
    final info = ReleaseInfo.fromGitHubJson({
      'tag_name': 'v1.4.0',
      'html_url': 'https://github.com/ja/chameo/releases/tag/v1.4.0',
      'assets': [
        {'name': 'Chameo-Setup.exe', 'browser_download_url': 'https://example.test/setup'},
        {'name': 'Chameo.apk', 'browser_download_url': 'https://example.test/apk'},
        {'name': 'iné.zip', 'browser_download_url': 'https://example.test/zip'},
      ],
    });
    expect(info.version, '1.4.0');
    expect(info.windowsInstallerUrl, 'https://example.test/setup');
    expect(info.androidApkUrl, 'https://example.test/apk');
  });

  test('vydanie bez súborov a neplatná odpoveď', () {
    final bare = ReleaseInfo.fromGitHubJson({'tag_name': '1.5.0', 'html_url': 'https://x.test'});
    expect(bare.version, '1.5.0');
    expect(bare.windowsInstallerUrl, isNull);
    expect(() => ReleaseInfo.fromGitHubJson({'nie': 'to'}), throwsA(isA<UpdateException>()));
  });

  test('lokálne zostavenie nemá repozitár – updater je vypnutý', () {
    expect(Updater.available, githubRepo.isNotEmpty);
  });
}
