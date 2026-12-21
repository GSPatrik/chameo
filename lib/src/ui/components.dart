import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../clipboard_guard.dart';
import '../password_generator.dart';
import '../vault_crypto.dart';
import 'theme.dart';

String vaultErrorMessage(Object error) {
  if (error is VaultException) {
    return switch (error.error) {
      VaultError.emptyInput => 'Vyplň všetky polia.',
      VaultError.invalidFormat =>
        'Toto nie je platný zašifrovaný text (zlé Base64 alebo príliš krátky).',
      VaultError.unsupportedVersion =>
        'Neznáma verzia formátu – text nepochádza z aplikácie Chameo alebo je poškodený.',
      VaultError.wrongPasswordOrCorrupted =>
        'Nesprávne hlavné heslo alebo bol text zmenený.',
    };
  }
  return 'Nastala neočakávaná chyba.';
}

void showAppSnack(BuildContext context, String message) {
  final c = context.colors;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message, style: TextStyle(color: c.text)),
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.cardHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        duration: const Duration(seconds: 2),
      ),
    );
}

String copiedMessage(ClipboardGuard clipboard) => clipboard.enabled
    ? 'Skopírované. Schránka sa vymaže o ${clipboard.clearAfter.inSeconds} s.'
    : 'Skopírované.';

/// Namiesto polí na hlavné heslo, keď je zapamätané.
class RememberedMasterTile extends StatelessWidget {
  const RememberedMasterTile({super.key, required this.onForget});

  final VoidCallback onForget;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(color: c.input, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Icon(Icons.verified_user_rounded, color: c.success),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hlavné heslo je zapamätané',
                  style: TextStyle(fontWeight: FontWeight.w700, color: c.text),
                ),
                const SizedBox(height: 2),
                Text(
                  'Len v pamäti, kým je Chameo otvorené.',
                  style: TextStyle(fontSize: 12.5, color: c.textMuted),
                ),
              ],
            ),
          ),
          TextButton(
            key: const Key('forget-master'),
            onPressed: onForget,
            style: TextButton.styleFrom(foregroundColor: c.accentText),
            child: const Text('Zabudnúť'),
          ),
        ],
      ),
    );
  }
}

/// Text, ktorý sa „premení“ ako chameleón: náhodné znaky sa zľava doprava
/// ustália na skutočný text. Náhoda je tu len vizuálna (nie kryptografická).
class MorphText extends StatefulWidget {
  const MorphText(
    this.text, {
    super.key,
    this.style,
    this.colorFor,
    this.duration = const Duration(milliseconds: 650),
  });

  final String text;
  final TextStyle? style;

  /// Voliteľná farba pre každý znak (napr. číslice inak ako písmená).
  final Color Function(String char)? colorFor;
  final Duration duration;

  @override
  State<MorphText> createState() => _MorphTextState();
}

class _MorphTextState extends State<MorphText> with SingleTickerProviderStateMixin {
  static const _glyphs = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789+/#%&*';
  final _random = math.Random();
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..addListener(() => setState(() {}))
      ..forward();
  }

  @override
  void didUpdateWidget(MorphText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.text;
    final t = Curves.easeOut.transform(_controller.value);
    final settled = _controller.isCompleted ? text.length : (t * text.length).floor();
    final chars = <String>[
      for (var i = 0; i < text.length; i++)
        i < settled || text[i] == ' ' || text[i] == '\n'
            ? text[i]
            : _glyphs[_random.nextInt(_glyphs.length)],
    ];
    final colorFor = widget.colorFor;
    if (colorFor == null) {
      return Text(chars.join(), style: widget.style);
    }
    return Text.rich(
      TextSpan(
        children: [
          for (final ch in chars) TextSpan(text: ch, style: TextStyle(color: colorFor(ch))),
        ],
      ),
      style: widget.style,
    );
  }
}

