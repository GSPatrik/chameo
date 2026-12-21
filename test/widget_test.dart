import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chameo/main.dart';
import 'package:chameo/src/l10n.dart';
import 'package:chameo/src/platform_bridge.dart';
import 'package:chameo/src/settings.dart';
import 'package:chameo/src/ui/decrypt_page.dart';
import 'package:chameo/src/ui/encrypt_page.dart';
import 'package:chameo/src/ui/settings_page.dart';
import 'package:chameo/src/ui/theme.dart';
import 'package:chameo/src/updater.dart';

const _vector = 'AQABAgMEBQYHCAkKCwwNDg+goaKjpKWmp6ipqqufWzKwICFZgnqyFrleq77ssOWh5213+71q'
    'ewTNulRzxtuDbvqgKMW57nUHkYmefRNqlXo=';

/// Nastavenia pre testy: slovenčina, nič sa neukladá.
SettingsController slovak([AppSettings settings = const AppSettings(language: AppLanguage.sk)]) =>
    SettingsController(settings, persist: false);

/// Scroll stránky Nastavenia (nie bočný panel ani iné stránky).
Finder settingsScroll() => find
    .descendant(of: find.byType(SettingsPage), matching: find.byType(Scrollable))
    .first;

/// Posunie na prvok a ťukne naň (časť nastavení je pod okrajom obrazovky).
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Otvorí nastavenia: na mobile ozubené koliesko (nová obrazovka),
/// na počítači položka v menu.
Future<void> openSettings(WidgetTester tester, {required bool wide, String label = 'Nastavenia'}) async {
  if (wide) {
    await tester.tap(find.text(label));
  } else {
    await tester.tap(find.byTooltip(label));
  }
  await tester.pumpAndSettle();
}

Finder textFieldsOf(Type page) =>
    find.descendant(of: find.byType(page), matching: find.byType(TextField));

void main() {
  // Rozloženie musí vyjsť bez pretečenia na mobile, tablete aj počítači.
  for (final size in const [Size(400, 800), Size(1000, 760), Size(1440, 900)]) {
    testWidgets('rozloženie ${size.width.toInt()}×${size.height.toInt()}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final wide = size.width >= Breakpoints.wide;

      await tester.pumpWidget(ChameoApp(settings: slovak()));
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
        // pageBack() hľadá anglický popis „Back“ – appka je po slovensky.
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.text('Dešifruj heslo'), findsOneWidget);
      }
    });
  }

  testWidgets('anglická verzia a prepnutie jazyka v nastaveniach', (tester) async {
    final settings = SettingsController(const AppSettings(language: AppLanguage.en), persist: false);
    await tester.pumpWidget(ChameoApp(settings: settings));
    await tester.pumpAndSettle();
    expect(find.text('Encrypt a password'), findsOneWidget);
    expect(find.text('Generator'), findsOneWidget);

    await openSettings(tester, wide: false, label: 'Settings');
    expect(find.text('Clipboard'), findsWidgets);
    await tapVisible(tester, find.byKey(const Key('language-sk')));
    expect(settings.value.language, AppLanguage.sk);
    expect(find.text('Schránka'), findsWidgets);
  });

  testWidgets('jazyk podľa systému: slovenské zariadenie = slovenčina', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('sk', 'SK')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(const ChameoApp());
    await tester.pumpAndSettle();
    expect(find.text('Zašifruj heslo'), findsOneWidget);
  });

  testWidgets('nezhodné hlavné heslá ukážu chybu', (tester) async {
    // Bez zapamätaného hesla sú na stránke obe polia na hlavné heslo.
    await tester.pumpWidget(ChameoApp(settings: slovak()));
    await tester.pumpAndSettle();
    final fields = textFieldsOf(EncryptPage);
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
    final settings = slovak();
    await tester.pumpWidget(ChameoApp(settings: settings));
    await tester.pumpAndSettle();
    await openSettings(tester, wide: false);

    await tapVisible(tester, find.text('Oceán'));
    expect(settings.value.palette, ChameoPalette.ocean);

    // „Podľa systému“ je aj pri jazyku – prvé je režim vzhľadu.
    await tapVisible(tester, find.text('Podľa systému').first);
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

  testWidgets('zdieľaný text: zašifrovaný → dešifrovanie, iný → šifrovanie', (tester) async {
    final incoming = ValueNotifier<IncomingRequest?>(null);
    addTearDown(incoming.dispose);
    await tester.pumpWidget(ChameoApp(settings: slovak(), incoming: incoming));
    await tester.pumpAndSettle();

    incoming.value = const IncomingRequest(text: _vector);
    await tester.pumpAndSettle();
    expect(find.text('Dešifruj heslo'), findsOneWidget);
    expect(tester.widget<TextField>(textFieldsOf(DecryptPage).first).controller!.text, _vector);
    expect(find.text('Vložené zo zdieľania.'), findsOneWidget);

    incoming.value = const IncomingRequest(text: 'moje-heslo');
    await tester.pumpAndSettle();
    expect(find.text('Zašifruj heslo'), findsOneWidget);
    expect(tester.widget<TextField>(textFieldsOf(EncryptPage).first).controller!.text, 'moje-heslo');

    // Dlaždica v rýchlych nastaveniach / menu v lište.
    incoming.value = const IncomingRequest(page: 'generator');
    await tester.pumpAndSettle();
    expect(find.text('Generátor hesiel'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('klávesové skratky Ctrl+D, Ctrl+G, Ctrl+, a Ctrl+E', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChameoApp(settings: slovak()));
    await tester.pumpAndSettle();

    Future<void> ctrl(LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
    }

    await ctrl(LogicalKeyboardKey.keyD);
    expect(find.text('Dešifruj heslo'), findsOneWidget);
    await ctrl(LogicalKeyboardKey.keyG);
    expect(find.text('Generátor hesiel'), findsOneWidget);
    await ctrl(LogicalKeyboardKey.comma);
    expect(find.text(S.sk.settingsSubtitle), findsOneWidget);
    await ctrl(LogicalKeyboardKey.keyE);
    expect(find.text('Zašifruj heslo'), findsOneWidget);
  });

  testWidgets('po aktualizácii sa raz ukáže „Čo je nové“', (tester) async {
    final settings = slovak(const AppSettings(language: AppLanguage.sk, lastSeenVersion: ''));
    await tester.pumpWidget(ChameoApp(settings: settings));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('whats-new')), findsOneWidget);
    expect(settings.value.lastSeenVersion, appVersion);

    await tester.tap(find.text('Super'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('whats-new')), findsNothing);
  });

  testWidgets('pri prvom spustení sa „Čo je nové“ neukáže', (tester) async {
    final settings = slovak();
    await tester.pumpWidget(ChameoApp(settings: settings));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('whats-new')), findsNothing);
    expect(settings.value.lastSeenVersion, appVersion);
  });
}
