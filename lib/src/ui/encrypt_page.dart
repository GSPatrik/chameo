import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../clipboard_guard.dart';
import '../crypto_runner.dart';
import '../l10n.dart';
import '../master_vault.dart';
import '../password_generator.dart';
import '../vault_crypto.dart';
import 'components.dart';
import 'theme.dart';

class EncryptPage extends StatefulWidget {
  const EncryptPage({
    super.key,
    required this.clipboard,
    required this.vault,
    required this.secretController,
  });

  final ClipboardGuard clipboard;
  final MasterPasswordVault vault;

  /// Patrí shellu, aby doň mohol generátor vložiť heslo.
  final TextEditingController secretController;

  @override
  State<EncryptPage> createState() => _EncryptPageState();
}

class _EncryptPageState extends State<EncryptPage> {
  final _master = TextEditingController();
  final _masterAgain = TextEditingController();
  late final AppLifecycleListener _lifecycle;

  bool _busy = false;
  String? _result;
  String? _error;

  TextEditingController get _secret => widget.secretController;
  MasterPasswordVault get _vault => widget.vault;

  @override
  void initState() {
    super.initState();
    // Keď appka zmizne z obrazovky, zahodíme text z polí. Zašifrovaný
    // výsledok nie je tajný, ten necháme. Zapamätané hlavné heslo spravuje
    // MasterPasswordVault (podľa nastavení).
    _lifecycle = AppLifecycleListener(onHide: _wipeSecrets);
  }

  void _wipeSecrets() {
    _secret.clear();
    _master.clear();
    _masterAgain.clear();
  }

  void _clearAll() {
    _wipeSecrets();
    setState(() {
      _result = null;
      _error = null;
    });
  }

  void _quickGenerate() {
    _secret.text = PasswordGenerator.generate(const GeneratorOptions());
    showAppSnack(context, S.of(context).generatedStrong);
  }

  Future<void> _encrypt() async {
    FocusScope.of(context).unfocus();
    final s = S.of(context);
    final remembered = _vault.hasPassword;
    final String? problem;
    if (_secret.text.isEmpty) {
      problem = s.enterSecret;
    } else if (!remembered && _master.text.isEmpty) {
      problem = s.enterMasterPassword;
    } else if (!remembered && _master.text != _masterAgain.text) {
      problem = s.mastersDontMatch;
    } else {
      problem = null;
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }

    // Heslo pre šifrovanie: zo zapamätaného, alebo z polí.
    Uint8List? typed;
    final Uint8List forCrypto;
    if (remembered) {
      final fromVault = _vault.take();
      if (fromVault == null) {
        setState(() => _error = s.masterExpired);
        return;
      }
      forCrypto = fromVault;
    } else {
      typed = masterBytes(_master.text);
      forCrypto = Uint8List.fromList(typed);
    }

    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await encryptInBackground(
        plaintext: _secret.text,
        masterPassword: forCrypto,
      );
      if (!mounted) return;
      // Ak je pamätanie zapnuté, ďalej už heslo zadávať netreba.
      if (typed != null) _vault.remember(typed);
      _wipeSecrets();
      setState(() => _result = result);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = s.vaultError(e));
    } finally {
      if (typed != null) wipeBytes(typed);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _master.clear();
    _masterAgain.clear();
    _master.dispose();
    _masterAgain.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = S.of(context);
    return PageScroll(
      children: [
        PageHeader(title: s.encryptTitle, subtitle: s.encryptSubtitle),
        SectionCard(
          title: s.whatToEncrypt,
          icon: Icons.key_rounded,
          accent: c.teal,
          children: [
            SecretField(
              controller: _secret,
              label: s.password,
              enabled: !_busy,
              extraAction: IconButton(
                tooltip: s.generateStrong,
                icon: const Icon(Icons.casino_rounded),
                color: c.accentText,
                onPressed: _busy ? null : _quickGenerate,
              ),
            ),
          ],
        ),
        SectionCard(
          title: s.masterPassword,
          icon: Icons.shield_rounded,
          accent: c.coral,
          children: [
            ListenableBuilder(
              listenable: _vault,
              builder: (context, _) {
                if (_vault.hasPassword) {
                  return RememberedMasterTile(onForget: _vault.forget);
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SecretField(
                      controller: _master,
                      label: s.masterPassword,
                      helperText: s.masterHelper,
                      enabled: !_busy,
                    ),
                    const SizedBox(height: 14),
                    SecretField(
                      controller: _masterAgain,
                      label: s.repeatMasterPassword,
                      enabled: !_busy,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _encrypt(),
                    ),
                    if (_vault.enabled) ...[
                      const SizedBox(height: 10),
                      Text(
                        s.rememberAfterEncrypt,
                        style: TextStyle(fontSize: 12.5, color: c.textMuted),
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 4),
        GradientButton(
          key: const Key('encrypt-button'),
          label: s.encryptButton,
          icon: Icons.lock_rounded,
          busy: _busy,
          busyLabel: s.derivingKey,
          onPressed: _encrypt,
        ),
        if (_error != null) ErrorBanner(_error!),
        if (_result != null)
          ResultCard(
            title: s.encryptDone,
            value: _result!,
            clipboard: widget.clipboard,
          ),
        ClearAllButton(onPressed: _busy ? null : _clearAll),
      ],
    );
  }
}
