import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';

import 'src/clipboard_guard.dart';
import 'src/master_vault.dart';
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
  const ChameoApp({super.key, this.settings});

  final SettingsController? settings;

  @override
  State<ChameoApp> createState() => _ChameoAppState();
}

class _ChameoAppState extends State<ChameoApp> {
  final _clipboard = ClipboardGuard();
  final _vault = MasterPasswordVault();
  late final SettingsController _settings =
      widget.settings ?? SettingsController(const AppSettings(), persist: false);
  late final AppLifecycleListener _lifecycle;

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
      // Pri zatváraní okna na počítači schránku vyčisti a heslo zabudni hneď.
      onExitRequested: () async {
        _vault.forget();
        if (_clipboard.isActive) await _clipboard.clearNow();
        return AppExitResponse.exit;
      },
    );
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
            title: 'Chameo',
            debugShowCheckedModeBanner: false,
            theme: buildTheme(ChameoColors.build(s.palette, SurfaceStyle.light)),
            darkTheme: buildTheme(
              ChameoColors.build(s.palette, s.amoled ? SurfaceStyle.amoled : SurfaceStyle.dark),
            ),
            themeMode: s.themeMode,
            themeAnimationDuration: const Duration(milliseconds: 450),
            home: HomeShell(clipboard: _clipboard, vault: _vault),
          );
        },
      ),
    );
  }
}
