import 'package:flutter/material.dart';

import '../clipboard_guard.dart';
import '../l10n.dart';
import '../password_generator.dart';
import 'components.dart';
import 'theme.dart';

class GeneratorPage extends StatefulWidget {
  const GeneratorPage({
    super.key,
    required this.clipboard,
    required this.onEncrypt,
  });

  final ClipboardGuard clipboard;

  /// Prepne na šifrovanie s týmto heslom.
  final ValueChanged<String> onEncrypt;

  @override
  State<GeneratorPage> createState() => _GeneratorPageState();
}

class _GeneratorPageState extends State<GeneratorPage> {
  GeneratorOptions _options = const GeneratorOptions();
  late String _password = PasswordGenerator.generate(_options);
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Po návrate do appky je vždy nové heslo – staré nezostáva na obrazovke.
    _lifecycle = AppLifecycleListener(onHide: _regenerate);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _regenerate() {
    if (!mounted) return;
    setState(() => _password = PasswordGenerator.generate(_options));
  }

  void _update(GeneratorOptions options) {
    if (options.enabledGroups == 0) return;
    setState(() {
      _options = options;
      _password = PasswordGenerator.generate(options);
    });
  }

  Future<void> _copy() async {
    await widget.clipboard.copy(_password);
    if (!mounted) return;
    showAppSnack(context, copiedMessage(context, widget.clipboard));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = S.of(context);
    final bits = PasswordGenerator.entropyBits(_options);
    final o = _options;
    return PageScroll(
      children: [
        PageHeader(title: s.generatorTitle, subtitle: s.generatorSubtitle),
        _PasswordCard(
          password: _password,
          bits: bits,
          onRegenerate: _regenerate,
          onCopy: _copy,
          onEncrypt: () => widget.onEncrypt(_password),
        ),
        SectionCard(
          title: s.generatorOptions,
          icon: Icons.tune_rounded,
          accent: c.pink,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(s.length, style: TextStyle(fontWeight: FontWeight.w600, color: c.text)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: c.primary.withAlpha(40),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    s.characters(o.length),
                    style: TextStyle(color: c.accentText, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            Slider(
              value: o.length.toDouble(),
              min: PasswordGenerator.minLength.toDouble(),
              max: PasswordGenerator.maxLength.toDouble(),
              divisions: PasswordGenerator.maxLength - PasswordGenerator.minLength,
              label: '${o.length}',
              onChanged: (v) => _update(o.copyWith(length: v.round())),
            ),
            _ToggleRow(
              title: s.lowercase,
              sample: 'a–z',
              value: o.lowercase,
              locked: o.lowercase && o.enabledGroups == 1,
              onChanged: (v) => _update(o.copyWith(lowercase: v)),
            ),
            _ToggleRow(
              title: s.uppercase,
              sample: 'A–Z',
              value: o.uppercase,
              locked: o.uppercase && o.enabledGroups == 1,
              onChanged: (v) => _update(o.copyWith(uppercase: v)),
            ),
            _ToggleRow(
              title: s.digits,
              sample: '0–9',
              value: o.digits,
              locked: o.digits && o.enabledGroups == 1,
              onChanged: (v) => _update(o.copyWith(digits: v)),
            ),
            _ToggleRow(
              title: s.symbols,
              sample: r'! # $ % & * …',
              value: o.symbols,
              locked: o.symbols && o.enabledGroups == 1,
              onChanged: (v) => _update(o.copyWith(symbols: v)),
            ),
            const Divider(height: 24),
            _ToggleRow(
              title: s.avoidAmbiguous,
              sample: s.avoidAmbiguousSample,
              value: o.avoidAmbiguous,
              onChanged: (v) => _update(o.copyWith(avoidAmbiguous: v)),
            ),
          ],
        ),
      ],
    );
  }
}

class _PasswordCard extends StatelessWidget {
  const _PasswordCard({
    required this.password,
    required this.bits,
    required this.onRegenerate,
    required this.onCopy,
    required this.onEncrypt,
  });

  final String password;
  final double bits;
  final VoidCallback onRegenerate;
  final VoidCallback onCopy;
  final VoidCallback onEncrypt;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = S.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.primary.withAlpha(c.isDark ? 60 : 36), c.card],
        ),
        border: Border.all(color: c.primary.withAlpha(80)),
        boxShadow: c.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            decoration: BoxDecoration(
              color: c.input,
              borderRadius: BorderRadius.circular(14),
            ),
            child: MorphText(
              password,
              key: const Key('generated-password'),
              colorFor: (ch) => _charColor(c, ch),
              style: const TextStyle(
                fontFamily: kMono,
                fontSize: 20,
                fontWeight: FontWeight.w700,
                height: 1.45,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(height: 16),
          StrengthMeter(bits: bits),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              SoftButton(label: s.newPassword, icon: Icons.refresh_rounded, onPressed: onRegenerate),
              SoftButton(label: s.copy, icon: Icons.copy_rounded, onPressed: onCopy),
              GradientButton(
                label: s.encryptButton,
                icon: Icons.lock_rounded,
                expand: false,
                onPressed: onEncrypt,
              ),
            ],
          ),
        ],
      ),
    );
  }

  static Color _charColor(ChameoColors c, String ch) {
    if (PasswordGenerator.digitChars.contains(ch)) return c.accentText;
    if (PasswordGenerator.symbolChars.contains(ch)) return c.coral;
    return c.text;
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.title,
    required this.sample,
    required this.value,
    required this.onChanged,
    this.locked = false,
  });

  final String title;
  final String sample;
  final bool value;

  /// Poslednú zapnutú skupinu sa nedá vypnúť.
  final bool locked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontWeight: FontWeight.w600, color: c.text)),
                const SizedBox(height: 2),
                Text(
                  sample,
                  style: TextStyle(fontFamily: kMono, fontSize: 12.5, color: c.textMuted),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: locked ? null : onChanged,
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
    );
  }
}
