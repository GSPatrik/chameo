import 'package:flutter/material.dart';

import '../l10n.dart';
import '../settings.dart';
import 'theme.dart';

/// Výber režimu, AMOLED a farebnej palety (časť stránky Nastavenia).
class AppearanceSection extends StatelessWidget {
  const AppearanceSection({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = SettingsScope.of(context);
    final s = controller.value;
    final c = context.colors;
    final t = S.of(context);

    void apply(AppSettings next) => controller.update(next);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(t.mode),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChipButton(
              icon: Icons.brightness_auto_rounded,
              label: t.modeSystem,
              selected: s.mode == AppearanceMode.system,
              onTap: () => apply(s.copyWith(mode: AppearanceMode.system)),
            ),
            ChoiceChipButton(
              icon: Icons.light_mode_rounded,
              label: t.modeLight,
              selected: s.mode == AppearanceMode.light,
              onTap: () => apply(s.copyWith(mode: AppearanceMode.light)),
            ),
            ChoiceChipButton(
              icon: Icons.dark_mode_rounded,
              label: t.modeDark,
              selected: s.mode == AppearanceMode.dark,
              onTap: () => apply(s.copyWith(mode: AppearanceMode.dark)),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.amoled, style: TextStyle(fontWeight: FontWeight.w600, color: c.text)),
                  const SizedBox(height: 2),
                  Text(
                    s.mode == AppearanceMode.light
                        ? t.amoledOnlyDark
                        : t.amoledHint,
                    style: TextStyle(fontSize: 12.5, color: c.textMuted),
                  ),
                ],
              ),
            ),
            Switch(
              key: const Key('amoled-switch'),
              value: s.amoled,
              onChanged: s.mode == AppearanceMode.light ? null : (v) => apply(s.copyWith(amoled: v)),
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
        const SizedBox(height: 24),
        SectionLabel(t.colors),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 14,
          children: [
            for (final palette in ChameoPalette.values)
              _Swatch(
                palette: palette,
                selected: s.palette == palette,
                onTap: () => apply(s.copyWith(palette: palette)),
              ),
          ],
        ),
      ],
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.1,
        color: context.colors.textFaint,
      ),
    );
  }
}

class ChoiceChipButton extends StatelessWidget {
  const ChoiceChipButton({
    super.key,
    this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData? icon;
  final String label;
  final bool selected;

  /// null = neaktívne.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = onTap != null;
    final fg = selected ? Colors.white : (enabled ? c.text : c.textFaint);
    return Material(
      color: selected ? (enabled ? c.primary : c.primary.withAlpha(110)) : c.input,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: fg),
                const SizedBox(width: 8),
              ],
              Text(label, style: TextStyle(fontWeight: FontWeight.w600, color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.palette, required this.selected, required this.onTap});

  final ChameoPalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final spec = palette.spec;
    final name = S.of(context).paletteName(palette);
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: SizedBox(
          width: 78,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 52,
                  height: 52,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? c.text : Colors.transparent,
                      width: 2.5,
                    ),
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: spec.gradient,
                      ),
                    ),
                    child: selected
                        ? const Icon(Icons.check_rounded, color: Colors.white, size: 22)
                        : null,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  name,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? c.text : c.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
