// Nastavenia aplikácie a ich uloženie.
//
// Ukladajú sa JEDINE nastavenia (vzhľad, jazyk, schránka, či si pamätať
// hlavné heslo, posledná videná verzia) do malého súboru nastavenia.json –
// nikdy heslá. Bez pluginov:
//   Windows   %APPDATA%\Chameo\nastavenia.json
//   Android   súkromný priečinok appky (cez MainActivity.kt)
//   iOS/macOS ~/Library/Application Support/Chameo (v sandboxe appky)
//   Linux     ~/.config/chameo

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'l10n.dart';
import 'ui/theme.dart';

enum AppearanceMode { system, light, dark }

@immutable
class AppSettings {
  const AppSettings({
    this.mode = AppearanceMode.dark,
    this.palette = ChameoPalette.chameleon,
    this.amoled = false,
    this.clipboardAutoClear = true,
    this.clipboardSeconds = 45,
    this.rememberMaster = true,
    this.forgetAfterMinutes = 15,
    this.language = AppLanguage.system,
    this.closeToTray = true,
    this.lastSeenVersion,
  });

  /// Možnosti v nastaveniach.
  static const clipboardChoices = [30, 45, 60, 90, 120];

  /// 0 = pamätať, kým je appka otvorená.
  static const forgetChoices = [5, 15, 60, 0];

  final AppearanceMode mode;
  final ChameoPalette palette;

  /// Úplne čierne pozadie v tmavom režime.
  final bool amoled;

  final bool clipboardAutoClear;
  final int clipboardSeconds;

  /// Pamätať hlavné heslo v pamäti (RAM), kým je appka otvorená.
  final bool rememberMaster;

  /// Zabudnúť hlavné heslo po toľkých minútach bez použitia (0 = nikdy).
  final int forgetAfterMinutes;

  final AppLanguage language;

  /// Windows: zatvorenie okna ho len skryje do lišty pri hodinách.
  final bool closeToTray;

  /// Verzia, pri ktorej sa naposledy ukázalo „Čo je nové“.
  /// null = prvé spustenie (nič neukazovať), '' = aktualizácia zo starej
  /// verzie, ktorá si to ešte nepamätala.
  final String? lastSeenVersion;

  ThemeMode get themeMode => switch (mode) {
        AppearanceMode.system => ThemeMode.system,
        AppearanceMode.light => ThemeMode.light,
        AppearanceMode.dark => ThemeMode.dark,
      };

  Duration get clipboardDuration => Duration(seconds: clipboardSeconds);

  Duration? get forgetAfter =>
      forgetAfterMinutes == 0 ? null : Duration(minutes: forgetAfterMinutes);

  AppSettings copyWith({
    AppearanceMode? mode,
    ChameoPalette? palette,
    bool? amoled,
    bool? clipboardAutoClear,
    int? clipboardSeconds,
    bool? rememberMaster,
    int? forgetAfterMinutes,
    AppLanguage? language,
    bool? closeToTray,
    String? lastSeenVersion,
  }) {
    return AppSettings(
      mode: mode ?? this.mode,
      palette: palette ?? this.palette,
      amoled: amoled ?? this.amoled,
      clipboardAutoClear: clipboardAutoClear ?? this.clipboardAutoClear,
      clipboardSeconds: clipboardSeconds ?? this.clipboardSeconds,
      rememberMaster: rememberMaster ?? this.rememberMaster,
      forgetAfterMinutes: forgetAfterMinutes ?? this.forgetAfterMinutes,
      language: language ?? this.language,
      closeToTray: closeToTray ?? this.closeToTray,
      lastSeenVersion: lastSeenVersion ?? this.lastSeenVersion,
    );
  }

  Map<String, Object> toJson() => {
        'mode': mode.name,
        'palette': palette.name,
        'amoled': amoled,
        'clipboardAutoClear': clipboardAutoClear,
        'clipboardSeconds': clipboardSeconds,
        'rememberMaster': rememberMaster,
        'forgetAfterMinutes': forgetAfterMinutes,
        'language': language.name,
        'closeToTray': closeToTray,
        if (lastSeenVersion != null) 'lastSeenVersion': lastSeenVersion!,
      };

