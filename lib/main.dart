import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'src/clipboard_guard.dart';
import 'src/l10n.dart';
import 'src/master_vault.dart';
import 'src/platform_bridge.dart';
import 'src/settings.dart';
import 'src/ui/shell.dart';
import 'src/ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = await SettingsStore.load();
  runApp(ChameoApp(settings: SettingsController(settings)));
}

class ChameoApp extends StatefulWidget {
  /// [settings] = uložené nastavenia. Bez nich (napr. v testoch) predvolené
  /// a nič sa neukladá.
  const ChameoApp({super.key, this.settings, this.incoming});

  final SettingsController? settings;

  /// Len pre testy: náhrada za zdieľanie z Androidu a menu v lište.
  final ValueNotifier<IncomingRequest?>? incoming;

  @override
  State<ChameoApp> createState() => _ChameoAppState();
}

class _ChameoAppState extends State<ChameoApp> {
  final _clipboard = ClipboardGuard();
  final _vault = MasterPasswordVault();
  late final SettingsController _settings =
      widget.settings ?? SettingsController(const AppSettings(), persist: false);
  late final AppLifecycleListener _lifecycle;

  /// Zdieľaný text, dlaždica alebo menu v lište – spracuje ich HomeShell.
  late final ValueNotifier<IncomingRequest?> _incoming =
      widget.incoming ?? ValueNotifier<IncomingRequest?>(null);

  bool _quitting = false;
  bool _trayNoticeShown = false;

  @override
  void initState() {
    super.initState();
    _settings.addListener(_applySettings);
    _applySettings();
    _lifecycle = AppLifecycleListener(
      // Na iOS appka v pozadí nebeží – po návrate hneď skontroluj odpočty.
      onResume: () {
        _clipboard.checkDeadline();
        _vault.checkDeadline();
      },
      onExitRequested: _onExitRequested,
    );

    AndroidIncoming.listen((request) => _incoming.value = request);
    AndroidIncoming.take().then((request) {
      if (request != null && mounted) _incoming.value = request;
    });
    WindowsTray.listen(
      onOpen: (page) => _incoming.value = IncomingRequest(page: page ?? 'show'),
      onQuit: _quitFromTray,
    );
  }

  /// Zatvorenie okna na počítači.
  Future<AppExitResponse> _onExitRequested() async {
    if (WindowsTray.supported && _settings.value.closeToTray && !_quitting) {
      final hidden = await WindowsTray.hideWindow(showNotice: !_trayNoticeShown);
      if (hidden) {
        _trayNoticeShown = true;
        // „Zabudnúť až pri zatvorení“: skrytie okna berieme ako zatvorenie.
        if (_settings.value.forgetAfter == null) _vault.forget();
        return AppExitResponse.cancel;
      }
    }
    await _wipeBeforeExit();
    return AppExitResponse.exit;
  }

  Future<void> _quitFromTray() async {
    _quitting = true;
    await _wipeBeforeExit();
    await WindowsTray.quit();
  }

  /// Pri ukončení schránku vyčisti a hlavné heslo zabudni hneď.
  Future<void> _wipeBeforeExit() async {
    _vault.forget();
    if (_clipboard.isActive) await _clipboard.clearNow();
  }

  void _applySettings() {
    final s = _settings.value;
    _clipboard.configure(enabled: s.clipboardAutoClear, clearAfter: s.clipboardDuration);
    _vault.configure(enabled: s.rememberMaster, forgetAfter: s.forgetAfter);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _settings.removeListener(_applySettings);
    if (widget.incoming == null) _incoming.dispose();
    _vault.dispose();
    _clipboard.dispose();
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SettingsScope(
      controller: _settings,
      child: ListenableBuilder(
        listenable: _settings,
        builder: (context, _) {
          final s = _settings.value;
          return MaterialApp(
            onGenerateTitle: (context) => 'Chameo',
            debugShowCheckedModeBanner: false,
            locale: localeFor(s.language),
            supportedLocales: supportedLocales,
            localeListResolutionCallback: (preferred, _) => resolveLocale(preferred),
            localizationsDelegates: const [
              SDelegate(),
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: buildTheme(ChameoColors.build(s.palette, SurfaceStyle.light)),
            darkTheme: buildTheme(
              ChameoColors.build(s.palette, s.amoled ? SurfaceStyle.amoled : SurfaceStyle.dark),
            ),
            themeMode: s.themeMode,
            themeAnimationDuration: const Duration(milliseconds: 450),
            home: HomeShell(clipboard: _clipboard, vault: _vault, incoming: _incoming),
          );
        },
      ),
    );
  }
}
