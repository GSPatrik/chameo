/// Generátor náhodných hesiel. Čistý Dart, testovateľný bez Flutteru.
library;

import 'dart:math';

class GeneratorOptions {
  const GeneratorOptions({
    this.length = 20,
    this.lowercase = true,
    this.uppercase = true,
    this.digits = true,
    this.symbols = true,
    this.avoidAmbiguous = true,
  });

  final int length;
  final bool lowercase;
  final bool uppercase;
  final bool digits;
  final bool symbols;

  /// Vynechá znaky, ktoré sa ľahko zamenia: I l 1 O 0 o.
  final bool avoidAmbiguous;

  int get enabledGroups =>
      [lowercase, uppercase, digits, symbols].where((on) => on).length;

  GeneratorOptions copyWith({
    int? length,
    bool? lowercase,
    bool? uppercase,
    bool? digits,
    bool? symbols,
    bool? avoidAmbiguous,
  }) {
    return GeneratorOptions(
      length: length ?? this.length,
      lowercase: lowercase ?? this.lowercase,
      uppercase: uppercase ?? this.uppercase,
      digits: digits ?? this.digits,
      symbols: symbols ?? this.symbols,
      avoidAmbiguous: avoidAmbiguous ?? this.avoidAmbiguous,
    );
  }
}

enum PasswordStrength { weak, fair, strong, veryStrong }

abstract final class PasswordGenerator {
  static const int minLength = 8;
  static const int maxLength = 64;

  static const String lowerChars = 'abcdefghijklmnopqrstuvwxyz';
  static const String upperChars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  static const String digitChars = '0123456789';

  /// Symboly, ktoré weby bežne akceptujú (bez úvodzoviek, lomítok a medzery).
  static const String symbolChars = r'!#$%&*+-=?@^_~.,:;';
  static const String ambiguousChars = 'Il1O0o';

  /// Zapnuté skupiny znakov (po vynechaní podobných znakov).
  static List<String> groups(GeneratorOptions o) {
    String filter(String chars) => o.avoidAmbiguous
        ? chars.split('').where((c) => !ambiguousChars.contains(c)).join()
        : chars;
    return [
      if (o.lowercase) filter(lowerChars),
      if (o.uppercase) filter(upperChars),
      if (o.digits) filter(digitChars),
      if (o.symbols) filter(symbolChars),
    ];
  }

  /// Vygeneruje heslo. Z každej zapnutej skupiny je aspoň jeden znak,
  /// poradie sa potom náhodne premieša.
  static String generate(GeneratorOptions o, {Random? random}) {
    final rng = random ?? Random.secure();
    final enabled = groups(o);
    if (enabled.isEmpty) {
      throw ArgumentError('Aspoň jedna skupina znakov musí byť zapnutá.');
    }
    if (o.length < enabled.length) {
      throw ArgumentError('Heslo je kratšie ako počet zapnutých skupín.');
    }
    final pool = enabled.join();
    final chars = <String>[
      for (final group in enabled) group[rng.nextInt(group.length)],
      for (var i = enabled.length; i < o.length; i++)
        pool[rng.nextInt(pool.length)],
    ];
    // Fisher–Yates
    for (var i = chars.length - 1; i > 0; i--) {
      final j = rng.nextInt(i + 1);
      final tmp = chars[i];
      chars[i] = chars[j];
      chars[j] = tmp;
    }
    return chars.join();
  }

  /// Približná entropia v bitoch: dĺžka × log2(veľkosť abecedy).
  static double entropyBits(GeneratorOptions o) {
    final poolSize = groups(o).join().length;
    if (poolSize == 0) return 0;
    return o.length * log(poolSize) / ln2;
  }

  static PasswordStrength strengthOf(double bits) {
    if (bits < 50) return PasswordStrength.weak;
    if (bits < 70) return PasswordStrength.fair;
    if (bits < 100) return PasswordStrength.strong;
    return PasswordStrength.veryStrong;
  }
}