  /// Neznáme alebo poškodené hodnoty nahradí predvolenými.
  factory AppSettings.fromJson(Object? json) {
    const d = AppSettings();
    if (json is! Map) return d;
    final Map<Object?, Object?> map = json;
    T pick<T extends Enum>(List<T> values, Object? name, T fallback) {
      for (final v in values) {
        if (v.name == name) return v;
      }
      return fallback;
    }

    bool flag(String key, bool fallback) {
      final v = map[key];
      return v is bool ? v : fallback;
    }

    int choice(String key, List<int> allowed, int fallback) {
      final v = map[key];
      return v is int && allowed.contains(v) ? v : fallback;
    }

    return AppSettings(
      mode: pick(AppearanceMode.values, map['mode'], d.mode),
      palette: pick(ChameoPalette.values, map['palette'], d.palette),
      amoled: flag('amoled', d.amoled),
      clipboardAutoClear: flag('clipboardAutoClear', d.clipboardAutoClear),
      clipboardSeconds: choice('clipboardSeconds', clipboardChoices, d.clipboardSeconds),
      rememberMaster: flag('rememberMaster', d.rememberMaster),
      forgetAfterMinutes: choice('forgetAfterMinutes', forgetChoices, d.forgetAfterMinutes),
      language: pick(AppLanguage.values, map['language'], d.language),
      closeToTray: flag('closeToTray', d.closeToTray),
      // Súbor existuje, ale verziu nepozná → aktualizácia zo staršej verzie.
      lastSeenVersion: switch (map['lastSeenVersion']) {
        final String v when RegExp(r'^\d+(\.\d+)*$').hasMatch(v) => v,
        _ => '',
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.mode == mode &&
      other.palette == palette &&
      other.amoled == amoled &&
      other.clipboardAutoClear == clipboardAutoClear &&
      other.clipboardSeconds == clipboardSeconds &&
      other.rememberMaster == rememberMaster &&
      other.forgetAfterMinutes == forgetAfterMinutes &&
      other.language == language &&
      other.closeToTray == closeToTray &&
      other.lastSeenVersion == lastSeenVersion;

  @override
  int get hashCode => Object.hash(
        mode,
        palette,
        amoled,
        clipboardAutoClear,
        clipboardSeconds,
        rememberMaster,
        forgetAfterMinutes,
        language,
        closeToTray,
        lastSeenVersion,
      );
}

abstract final class SettingsStore {
  static const _fileName = 'nastavenia.json';

  /// Súbor z verzie 1.2 (len vzhľad) – načíta sa, ak nový ešte neexistuje.
  static const _legacyFileName = 'vzhlad.json';

  static const MethodChannel _android = MethodChannel('chameo/platform');

  static Future<AppSettings> load() async {
    try {
      final dir = await _directory();
      if (dir == null) return const AppSettings();
      for (final name in [_fileName, _legacyFileName]) {
        final file = File('${dir.path}${Platform.pathSeparator}$name');
        if (await file.exists()) {
          return AppSettings.fromJson(jsonDecode(await file.readAsString()));
        }
      }
    } catch (_) {
      // Poškodený súbor – predvolené nastavenia.
    }
    return const AppSettings();
  }

  static Future<void> save(AppSettings settings) async {
    try {
      final dir = await _directory();
      if (dir == null) return;
      await dir.create(recursive: true);
      final file = File('${dir.path}${Platform.pathSeparator}$_fileName');
      await file.writeAsString(jsonEncode(settings.toJson()));
      final legacy = File('${dir.path}${Platform.pathSeparator}$_legacyFileName');
      if (await legacy.exists()) await legacy.delete();
    } catch (_) {
      // Nastavenia sa neuložia – appka funguje ďalej s aktuálnymi.
    }
  }

  static Future<Directory?> _directory() async {
    if (kIsWeb) return null;
    final env = Platform.environment;
    String? path;
    if (Platform.isWindows) {
      final appData = env['APPDATA'];
      if (appData != null) path = '$appData${Platform.pathSeparator}Chameo';
    } else if (Platform.isAndroid) {
      try {
        path = await _android.invokeMethod<String>('filesDir');
      } on MissingPluginException {
        path = null;
      } on PlatformException {
        path = null;
      }
      path ??= Directory.systemTemp.path;
    } else if (Platform.isIOS || Platform.isMacOS) {
      final home = env['HOME'];
      path = home != null
          ? '$home/Library/Application Support/Chameo'
          : Directory.systemTemp.path;
    } else if (Platform.isLinux) {
      final home = env['HOME'];
      final config = env['XDG_CONFIG_HOME'] ?? (home != null ? '$home/.config' : null);
      if (config != null) path = '$config/chameo';
    }
    return path == null ? null : Directory(path);
  }
}

/// Drží aktuálne nastavenia; pri zmene ich uloží.
class SettingsController extends ChangeNotifier {
  SettingsController(this._value, {this.persist = true});

  AppSettings _value;
  final bool persist;

  AppSettings get value => _value;

  void update(AppSettings next) {
    if (next == _value) return;
    _value = next;
    notifyListeners();
    if (persist) SettingsStore.save(next);
  }
}

/// Sprístupní [SettingsController] celej appke vrátane dialógov.
class SettingsScope extends InheritedNotifier<SettingsController> {
  const SettingsScope({super.key, required SettingsController controller, required super.child})
      : super(notifier: controller);

  static SettingsController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsScope>()!.notifier!;
}
