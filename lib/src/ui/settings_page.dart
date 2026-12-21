import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../clipboard_guard.dart';
import '../crypto_runner.dart';
import '../master_vault.dart';
import '../settings.dart';
import '../updater.dart';
import '../vault_crypto.dart';
import 'about.dart';
import 'appearance.dart';
import 'components.dart';
import 'theme.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.vault, required this.clipboard});

  final MasterPasswordVault vault;
  final ClipboardGuard clipboard;

  @override
  Widget build(BuildContext context) {
    final controller = SettingsScope.of(context);
    final s = controller.value;
    final c = context.colors;

    void apply(AppSettings next) => controller.update(next);

    return PageScroll(
      children: [
        const PageHeader(
          title: 'Nastavenia',
          subtitle: 'Na disk sa ukladajú len tieto nastavenia – nikdy heslá.',
        ),
        SectionCard(
          title: 'Vzhľad',
          icon: Icons.palette_rounded,
          accent: c.pink,
          children: const [AppearanceSection()],
        ),
        SectionCard(
          title: 'Schránka',
          icon: Icons.content_paste_rounded,
          accent: c.coral,
          children: [
            SwitchRow(
              key: const Key('clipboard-switch'),
              title: 'Automaticky mazať schránku',
              subtitle: s.clipboardAutoClear
                  ? 'Skopírované heslo sa zo schránky po čase vymaže.'
                  : 'Skopírované heslá zostanú v schránke, kým ich neprepíšeš.',
              value: s.clipboardAutoClear,
              onChanged: (v) => apply(s.copyWith(clipboardAutoClear: v)),
            ),
            const SizedBox(height: 16),
            const SectionLabel('Vymazať po'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final seconds in AppSettings.clipboardChoices)
                  ChoiceChipButton(
                    label: '$seconds s',
                    selected: s.clipboardSeconds == seconds,
                    onTap: s.clipboardAutoClear
                        ? () => apply(s.copyWith(clipboardSeconds: seconds))
                        : null,
                  ),
              ],
            ),
          ],
        ),
        SectionCard(
          title: 'Hlavné heslo',
          icon: Icons.shield_rounded,
          accent: c.teal,
          children: [
            SwitchRow(
              key: const Key('remember-switch'),
              title: 'Pamätať, kým je Chameo otvorené',
              subtitle: 'Len v pamäti zariadenia, nikam sa neukladá. Po zatvorení appky zmizne.',
              value: s.rememberMaster,
              onChanged: (v) => apply(s.copyWith(rememberMaster: v)),
            ),
            const SizedBox(height: 16),
            const SectionLabel('Zabudnúť po nečinnosti'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final minutes in AppSettings.forgetChoices)
                  ChoiceChipButton(
                    label: switch (minutes) {
                      0 => 'Až pri zatvorení',
                      60 => '1 hodine',
                      _ => '$minutes min',
                    },
                    selected: s.forgetAfterMinutes == minutes,
                    onTap: s.rememberMaster
                        ? () => apply(s.copyWith(forgetAfterMinutes: minutes))
                        : null,
                  ),
              ],
            ),
            const SizedBox(height: 16),
            ListenableBuilder(
              listenable: vault,
              builder: (context, _) => _VaultStatus(vault: vault, enabled: s.rememberMaster),
            ),
          ],
        ),
        SectionCard(
          title: 'Aktualizácie',
          icon: Icons.system_update_rounded,
          children: [_UpdateSection(vault: vault, clipboard: clipboard)],
        ),
        SectionCard(
          title: 'O aplikácii',
          icon: Icons.info_outline_rounded,
          accent: c.success,
          children: [
            Text(
              'Chameo $appVersion · Argon2id + AES-256-GCM · offline',
              style: TextStyle(color: c.textMuted),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => showAboutChameo(context),
                style: TextButton.styleFrom(foregroundColor: c.accentText, padding: EdgeInsets.zero),
                child: const Text('Ako funguje Chameo'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Riadok s popisom a prepínačom.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final toggle = onChanged;
    // Prepína sa ťuknutím kamkoľvek na riadok, nielen na samotný prepínač.
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: toggle == null ? null : () => toggle(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontWeight: FontWeight.w600, color: c.text)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(fontSize: 12.5, color: c.textMuted, height: 1.35)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch(
              value: value,
              onChanged: onChanged,
              thumbColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.selected) ? Colors.white : c.textMuted,
              ),
              trackColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.selected) ? c.primary : c.input,
              ),
              trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
            ),
          ],
        ),
      ),
    );
  }
}

