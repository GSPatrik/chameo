import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../clipboard_guard.dart';
import '../crypto_runner.dart';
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
    showAppSnack(context, 'Vygenerované silné heslo (20 znakov).');
  }

  Future<void> _encrypt() async {
    FocusScope.of(context).unfocus();
    final remembered = _vault.hasPassword;
    final String? problem;
    if (_secret.text.isEmpty) {
      problem = 'Zadaj heslo, ktoré chceš zašifrovať.';
    } else if (!remembered && _master.text.isEmpty) {
      problem = 'Zadaj hlavné heslo.';
    } else if (!remembered && _master.text != _masterAgain.text) {
      problem = 'Hlavné heslá sa nezhodujú.';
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
        setState(() => _error = 'Zapamätané hlavné heslo medzitým vypršalo – zadaj ho znova.');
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
      setState(() => _error = vaultErrorMessage(e));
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
    return PageScroll(
      children: [
        const PageHeader(
          title: 'Zašifruj heslo',
          subtitle: 'Výsledok je jeden riadok textu – vlož si ho do správcu hesiel.',
        ),
        SectionCard(
          title: 'Čo chceš zašifrovať',
          icon: Icons.key_rounded,
          accent: c.teal,
          children: [
            SecretField(
              controller: _secret,
              label: 'Heslo',
              enabled: !_busy,
              extraAction: IconButton(
                tooltip: 'Vygenerovať silné heslo',
                icon: const Icon(Icons.casino_rounded),
                color: c.accentText,
                onPressed: _busy ? null : _quickGenerate,
              ),
            ),
          ],
        ),
        SectionCard(
          title: 'Hlavné heslo',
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
                      label: 'Hlavné heslo',
                      helperText: 'Aspoň 12 znakov alebo 4 náhodné slová. Ak ho zabudneš, heslo sa nedá obnoviť.',
                      enabled: !_busy,
                    ),
                    const SizedBox(height: 14),
                    SecretField(
                      controller: _masterAgain,
                      label: 'Zopakuj hlavné heslo',
                      enabled: !_busy,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _encrypt(),
                    ),
                    if (_vault.enabled) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Po zašifrovaní si ho Chameo zapamätá, kým je otvorené.',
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
          label: 'Zašifrovať',
          icon: Icons.lock_rounded,
          busy: _busy,
          busyLabel: 'Odvodzujem kľúč…',
          onPressed: _encrypt,
        ),
        if (_error != null) ErrorBanner(_error!),
        if (_result != null)
          ResultCard(
            title: 'Hotovo – vlož do správcu hesiel',
            value: _result!,
            clipboard: widget.clipboard,
          ),
        ClearAllButton(onPressed: _busy ? null : _clearAll),
      ],
    );
  }
}
