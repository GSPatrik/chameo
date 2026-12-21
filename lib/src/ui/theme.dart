import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const kFont = 'Manrope';
const kMono = 'JetBrainsMono';

/// Šírky, pri ktorých sa mení rozloženie.
abstract final class Breakpoints {
  /// Od tejto šírky bočný panel namiesto spodnej navigácie.
  static const double wide = 900;

  /// Od tejto šírky aj pravý stĺpec s informáciami.
  static const double extraWide = 1240;
}

// ---------------------------------------------------------------- palety

enum ChameoPalette { chameleon, amethyst, forest, ocean, sunset, gold }

class PaletteSpec {
  const PaletteSpec({
    required this.label,
    required this.gradient,
    required this.button,
    required this.primary,
    required this.onDark,
    required this.onLight,
  });

  final String label;

  /// Gradient loga a dekorácií (3 farby).
  final List<Color> gradient;

  /// Tmavšia dvojica pre tlačidlá s bielym textom.
  final List<Color> button;

  /// Hlavný akcent (vybraná položka menu, fokus, posuvník).
  final Color primary;

  /// Akcent na text v tmavom režime.
  final Color onDark;

  /// Akcent na text vo svetlom režime.
  final Color onLight;
}

const Map<ChameoPalette, PaletteSpec> palettes = {
  ChameoPalette.chameleon: PaletteSpec(
    label: 'Chameleón',
    gradient: [Color(0xFF3EE09A), Color(0xFF22B8C9), Color(0xFF7B4DF0)],
    button: [Color(0xFF139FB3), Color(0xFF6A3FE6)],
    primary: Color(0xFF8B6CFF),
    onDark: Color(0xFFB9A8FF),
    onLight: Color(0xFF5B36E8),
  ),
  ChameoPalette.amethyst: PaletteSpec(
    label: 'Ametyst',
    gradient: [Color(0xFFC4B0FF), Color(0xFF8B6CFF), Color(0xFF5B36E8)],
    button: [Color(0xFF7C5CFC), Color(0xFF5B36E8)],
    primary: Color(0xFF8B6CFF),
    onDark: Color(0xFFB9A8FF),
    onLight: Color(0xFF5B36E8),
  ),
  ChameoPalette.forest: PaletteSpec(
    label: 'Les',
    gradient: [Color(0xFFB6F25A), Color(0xFF34D399), Color(0xFF0F9F78)],
    button: [Color(0xFF16A34A), Color(0xFF0F766E)],
    primary: Color(0xFF22C55E),
    onDark: Color(0xFF86EFAC),
    onLight: Color(0xFF15803D),
  ),
  ChameoPalette.ocean: PaletteSpec(
    label: 'Oceán',
    gradient: [Color(0xFF5EE7F9), Color(0xFF3B82F6), Color(0xFF4F46E5)],
    button: [Color(0xFF2563EB), Color(0xFF4338CA)],
    primary: Color(0xFF3B82F6),
    onDark: Color(0xFF93C5FD),
    onLight: Color(0xFF1D4ED8),
  ),
  ChameoPalette.sunset: PaletteSpec(
    label: 'Západ slnka',
    gradient: [Color(0xFFFDBA74), Color(0xFFFB7185), Color(0xFFDB2777)],
    button: [Color(0xFFEA580C), Color(0xFFDB2777)],
    primary: Color(0xFFFB7185),
    onDark: Color(0xFFFDA4AF),
    onLight: Color(0xFFE11D48),
  ),
  ChameoPalette.gold: PaletteSpec(
    label: 'Zlato',
    gradient: [Color(0xFFFDE68A), Color(0xFFF59E0B), Color(0xFFD97706)],
    button: [Color(0xFFD97706), Color(0xFFB45309)],
    primary: Color(0xFFF59E0B),
    onDark: Color(0xFFFCD34D),
    onLight: Color(0xFFB45309),
  ),
};

extension PaletteInfo on ChameoPalette {
  PaletteSpec get spec => palettes[this]!;
}

/// Pozadie: svetlé, tmavé alebo úplne čierne (AMOLED).
enum SurfaceStyle { light, dark, amoled }

// ---------------------------------------------------------------- farby témy

/// Všetky farby, ktoré UI používa. Prístup: `context.colors`.
@immutable
class ChameoColors extends ThemeExtension<ChameoColors> {
  const ChameoColors({
    required this.brightness,
    required this.background,
    required this.sidebar,
    required this.card,
    required this.cardHigh,
    required this.input,
    required this.outline,
    required this.text,
    required this.textMuted,
    required this.textFaint,
    required this.primary,
    required this.accentText,
    required this.gradient,
    required this.buttonGradient,
    required this.success,
    required this.warning,
    required this.danger,
    required this.coral,
    required this.pink,
    required this.teal,
    required this.cardShadow,
  });

