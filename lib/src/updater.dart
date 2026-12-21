// Kontrola aktualizácií cez GitHub Releases – LEN po stlačení tlačidla.
// Odošle sa jedna požiadavka na api.github.com bez akýchkoľvek údajov
// o tebe alebo tvojich heslách.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Verzia appky (musí sedieť s pubspec.yaml – kontroluje to test).
const appVersion = '1.4.0';

/// "vlastnik/chameo" – doplní ho GitHub pri zostavení
/// (--dart-define=CHAMEO_REPO=...). Lokálne zostavenia ho nemajú.
const githubRepo = String.fromEnvironment('CHAMEO_REPO');

/// Pevné názvy súborov v každom vydaní.
const windowsAssetName = 'Chameo-Setup.exe';
const androidAssetName = 'Chameo.apk';

/// Adresa repozitára na GitHube (len vo verzii z GitHubu).
String get githubPageUrl => 'https://github.com/$githubRepo';

/// Odkaz, ktorý pridá Chameo do appky Obtainium (cez jej presmerovaciu stránku).
String get obtainiumAddUrl =>
    'https://apps.obtainium.imranr.dev/redirect.html?r=obtainium://add/$githubPageUrl';

enum UpdateError { unexpectedResponse, httpError, offline, timeout, tls, downloadFailed }

/// Chyba aktualizácie; text pre používateľa skladá UI (v jeho jazyku).
class UpdateException implements Exception {
  const UpdateException(this.kind, [this.code]);
  final UpdateError kind;

  /// HTTP kód pri [UpdateError.httpError] a [UpdateError.downloadFailed].
  final int? code;

  @override
  String toString() => 'UpdateException(${kind.name}${code == null ? '' : ', $code'})';
}

@immutable
class ReleaseInfo {
  const ReleaseInfo({
    required this.version,
    required this.pageUrl,
    this.windowsInstallerUrl,
    this.androidApkUrl,
  });

  final String version;
  final String pageUrl;
  final String? windowsInstallerUrl;
  final String? androidApkUrl;

  factory ReleaseInfo.fromGitHubJson(Object? json) {
    if (json is! Map) throw const UpdateException(UpdateError.unexpectedResponse);
    final Map<Object?, Object?> map = json;
    final tag = map['tag_name'];
    final page = map['html_url'];
    if (tag is! String || page is! String) {
      throw const UpdateException(UpdateError.unexpectedResponse);
    }
    String? asset(String name) {
      final assets = map['assets'];
      if (assets is! List) return null;
      for (final a in assets) {
        if (a is Map && a['name'] == name && a['browser_download_url'] is String) {
          return a['browser_download_url'] as String;
        }
      }
      return null;
    }

    return ReleaseInfo(
      version: tag.startsWith('v') ? tag.substring(1) : tag,
      pageUrl: page,
      windowsInstallerUrl: asset(windowsAssetName),
      androidApkUrl: asset(androidAssetName),
    );
  }
}

abstract final class Updater {
  static const MethodChannel _android = MethodChannel('chameo/platform');

  static bool get available => githubRepo.isNotEmpty;

  /// Je [latest] novšia ako [current]? (1.10.0 > 1.9.3)
  static bool isNewer(String latest, String current) {
    List<int> parts(String v) => v
        .split(RegExp(r'[.+-]'))
        .take(3)
        .map((p) => int.tryParse(p) ?? 0)
        .toList();
    final a = parts(latest);
    final b = parts(current);
    for (var i = 0; i < 3; i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }

  /// Najnovšie vydanie z GitHubu, alebo null, ak ešte žiadne nie je.
  static Future<ReleaseInfo?> fetchLatest() async {
    if (!available) return null;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.getUrl(
        Uri.https('api.github.com', '/repos/$githubRepo/releases/latest'),
      );
      request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      request.headers.set(HttpHeaders.userAgentHeader, 'Chameo/$appVersion');
      final response = await request.close().timeout(const Duration(seconds: 20));
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode == 404) return null;
      if (response.statusCode != 200) {
        throw UpdateException(UpdateError.httpError, response.statusCode);
      }
      return ReleaseInfo.fromGitHubJson(jsonDecode(body));
    } on SocketException {
      throw const UpdateException(UpdateError.offline);
    } on TimeoutException {
      throw const UpdateException(UpdateError.timeout);
    } on HandshakeException {
      throw const UpdateException(UpdateError.tls);
    } finally {
      client.close(force: true);
    }
  }

  /// Stiahne súbor (presmerovania GitHubu zvládne sám) a hlási priebeh 0–1.
  static Future<File> download(String url, File target, {ValueChanged<double>? onProgress}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.userAgentHeader, 'Chameo/$appVersion');
      final response = await request.close();
      if (response.statusCode != 200) {
        throw UpdateException(UpdateError.downloadFailed, response.statusCode);
      }
      final total = response.contentLength;
      var received = 0;
      final sink = target.openWrite();
      try {
        await for (final chunk in response) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) onProgress?.call(received / total);
        }
      } finally {
        await sink.close();
      }
      return target;
    } on SocketException {
      throw const UpdateException(UpdateError.offline);
    } finally {
      client.close(force: true);
    }
  }

  /// Windows: spustí stiahnutý inštalátor v tichom režime. Inno Setup appku
  /// nahradí novou verziou a znova ju otvorí.
  static Future<void> runWindowsInstaller(File installer) async {
    await Process.start(
      installer.path,
      const ['/SILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/CLOSEAPPLICATIONS'],
      mode: ProcessStartMode.detached,
    );
  }

  /// Otvorí odkaz v prehliadači (na Androide stiahne APK).
  static Future<void> openInBrowser(String url) async {
    if (Platform.isAndroid) {
      await _android.invokeMethod<void>('openUrl', {'url': url});
    } else if (Platform.isWindows) {
      await Process.start('rundll32', ['url.dll,FileProtocolHandler', url],
          mode: ProcessStartMode.detached);
    } else if (Platform.isMacOS) {
      await Process.start('open', [url], mode: ProcessStartMode.detached);
    } else if (Platform.isLinux) {
      await Process.start('xdg-open', [url], mode: ProcessStartMode.detached);
    }
  }
}