/// Obsah stránky: scroll, okraje a maximálna šírka.
class PageScroll extends StatelessWidget {
  const PageScroll({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < Breakpoints.wide;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        compact ? 16 : 40,
        compact ? 8 : 36,
        compact ? 16 : 40,
        // miesto pre lištu schránky
        compact ? 24 : 120,
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    );
  }
}

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.eyebrow = 'Offline · nič citlivé sa neukladá',
    this.subtitle,
  });

  final String eyebrow;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final compact = MediaQuery.sizeOf(context).width < Breakpoints.wide;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            eyebrow,
            style: TextStyle(color: c.textMuted, fontSize: 13, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: TextStyle(
              color: c.text,
              fontSize: compact ? 26 : 30,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
              height: 1.15,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 8),
            Text(
              subtitle!,
              style: TextStyle(color: c.textMuted, fontSize: 14.5, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}

/// Malá farebná dlaždica s ikonou (ako v predlohe).
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, this.color, this.size = 36});

  final IconData icon;

  /// Predvolene hlavný akcent palety.
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.colors.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withAlpha(40),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(icon, size: size * 0.52, color: color),
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
    this.accent,
    this.trailing,
  });

  final String title;
  final IconData icon;
  final Color? accent;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(20),
        boxShadow: c.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconTile(icon: icon, color: accent),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.text),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 18),
          ...children,
        ],
      ),
    );
  }
}

/// Hlavné tlačidlo s gradientom palety.
class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.busy = false,
    this.busyLabel = 'Pracujem…',
    this.expand = true,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool busy;
  final String busyLabel;

  /// true = na celú šírku (v stĺpci), false = podľa obsahu (v Wrap/Row).
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = onPressed != null && !busy;
    return Opacity(
      opacity: enabled || busy ? 1 : 0.55,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: c.buttonGradient,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: c.buttonGradient.colors.last.withAlpha(c.isDark ? 90 : 60),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: enabled ? onPressed : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
              child: Row(
                mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (busy)
                    const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  else
                    Icon(icon, color: Colors.white, size: 20),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      busy ? busyLabel : label,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Vedľajšie tlačidlo – jemná dlaždica.
class SoftButton extends StatelessWidget {
  const SoftButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = onPressed == null ? c.textFaint : c.text;
    return Material(
      color: c.cardHigh,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 19, color: color),
              const SizedBox(width: 8),
              Text(label, style: TextStyle(fontWeight: FontWeight.w600, color: color)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pole na heslo: skryté, bez návrhov, bez učenia klávesnice a bez
/// automatického vypĺňania (aby systém neponúkol hlavné heslo uložiť).
class SecretField extends StatefulWidget {
  const SecretField({
    super.key,
    required this.controller,
    required this.label,
    this.helperText,
    this.enabled = true,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
    this.extraAction,
  });

  final TextEditingController controller;
  final String label;
  final String? helperText;
  final bool enabled;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;

  /// Ďalšie tlačidlo vedľa oka (napr. vygenerovať heslo).
  final Widget? extraAction;

  @override
  State<SecretField> createState() => _SecretFieldState();
}

class _SecretFieldState extends State<SecretField> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return TextField(
      controller: widget.controller,
      enabled: widget.enabled,
      obscureText: !_visible,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      autofillHints: null,
      keyboardType: TextInputType.visiblePassword,
      textInputAction: widget.textInputAction,
      onSubmitted: widget.onSubmitted,
      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.text),
      decoration: appInputDecoration(
        c,
        label: widget.label,
        helper: widget.helperText,
        suffix: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.extraAction != null) widget.extraAction!,
            IconButton(
              tooltip: _visible ? 'Skryť' : 'Zobraziť',
              icon: Icon(_visible ? Icons.visibility_off_rounded : Icons.visibility_rounded),
              onPressed: () => setState(() => _visible = !_visible),
            ),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }
}

/// Tenký zaoblený ukazovateľ (ako v predlohe).
class AppProgressBar extends StatelessWidget {
  const AppProgressBar({super.key, required this.value, this.color, this.height = 6});

  final double value;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final v = math.min(1.0, math.max(0.0, value));
    return LayoutBuilder(
      builder: (context, constraints) {
        return Container(
          height: height,
          decoration: BoxDecoration(
            color: c.input,
            borderRadius: BorderRadius.circular(height),
          ),
          alignment: Alignment.centerLeft,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            width: constraints.maxWidth * v,
            height: height,
            decoration: BoxDecoration(
              color: color ?? c.primary,
              borderRadius: BorderRadius.circular(height),
            ),
          ),
        );
      },
    );
  }
}

