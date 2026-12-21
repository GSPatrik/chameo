import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../clipboard_guard.dart';
import '../crypto_runner.dart';
import '../l10n.dart';
import '../master_vault.dart';
import '../vault_crypto.dart';
import 'components.dart';
import 'theme.dart';

class DecryptPage extends StatefulWidget {
  const DecryptPage({
    super.key,
    required this.clipboard,
    required this.vault,
    required this.inputController,
  });

  final ClipboardGuard clipboard;
  final MasterPasswordVault vault;

  /// Patrí shellu, aby doň mohol vložiť text zdieľaný z inej appky.
  final TextEditingController inputController;

  @override
  State<DecryptPage> createState() => _DecryptPageState();
}

class _DecryptPageState extends State<DecryptPage> {
  final _master = TextEditingController();
  late final AppLifecycleListener _lifecycle;

  bool _busy = false;
  String? _result;
  bool _resultHidden = true;
  String? _error;

  /// Zvýši sa pri každom zmazaní; výsledok, ktorý dobehne neskôr, sa zahodí.
  int _epoch = 0;

  MasterPasswordVault get _vault => widget.vault;
  TextEditingController get _encoded => widget.inputController;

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
    final s = S.of(context);
    final remembered = _vault.hasPassword;
    final String? problem;
    if (_encoded.text.trim().isEmpty) {
      problem = s.pasteEncrypted;
    } else if (!remembered && _master.text.isEmpty) {
      problem = s.enterMasterPassword;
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
      setState(() => _error = remembered && wrong ? s.rememberedDoesntMatch : s.vaultError(e));
    } finally {
      if (typed != null) wipeBytes(typed);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _master.clear();
    _master.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = S.of(context);
    return PageScroll(
      children: [
        PageHeader(title: s.decryptTitle, subtitle: s.decryptSubtitle),
        SectionCard(
          title: s.encryptedText,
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
                label: s.encryptedTextLabel,
                suffix: IconButton(
                  tooltip: s.pasteFromClipboard,
                  icon: const Icon(Icons.content_paste_go_rounded),
                  onPressed: _busy ? null : _paste,
                ),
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
              builder: (context, _) => _vault.hasPassword
                  ? RememberedMasterTile(onForget: _vault.forget)
                  : SecretField(
                      controller: _master,
                      label: s.masterPassword,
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
          label: s.decryptButton,
          icon: Icons.lock_open_rounded,
          busy: _busy,
          busyLabel: s.derivingKey,
          onPressed: _decrypt,
        ),
        if (_error != null) ErrorBanner(_error!),
        if (_result != null)
          ResultCard(
            title: s.decryptedPassword,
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
