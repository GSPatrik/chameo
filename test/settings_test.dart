import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chameo/src/l10n.dart';
import 'package:chameo/src/settings.dart';
import 'package:chameo/src/ui/theme.dart';

void main() {
  test('predvolené: schránka 45 s, pamätanie hesla zapnuté na 15 min', () {
    const s = AppSettings();
    expect(s.clipboardAutoClear, isTrue);
    expect(s.clipboardSeconds, 45);
    expect(s.rememberMaster, isTrue);
    expect(s.forgetAfter, const Duration(minutes: 15));
  });

  test('uloženie a načítanie nastavení', () {
    const s = AppSettings(
      mode: AppearanceMode.light,
      palette: ChameoPalette.ocean,
      amoled: true,
      clipboardAutoClear: false,
      clipboardSeconds: 90,
      rememberMaster: false,
      forgetAfterMinutes: 0,
      language: AppLanguage.en,
      closeToTray: false,
      lastSeenVersion: '1.4.0',
    );
    final json = jsonDecode(jsonEncode(s.toJson()));
    expect(AppSettings.fromJson(json), s);
    expect(AppSettings.fromJson(json).forgetAfter, isNull);
  });

  test('prvé spustenie vs. aktualizácia zo staršej verzie', () {
    // Žiadny súbor = prvé spustenie: „Čo je nové“ sa neukáže.
    expect(const AppSettings().lastSeenVersion, isNull);
    // Súbor z 1.3 (bez lastSeenVersion) = aktualizácia.
    expect(AppSettings.fromJson({'mode': 'dark'}).lastSeenVersion, '');
    expect(AppSettings.fromJson({'lastSeenVersion': '1.4.0'}).lastSeenVersion, '1.4.0');
    expect(AppSettings.fromJson({'lastSeenVersion': 'nezmysel'}).lastSeenVersion, '');
  });

  test('predvolene jazyk podľa systému a zatváranie do lišty', () {
    const s = AppSettings();
    expect(s.language, AppLanguage.system);
    expect(s.closeToTray, isTrue);
    expect(AppSettings.fromJson({'language': 'klingon'}).language, AppLanguage.system);
  });

  test('súbor z verzie 1.2 (len vzhľad) sa načíta, zvyšok je predvolený', () {
    final old = AppSettings.fromJson({'mode': 'system', 'palette': 'forest', 'amoled': true});
    expect(old.mode, AppearanceMode.system);
    expect(old.palette, ChameoPalette.forest);
    expect(old.amoled, isTrue);
    expect(old.clipboardSeconds, 45);
    expect(old.rememberMaster, isTrue);
  });

  test('poškodené alebo nepovolené hodnoty dajú predvolené', () {
    expect(AppSettings.fromJson(null), const AppSettings());
    expect(AppSettings.fromJson('nie mapa'), const AppSettings());
    final bad = AppSettings.fromJson({
      'palette': 'neexistuje',
      'clipboardSeconds': 7,
      'forgetAfterMinutes': 'veľa',
      'clipboardAutoClear': 'áno',
    });
    expect(bad.palette, ChameoPalette.chameleon);
    expect(bad.clipboardSeconds, 45);
    expect(bad.forgetAfterMinutes, 15);
    expect(bad.clipboardAutoClear, isTrue);
  });

  test('režimy sa mapujú na ThemeMode', () {
    expect(const AppSettings(mode: AppearanceMode.system).themeMode, ThemeMode.system);
    expect(const AppSettings(mode: AppearanceMode.light).themeMode, ThemeMode.light);
    expect(const AppSettings(mode: AppearanceMode.dark).themeMode, ThemeMode.dark);
  });

  test('každá paleta má farby pre svetlý, tmavý aj AMOLED režim', () {
    for (final palette in ChameoPalette.values) {
      for (final surface in SurfaceStyle.values) {
        final c = ChameoColors.build(palette, surface);
        expect(c.gradient.colors, hasLength(3));
        expect(c.isDark, surface != SurfaceStyle.light);
        expect(buildTheme(c).extension<ChameoColors>(), isNotNull);
      }
    }
  });

  test('prechod medzi témami (lerp) funguje', () {
    final a = ChameoColors.build(ChameoPalette.chameleon, SurfaceStyle.dark);
    final b = ChameoColors.build(ChameoPalette.sunset, SurfaceStyle.light);
    expect(a.lerp(b, 0.5).gradient.colors, hasLength(3));
    expect(a.lerp(b, 1).brightness, b.brightness);
  });
}