  factory ChameoColors.build(ChameoPalette palette, SurfaceStyle surface) {
    final p = palette.spec;
    final light = surface == SurfaceStyle.light;
    final amoled = surface == SurfaceStyle.amoled;
    final gradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: p.gradient,
      stops: const [0, 0.45, 1],
    );
    final buttonGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: p.button,
    );
    if (light) {
      return ChameoColors(
        brightness: Brightness.light,
        background: const Color(0xFFF3F4F8),
        sidebar: const Color(0xFFFFFFFF),
        card: const Color(0xFFFFFFFF),
        cardHigh: const Color(0xFFECEEF4),
        input: const Color(0xFFF1F2F7),
        outline: const Color(0xFFDDDFE8),
        text: const Color(0xFF16171C),
        textMuted: const Color(0xFF5E6170),
        textFaint: const Color(0xFF8C8F9E),
        primary: p.primary,
        accentText: p.onLight,
        gradient: gradient,
        buttonGradient: buttonGradient,
        success: const Color(0xFF059669),
        warning: const Color(0xFFB45309),
        danger: const Color(0xFFDC2626),
        coral: const Color(0xFFEA6A40),
        pink: const Color(0xFFDB2777),
        teal: const Color(0xFF0E9AAE),
        cardShadow: const [
          BoxShadow(color: Color(0x12000000), blurRadius: 18, offset: Offset(0, 6)),
        ],
      );
    }
    return ChameoColors(
      brightness: Brightness.dark,
      background: amoled ? const Color(0xFF000000) : const Color(0xFF16171C),
      sidebar: amoled ? const Color(0xFF000000) : const Color(0xFF1B1C22),
      card: amoled ? const Color(0xFF101114) : const Color(0xFF24262E),
      cardHigh: amoled ? const Color(0xFF1A1B20) : const Color(0xFF2C2E38),
      input: amoled ? const Color(0xFF08090B) : const Color(0xFF1D1E25),
      outline: amoled ? const Color(0xFF26272E) : const Color(0xFF363844),
      text: const Color(0xFFF4F4F7),
      textMuted: const Color(0xFF9A9CAA),
      textFaint: const Color(0xFF6C6E7C),
      primary: p.primary,
      accentText: p.onDark,
      gradient: gradient,
      buttonGradient: buttonGradient,
      success: const Color(0xFF34D399),
      warning: const Color(0xFFFBBF24),
      danger: const Color(0xFFFF7A85),
      coral: const Color(0xFFFF9E7D),
      pink: const Color(0xFFF472B6),
      teal: const Color(0xFF22B8C9),
      cardShadow: const [],
    );
  }

  final Brightness brightness;
  final Color background;
  final Color sidebar;
  final Color card;
  final Color cardHigh;
  final Color input;
  final Color outline;
  final Color text;
  final Color textMuted;
  final Color textFaint;
  final Color primary;
  final Color accentText;
  final LinearGradient gradient;
  final LinearGradient buttonGradient;
  final Color success;
  final Color warning;
  final Color danger;
  final Color coral;
  final Color pink;
  final Color teal;
  final List<BoxShadow> cardShadow;

  bool get isDark => brightness == Brightness.dark;

  @override
  ChameoColors copyWith() => this;

  /// Plynulý prechod medzi témami – chameleón mení farbu.
  @override
  ChameoColors lerp(covariant ThemeExtension<ChameoColors>? other, double t) {
    if (other is! ChameoColors) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return ChameoColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      background: c(background, other.background),
      sidebar: c(sidebar, other.sidebar),
      card: c(card, other.card),
      cardHigh: c(cardHigh, other.cardHigh),
      input: c(input, other.input),
      outline: c(outline, other.outline),
      text: c(text, other.text),
      textMuted: c(textMuted, other.textMuted),
      textFaint: c(textFaint, other.textFaint),
      primary: c(primary, other.primary),
      accentText: c(accentText, other.accentText),
      gradient: LinearGradient.lerp(gradient, other.gradient, t)!,
      buttonGradient: LinearGradient.lerp(buttonGradient, other.buttonGradient, t)!,
      success: c(success, other.success),
      warning: c(warning, other.warning),
      danger: c(danger, other.danger),
      coral: c(coral, other.coral),
      pink: c(pink, other.pink),
      teal: c(teal, other.teal),
      cardShadow: BoxShadow.lerpList(cardShadow, other.cardShadow, t) ?? const [],
    );
  }
}

extension ChameoThemeContext on BuildContext {
  ChameoColors get colors => Theme.of(this).extension<ChameoColors>()!;
}

ThemeData buildTheme(ChameoColors c) {
  final scheme = ColorScheme.fromSeed(
    seedColor: c.primary,
    brightness: c.brightness,
  ).copyWith(
    primary: c.primary,
    onPrimary: Colors.white,
    secondary: c.coral,
    surface: c.card,
    onSurface: c.text,
    error: c.danger,
    outline: c.outline,
  );

  final base = ThemeData(
    brightness: c.brightness,
    colorScheme: scheme,
    fontFamily: kFont,
    scaffoldBackgroundColor: c.background,
    canvasColor: c.background,
    dividerColor: c.outline,
    extensions: [c],
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.primary,
      selectionColor: c.primary.withAlpha(90),
      selectionHandleColor: c.primary,
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: c.primary,
      inactiveTrackColor: c.input,
      thumbColor: Colors.white,
      overlayColor: c.primary.withAlpha(40),
      trackHeight: 6,
    ),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: c.text, displayColor: c.text),
  );
}

SystemUiOverlayStyle overlayStyleFor(ChameoColors c) => SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: c.isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: c.isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: c.sidebar,
      systemNavigationBarIconBrightness: c.isDark ? Brightness.light : Brightness.dark,
    );

/// Spoločný vzhľad textových polí (bez závislosti od verzie témy Fluttera).
InputDecoration appInputDecoration(
  ChameoColors c, {
  required String label,
  String? helper,
  Widget? suffix,
}) {
  OutlineInputBorder border(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: 1.4),
      );
  return InputDecoration(
    labelText: label,
    helperText: helper,
    helperMaxLines: 2,
    filled: true,
    fillColor: c.input,
    labelStyle: TextStyle(color: c.textMuted),
    floatingLabelStyle: TextStyle(color: c.accentText),
    helperStyle: TextStyle(color: c.textFaint),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
    border: border(Colors.transparent),
    enabledBorder: border(Colors.transparent),
    disabledBorder: border(Colors.transparent),
    focusedBorder: border(c.primary),
    suffixIcon: suffix,
    suffixIconColor: c.textMuted,
  );
}
