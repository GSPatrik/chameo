import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chameo/main.dart';
import 'package:chameo/src/settings.dart';
import 'package:chameo/src/ui/encrypt_page.dart';
import 'package:chameo/src/ui/settings_page.dart';
import 'package:chameo/src/ui/theme.dart';

/// Scroll stránky Nastavenia (nie bočný panel ani iné stránky).
Finder settingsScroll() => find
    .descendant(of: find.byType(SettingsPage), matching: find.byType(Scrollable))
    .first;

/// Otvorí nastavenia: na mobile ozubené koliesko (nová obrazovka),
/// na počítači položka v menu.
/// Posunie na prvok a ťukne naň (časť nastavení je pod okrajom obrazovky).
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> openSettings(WidgetTester tester, {required bool wide}) async {
  if (wide) {
    await tester.tap(find.text('Nastavenia'));
  } else {
    await tester.tap(find.byTooltip('Nastavenia'));
  }
  await tester.pumpAndSettle();
}

void main() {
  // Rozloženie musí vyjsť bez pretečenia na mobile, tablete aj počítači.
  for (final size in const [Size(400, 800), Size(1000, 760), Size(1440, 900)]) {
    testWidgets('rozloženie ${size.width.toInt()}×${size.height.toInt()}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final wide = size.width >= Breakpoints.wide;

      await tester.pumpWidget(const ChameoApp());
      await tester.pumpAndSettle();
      expect(find.text('Zašifruj heslo'), findsOneWidget);

      await tester.tap(find.text('Generátor'));
      await tester.pumpAndSettle();
      expect(find.textContaining('bitov'), findsWidgets);

      await tester.tap(find.text('Dešifrovať'));
      await tester.pumpAndSettle();
      expect(find.text('Dešifruj heslo'), findsOneWidget);

      await openSettings(tester, wide: wide);
      expect(find.text('Schránka'), findsWidgets);
      await tapVisible(tester, find.text('Les'));
      await tapVisible(tester, find.text('Svetlý'));

      // Celú stránku nastavení prejdeme až dole (O aplikácii).
      await tester.scrollUntilVisible(find.text('Ako funguje Chameo'), 300,
          scrollable: settingsScroll());
      await tester.pumpAndSettle();

      if (!wide) {
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('Dešifruj heslo'), findsOneWidget);
      }
    });
  }

  testWidgets('nezhodné hlavné heslá ukážu chybu', (tester) async {
    // Bez zapamätaného hesla sú na stránke obe polia na hlavné heslo.
    await tester.pumpWidget(const ChameoApp());
    await tester.pumpAndSettle();
    final fields = find.descendant(
      of: find.byType(EncryptPage),
      matching: find.byType(TextField),
    );
    expect(fields, findsNWidgets(3));
    await tester.enterText(fields.at(0), 'tajne');
    await tester.enterText(fields.at(1), 'hlavne1');
    await tester.enterText(fields.at(2), 'hlavne2');

    final button = find.byKey(const Key('encrypt-button'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pump();
    expect(find.text('Hlavné heslá sa nezhodujú.'), findsOneWidget);
  });

  testWidgets('nastavenia sa prejavia (vzhľad, schránka, hlavné heslo)', (tester) async {
    final settings = SettingsController(const AppSettings(), persist: false);
    await tester.pumpWidget(ChameoApp(settings: settings));
    await tester.pumpAndSettle();
    await openSettings(tester, wide: false);

    await tapVisible(tester, find.text('Oceán'));
    expect(settings.value.palette, ChameoPalette.ocean);

    await tapVisible(tester, find.text('Podľa systému'));
    expect(settings.value.mode, AppearanceMode.system);

    await tapVisible(tester, find.byKey(const Key('amoled-switch')));
    expect(settings.value.amoled, isTrue);

    final sixty = find.text('60 s');
    await tester.scrollUntilVisible(sixty, 200, scrollable: settingsScroll());
    await tester.tap(sixty);
    await tester.pumpAndSettle();
    expect(settings.value.clipboardSeconds, 60);

    final clipboardSwitch = find.descendant(
      of: find.byKey(const Key('clipboard-switch')),
      matching: find.byType(Switch),
    );
    await tapVisible(tester, clipboardSwitch);
    expect(settings.value.clipboardAutoClear, isFalse);

    final rememberRow = find.byKey(const Key('remember-switch'));
    await tester.scrollUntilVisible(rememberRow, 200, scrollable: settingsScroll());
    // Celý riadok funguje ako prepínač.
    await tapVisible(tester, find.text('Pamätať, kým je Chameo otvorené'));
    expect(settings.value.rememberMaster, isFalse);
  });
}
