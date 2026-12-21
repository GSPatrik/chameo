import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../clipboard_guard.dart';
import '../crypto_runner.dart';
import '../master_vault.dart';
import '../vault_crypto.dart';
import 'components.dart';
import 'theme.dart';

class DecryptPage extends StatefulWidget {
  const DecryptPage({super.key, required this.clipboard, required this.vault});

  final ClipboardGuard clipboard;
  final MasterPasswordVault vault;

  @override
  State<DecryptPage> createState() => _DecryptPageState();
}

class _DecryptPageState extends State<DecryptPage> {
  final _encoded = TextEditingController();
  final _master = TextEditingController();
  late final AppLifecycleListener _lifecycle;

  bool _busy = false;
  String? _result;
  bool _resultHidden = true;
  String? _error;

  /// Zvýši sa pri každom zmazaní; výsledok, ktorý dobehne neskôr, sa zahodí.
  int _epoch = 0;

  MasterPasswordVault get _vault => widget.vault;

  @override
  void initState() {
    super.initState();
    // Keď appka zmizne z obrazovky, zahodíme pole s hlavným heslom aj
    // dešifrovaný text. Zapamätané heslo spravuje MasterPasswordVault.
    _lifecycle = AppLifecycleListener(onHide: _wipeSecrets);
  }

  void _wipeSecrets() {
    _epoch++;
    _master.clear();
    if (_result != null && mounted) {
      setState(() {
        _result = null;
        _resultHidden = true;
      });
    }
  }

  void _clearAll() {
    _wipeSecrets();
    _encoded.clear();
    setState(() => _error = null);
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text != null && text.isNotEmpty) {
      _encoded.text = text.trim();
    }
  }

  Future<void> _decrypt() async {
    FocusScope.of(context).unfocus();
    final remembered = _vault.hasPassword;
    final String? problem;
    if (_encoded.text.trim().isEmpty) {
      problem = 'Vlož zašifrovaný text.';
    } else if (!remembered && _master.text.isEmpty) {
      problem = 'Zadaj hlavné heslo.';
    } else {
      problem = null;
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }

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
      _resultHidden = true;
    });
    final epoch = _epoch;
    try {
      final result = await decryptInBackground(
        encoded: _encoded.text,
        masterPassword: forCrypto,
      );
      if (!mounted || epoch != _epoch) return;
      // Heslo sedelo – ak je pamätanie zapnuté, nabudúce ho netreba zadávať.
      if (typed != null) _vault.remember(typed);
      _master.clear();
      setState(() => _result = result);
    } catch (e) {
      if (!mounted) return;
      final wrong = e is VaultException && e.error == VaultError.wrongPasswordOrCorrupted;
      setState(() => _error = remembered && wrong
          ? 'Zapamätané hlavné heslo k tomuto textu nesedí (alebo bol text zmenený). '
              'Ak je zašifrovaný iným heslom, ťukni na Zabudnúť a zadaj ho.'
          : vaultErrorMessage(e));
    } finally {
      if (typed != null) wipeBytes(typed);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _master.clear();
    _encoded.dispose();
    _master.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PageScroll(
      children: [
        const PageHeader(
          title: 'Dešifruj heslo',
          subtitle: 'Vlož text zo správcu hesiel a zadaj hlavné heslo.',
        ),
        SectionCard(
          title: 'Zašifrovaný text',
          icon: Icons.notes_rounded,
          accent: c.pink,
          children: [
            TextField(
              controller: _encoded,
              enabled: !_busy,
              minLines: 2,
              maxLines: 5,
              autocorrect: false,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              autofillHints: null,
              keyboardType: TextInputType.visiblePassword,
              style: TextStyle(fontFamily: kMono, fontSize: 13.5, height: 1.5, color: c.text),
              decoration: appInputDecoration(
                c,
                label: 'Text začínajúci napr. AQ…',
                suffix: IconButton(
                  tooltip: 'Vložiť zo schránky',
                  icon: const Icon(Icons.content_paste_go_rounded),
                  onPressed: _busy ? null : _paste,
                ),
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
              builder: (context, _) => _vault.hasPassword
                  ? RememberedMasterTile(onForget: _vault.forget)
                  : SecretField(
                      controller: _master,
                      label: 'Hlavné heslo',
                      enabled: !_busy,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _decrypt(),
                    ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        GradientButton(
          key: const Key('decrypt-button'),
          label: 'Dešifrovať',
          icon: Icons.lock_open_rounded,
          busy: _busy,
          busyLabel: 'Odvodzujem kľúč…',
          onPressed: _decrypt,
        ),
        if (_error != null) ErrorBanner(_error!),
        if (_result != null)
          ResultCard(
            title: 'Dešifrované heslo',
            value: _result!,
            clipboard: widget.clipboard,
            obscured: _resultHidden,
            onToggleObscured: () => setState(() => _resultHidden = !_resultHidden),
          ),
        ClearAllButton(onPressed: _busy ? null : _clearAll),
      ],
    );
  }
}