class _VaultStatus extends StatelessWidget {
  const _VaultStatus({required this.vault, required this.enabled});

  final MasterPasswordVault vault;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final has = vault.hasPassword;
    final text = has
        ? 'Hlavné heslo je teraz zapamätané.'
        : enabled
            ? 'Zapamätá sa po prvom šifrovaní alebo dešifrovaní, alebo ho nastav teraz.'
            : 'Vypnuté – hlavné heslo zadávaš zakaždým.';
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(color: c.input, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Icon(
            has ? Icons.verified_user_rounded : Icons.lock_open_rounded,
            color: has ? c.success : c.textMuted,
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: TextStyle(color: c.text, fontSize: 13.5))),
          if (has)
            TextButton(
              onPressed: vault.forget,
              style: TextButton.styleFrom(foregroundColor: c.accentText),
              child: const Text('Zabudnúť'),
            )
          else if (enabled)
            TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => _SetMasterDialog(vault: vault),
              ),
              style: TextButton.styleFrom(foregroundColor: c.accentText),
              child: const Text('Nastaviť'),
            ),
        ],
      ),
    );
  }
}

class _SetMasterDialog extends StatefulWidget {
  const _SetMasterDialog({required this.vault});

  final MasterPasswordVault vault;

  @override
  State<_SetMasterDialog> createState() => _SetMasterDialogState();
}

class _SetMasterDialogState extends State<_SetMasterDialog> {
  final _first = TextEditingController();
  final _second = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _first.clear();
    _second.clear();
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  void _save() {
    if (_first.text.isEmpty) {
      setState(() => _error = 'Zadaj hlavné heslo.');
      return;
    }
    if (_first.text != _second.text) {
      setState(() => _error = 'Heslá sa nezhodujú.');
      return;
    }
    final bytes = masterBytes(_first.text);
    widget.vault.remember(bytes);
    wipeBytes(bytes);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AlertDialog(
      backgroundColor: c.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text('Nastaviť hlavné heslo', style: TextStyle(fontWeight: FontWeight.w800, color: c.text)),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Chameo si ho zapamätá len v pamäti, kým je otvorené. Ak je iné ako to, '
                'ktorým sú heslá zašifrované, dešifrovanie zlyhá.',
                style: TextStyle(color: c.textMuted, height: 1.4),
              ),
              const SizedBox(height: 16),
              SecretField(controller: _first, label: 'Hlavné heslo'),
              const SizedBox(height: 12),
              SecretField(
                controller: _second,
                label: 'Zopakuj hlavné heslo',
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _save(),
              ),
              if (_error != null) ErrorBanner(_error!),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: c.textMuted),
          child: const Text('Zrušiť'),
        ),
        TextButton(
          onPressed: _save,
          style: TextButton.styleFrom(foregroundColor: c.accentText),
          child: const Text('Zapamätať'),
        ),
      ],
    );
  }
}

class _UpdateSection extends StatefulWidget {
  const _UpdateSection({required this.vault, required this.clipboard});

  final MasterPasswordVault vault;
  final ClipboardGuard clipboard;

  @override
  State<_UpdateSection> createState() => _UpdateSectionState();
}

class _UpdateSectionState extends State<_UpdateSection> {
  bool _checking = false;
  String? _message;
  ReleaseInfo? _release;
  double? _progress;

