import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../clipboard_guard.dart';
import '../crypto_runner.dart';
import '../l10n.dart';
import '../master_vault.dart';
import '../platform_bridge.dart';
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

  bool get _isWindows => !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
  bool get _isDesktop =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.linux);

  @override
  Widget build(BuildContext context) {
    final controller = SettingsScope.of(context);
    final s = controller.value;
    final c = context.colors;
    final t = S.of(context);

    void apply(AppSettings next) => controller.update(next);

    return PageScroll(
      children: [
        PageHeader(title: t.navSettings, subtitle: t.settingsSubtitle),
        SectionCard(
          title: t.appearance,
          icon: Icons.palette_rounded,
          accent: c.pink,
          children: const [AppearanceSection()],
        ),
        SectionCard(
          title: t.language,
          icon: Icons.translate_rounded,
          accent: c.teal,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final language in AppLanguage.values)
                  ChoiceChipButton(
                    key: Key('language-${language.name}'),
                    label: switch (language) {
                      AppLanguage.system => t.languageSystem,
                      AppLanguage.sk => 'Slovenčina',
                      AppLanguage.en => 'English',
                    },
                    selected: s.language == language,
                    onTap: () => apply(s.copyWith(language: language)),
                  ),
              ],
            ),
          ],
        ),
        SectionCard(
          title: t.clipboard,
          icon: Icons.content_paste_rounded,
          accent: c.coral,
          children: [
            SwitchRow(
              key: const Key('clipboard-switch'),
              title: t.clipboardAutoClear,
              subtitle: s.clipboardAutoClear ? t.clipboardAutoClearOn : t.clipboardAutoClearOff,
              value: s.clipboardAutoClear,
              onChanged: (v) => apply(s.copyWith(clipboardAutoClear: v)),
            ),
            const SizedBox(height: 16),
            SectionLabel(t.clearAfter),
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
          title: t.masterPassword,
          icon: Icons.shield_rounded,
          accent: c.teal,
          children: [
            SwitchRow(
              key: const Key('remember-switch'),
              title: t.rememberMaster,
              subtitle: t.rememberMasterHint,
              value: s.rememberMaster,
              onChanged: (v) => apply(s.copyWith(rememberMaster: v)),
            ),
            const SizedBox(height: 16),
            SectionLabel(t.forgetAfterIdle),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final minutes in AppSettings.forgetChoices)
                  ChoiceChipButton(
                    label: t.forgetChoice(minutes),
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
        if (_isDesktop)
          SectionCard(
            title: t.desktop,
            icon: Icons.desktop_windows_rounded,
            accent: c.primary,
            children: [
              if (_isWindows) ...[
                SwitchRow(
                  key: const Key('tray-switch'),
                  title: t.closeToTray,
                  subtitle: t.closeToTrayHint,
                  value: s.closeToTray,
                  onChanged: (v) => apply(s.copyWith(closeToTray: v)),
                ),
                const SizedBox(height: 16),
              ],
              SectionLabel(t.shortcuts),
              const SizedBox(height: 10),
              for (final (key, label) in [
                ('E', t.navEncrypt),
                ('D', t.navDecrypt),
                ('G', t.navGenerator),
                (',', t.navSettings),
              ])
                _ShortcutRow(keys: shortcutLabel(key), label: label),
            ],
          ),
        SectionCard(
          title: t.updates,
          icon: Icons.system_update_rounded,
          children: [_UpdateSection(vault: vault, clipboard: clipboard)],
        ),
        SectionCard(
          title: t.about,
          icon: Icons.info_outline_rounded,
          accent: c.success,
          children: [
            Text(
              'Chameo $appVersion · Argon2id + AES-256-GCM · offline',
              style: TextStyle(color: c.textMuted),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              children: [
                TextButton(
                  onPressed: () => showAboutChameo(context),
                  style: TextButton.styleFrom(foregroundColor: c.accentText, padding: EdgeInsets.zero),
                  child: Text(t.howChameoWorks),
                ),
                TextButton(
                  key: const Key('whats-new-button'),
                  onPressed: () => showWhatsNew(context),
                  style: TextButton.styleFrom(foregroundColor: c.accentText, padding: EdgeInsets.zero),
                  child: Text(t.whatsNew),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _ShortcutRow extends StatelessWidget {
  const _ShortcutRow({required this.keys, required this.label});

  final String keys;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            constraints: const BoxConstraints(minWidth: 64),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: c.input,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: c.outline),
            ),
            child: Text(
              keys,
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: kMono, fontSize: 12.5, color: c.text),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: TextStyle(color: c.textMuted))),
        ],
      ),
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
    final t = S.of(context);
    final has = vault.hasPassword;
    final text = has
        ? t.vaultHas
        : enabled
            ? t.vaultEmpty
            : t.vaultOff;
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
              child: Text(t.forget),
            )
          else if (enabled)
            TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => _SetMasterDialog(vault: vault),
              ),
              style: TextButton.styleFrom(foregroundColor: c.accentText),
              child: Text(t.setNow),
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
    final t = S.of(context);
    if (_first.text.isEmpty) {
      setState(() => _error = t.enterMasterPassword);
      return;
    }
    if (_first.text != _second.text) {
      setState(() => _error = t.passwordsDontMatch);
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
    final t = S.of(context);
    return AlertDialog(
      backgroundColor: c.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(t.setMasterTitle, style: TextStyle(fontWeight: FontWeight.w800, color: c.text)),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t.setMasterBody,
                style: TextStyle(color: c.textMuted, height: 1.4),
              ),
              const SizedBox(height: 16),
              SecretField(controller: _first, label: t.masterPassword),
              const SizedBox(height: 12),
              SecretField(
                controller: _second,
                label: t.repeatMasterPassword,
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
          child: Text(t.cancel),
        ),
        TextButton(
          onPressed: _save,
          style: TextButton.styleFrom(foregroundColor: c.accentText),
          child: Text(t.remember),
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
    final t = S.of(context);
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
          _message = t.noRelease;
        } else if (Updater.isNewer(release.version, appVersion)) {
          _release = release;
        } else {
          _message = t.upToDate(appVersion);
        }
      });
    } on UpdateException catch (e) {
      if (mounted) setState(() => _message = t.updateError(e));
    } catch (_) {
      if (mounted) setState(() => _message = t.updateCheckFailed);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _install(ReleaseInfo release) async {
    final t = S.of(context);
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
        await WindowsTray.remove();
        await Updater.runWindowsInstaller(target);
        exit(0);
      } else if (_isAndroid && apkUrl != null) {
        await Updater.openInBrowser(apkUrl);
        if (mounted) {
          showAppSnack(context, t.apkDownloading);
        }
      } else {
        await Updater.openInBrowser(release.pageUrl);
      }
    } on UpdateException catch (e) {
      if (mounted) setState(() => _message = t.updateError(e));
    } catch (_) {
      if (mounted) setState(() => _message = t.updateFailed);
    } finally {
      if (mounted && _progress != null && _progress! >= 1) setState(() => _progress = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = S.of(context);
    if (!Updater.available) {
      return Text(
        t.localBuild(appVersion),
        style: TextStyle(color: c.textMuted, height: 1.4),
      );
    }
    final release = _release;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          t.installedVersion(appVersion),
          style: TextStyle(color: c.textMuted, height: 1.4),
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: SoftButton(
            key: const Key('check-updates'),
            label: _checking ? t.checking : t.checkUpdates,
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
                  t.versionAvailable(release.version),
                  style: TextStyle(fontWeight: FontWeight.w700, color: c.text, fontSize: 15),
                ),
                const SizedBox(height: 12),
                if (_progress != null) ...[
                  AppProgressBar(value: _progress!),
                  const SizedBox(height: 8),
                  Text(
                    t.downloading((_progress! * 100).round()),
                    style: TextStyle(color: c.textMuted, fontSize: 13),
                  ),
                ] else
                  GradientButton(
                    label: _isWindows && release.windowsInstallerUrl != null
                        ? t.downloadAndInstall
                        : t.download,
                    icon: Icons.download_rounded,
                    onPressed: () => _install(release),
                  ),
              ],
            ),
          ),
        ],
        if (_isAndroid) ...[
          const SizedBox(height: 18),
          Divider(height: 1, color: c.outline),
          const SizedBox(height: 16),
          Text(t.obtainiumTitle, style: TextStyle(fontWeight: FontWeight.w700, color: c.text)),
          const SizedBox(height: 4),
          Text(t.obtainiumBody, style: TextStyle(color: c.textMuted, fontSize: 13, height: 1.4)),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: SoftButton(
              key: const Key('obtainium'),
              label: t.addToObtainium,
              icon: Icons.add_to_home_screen_rounded,
              onPressed: () => Updater.openInBrowser(obtainiumAddUrl),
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
    final t = S.of(context);
    return AlertDialog(
      backgroundColor: c.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(t.installQuestion(version), style: TextStyle(fontWeight: FontWeight.w800, color: c.text)),
      content: Text(
        t.installBody,
        style: TextStyle(color: c.textMuted, height: 1.4),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(foregroundColor: c.textMuted),
          child: Text(t.later),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(foregroundColor: c.accentText),
          child: Text(t.install),
        ),
      ],
    );
  }
}