class StrengthMeter extends StatelessWidget {
  const StrengthMeter({super.key, required this.bits});

  final double bits;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final strength = PasswordGenerator.strengthOf(bits);
    final (label, color) = switch (strength) {
      PasswordStrength.weak => ('Slabé', c.danger),
      PasswordStrength.fair => ('Priemerné', c.warning),
      PasswordStrength.strong => ('Silné', c.primary),
      PasswordStrength.veryStrong => ('Veľmi silné', c.success),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
            ),
            Text(
              '≈ ${bits.round()} bitov',
              style: TextStyle(color: c.textMuted, fontSize: 13),
            ),
          ],
        ),
        const SizedBox(height: 8),
        AppProgressBar(value: bits / 128, color: color),
      ],
    );
  }
}

class ErrorBanner extends StatelessWidget {
  const ErrorBanner(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.danger.withAlpha(30),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.danger.withAlpha(90)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: c.danger),
          const SizedBox(width: 12),
          Expanded(child: Text(message, style: TextStyle(color: c.text))),
        ],
      ),
    );
  }
}

/// Výsledok s tlačidlom na kopírovanie.
class ResultCard extends StatelessWidget {
  const ResultCard({
    super.key,
    required this.title,
    required this.value,
    required this.clipboard,
    this.obscured = false,
    this.onToggleObscured,
  });

  final String title;
  final String value;
  final ClipboardGuard clipboard;
  final bool obscured;
  final VoidCallback? onToggleObscured;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mono = TextStyle(fontFamily: kMono, fontSize: 14, height: 1.5, color: c.text);
    return Container(
      margin: const EdgeInsets.only(top: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.primary.withAlpha(110)),
        boxShadow: [
          BoxShadow(color: c.primary.withAlpha(c.isDark ? 45 : 30), blurRadius: 30, offset: const Offset(0, 12)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconTile(icon: Icons.check_rounded, color: c.success, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: c.text),
                ),
              ),
              if (onToggleObscured != null)
                IconButton(
                  tooltip: obscured ? 'Zobraziť' : 'Skryť',
                  color: c.textMuted,
                  icon: Icon(obscured ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                  onPressed: onToggleObscured,
                ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.input,
              borderRadius: BorderRadius.circular(12),
            ),
            child: obscured ? Text('••••••••••••', style: mono) : MorphText(value, style: mono),
          ),
          const SizedBox(height: 16),
          GradientButton(
            label: 'Kopírovať',
            icon: Icons.copy_rounded,
            onPressed: () async {
              await clipboard.copy(value);
              if (!context.mounted) return;
              showAppSnack(context, copiedMessage(clipboard));
            },
          ),
        ],
      ),
    );
  }
}

/// Plávajúca lišta s odpočtom do vymazania schránky.
class ClipboardBanner extends StatelessWidget {
  const ClipboardBanner({super.key, required this.clipboard});

  final ClipboardGuard clipboard;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: clipboard,
      builder: (context, _) {
        if (!clipboard.isActive) return const SizedBox.shrink();
        final c = context.colors;
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          child: Material(
            color: c.cardHigh,
            elevation: 8,
            shadowColor: Colors.black,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      IconTile(icon: Icons.content_paste_rounded, color: c.coral, size: 32),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Schránka sa vymaže o ${clipboard.secondsLeft} s',
                          style: TextStyle(fontWeight: FontWeight.w600, color: c.text),
                        ),
                      ),
                      TextButton(
                        onPressed: clipboard.clearNow,
                        style: TextButton.styleFrom(foregroundColor: c.accentText),
                        child: const Text('Vymazať teraz'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: AppProgressBar(value: clipboard.progress, color: c.coral, height: 4),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class ClearAllButton extends StatelessWidget {
  const ClearAllButton({super.key, required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Center(
        child: TextButton.icon(
          onPressed: onPressed,
          style: TextButton.styleFrom(foregroundColor: context.colors.textMuted),
          icon: const Icon(Icons.delete_sweep_outlined, size: 20),
          label: const Text('Vymazať všetko'),
        ),
      ),
    );
  }
}