  bool get _isWindows => !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
  bool get _isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _message = null;
      _release = null;
    });
    try {
      final release = await Updater.fetchLatest();
      if (!mounted) return;
      setState(() {
        if (release == null) {
          _message = 'Zatiaľ nie je zverejnená žiadna verzia.';
        } else if (Updater.isNewer(release.version, appVersion)) {
          _release = release;
        } else {
          _message = 'Máš najnovšiu verziu ($appVersion).';
        }
      });
    } on UpdateException catch (e) {
      if (mounted) setState(() => _message = e.message);
    } catch (_) {
      if (mounted) setState(() => _message = 'Kontrola aktualizácií zlyhala.');
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _install(ReleaseInfo release) async {
    final installerUrl = release.windowsInstallerUrl;
    final apkUrl = release.androidApkUrl;
    try {
      if (_isWindows && installerUrl != null) {
        setState(() => _progress = 0);
        final target = File(
          '${Directory.systemTemp.path}${Platform.pathSeparator}Chameo-Setup-${release.version}.exe',
        );
        await Updater.download(
          installerUrl,
          target,
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
        );
        if (!mounted) return;
        final go = await showDialog<bool>(
          context: context,
          builder: (context) => _ConfirmInstallDialog(version: release.version),
        );
        if (go != true) {
          if (mounted) setState(() => _progress = null);
          return;
        }
        if (widget.clipboard.isActive) await widget.clipboard.clearNow();
        widget.vault.forget();
        await Updater.runWindowsInstaller(target);
        exit(0);
      } else if (_isAndroid && apkUrl != null) {
        await Updater.openInBrowser(apkUrl);
        if (mounted) {
          showAppSnack(context, 'APK sa sťahuje v prehliadači – po stiahnutí ho otvor a nainštaluj.');
        }
      } else {
        await Updater.openInBrowser(release.pageUrl);
      }
    } on UpdateException catch (e) {
      if (mounted) setState(() => _message = e.message);
    } catch (_) {
      if (mounted) setState(() => _message = 'Aktualizácia zlyhala. Stiahni ju ručne z GitHubu.');
    } finally {
      if (mounted && _progress != null && _progress! >= 1) setState(() => _progress = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!Updater.available) {
      return Text(
        'Kontrola aktualizácií funguje vo verzii stiahnutej z GitHubu. Táto verzia '
        '($appVersion) bola zostavená lokálne.',
        style: TextStyle(color: c.textMuted, height: 1.4),
      );
    }
    final release = _release;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Nainštalovaná verzia $appVersion. Na internet sa Chameo pripojí len po stlačení tlačidla.',
          style: TextStyle(color: c.textMuted, height: 1.4),
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: SoftButton(
            key: const Key('check-updates'),
            label: _checking ? 'Kontrolujem…' : 'Skontrolovať aktualizácie',
            icon: Icons.refresh_rounded,
            onPressed: _checking ? null : _check,
          ),
        ),
        if (_message != null) ...[
          const SizedBox(height: 12),
          Text(_message!, style: TextStyle(color: c.text)),
        ],
        if (release != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: c.primary.withAlpha(c.isDark ? 40 : 24),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.primary.withAlpha(90)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Je dostupná verzia ${release.version}',
                  style: TextStyle(fontWeight: FontWeight.w700, color: c.text, fontSize: 15),
                ),
                const SizedBox(height: 12),
                if (_progress != null) ...[
                  AppProgressBar(value: _progress!),
                  const SizedBox(height: 8),
                  Text(
                    'Sťahujem… ${(_progress! * 100).round()} %',
                    style: TextStyle(color: c.textMuted, fontSize: 13),
                  ),
                ] else
                  GradientButton(
                    label: _isWindows && release.windowsInstallerUrl != null
                        ? 'Stiahnuť a nainštalovať'
                        : 'Stiahnuť',
                    icon: Icons.download_rounded,
                    onPressed: () => _install(release),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ConfirmInstallDialog extends StatelessWidget {
  const _ConfirmInstallDialog({required this.version});

  final String version;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AlertDialog(
      backgroundColor: c.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text('Nainštalovať $version?', style: TextStyle(fontWeight: FontWeight.w800, color: c.text)),
      content: Text(
        'Chameo sa zavrie, nainštaluje sa nová verzia a znova sa otvorí. '
        'Zapamätané hlavné heslo sa zabudne a schránka sa vymaže.',
        style: TextStyle(color: c.textMuted, height: 1.4),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(foregroundColor: c.textMuted),
          child: const Text('Neskôr'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(foregroundColor: c.accentText),
          child: const Text('Nainštalovať'),
        ),
      ],
    );
  }
}
