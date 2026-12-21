import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:chameo/src/password_generator.dart';

void main() {
  test('predvolené heslo má 20 znakov zo správnej abecedy', () {
    const o = GeneratorOptions();
    final pool = PasswordGenerator.groups(o).join();
    for (var i = 0; i < 50; i++) {
      final pw = PasswordGenerator.generate(o);
      expect(pw.length, 20);
      expect(pw.split('').every(pool.contains), isTrue);
    }
  });

  test('každá zapnutá skupina je v hesle zastúpená', () {
    const o = GeneratorOptions(length: 8);
    final groups = PasswordGenerator.groups(o);
    for (var i = 0; i < 200; i++) {
      final pw = PasswordGenerator.generate(o);
      for (final group in groups) {
        expect(pw.split('').any(group.contains), isTrue, reason: pw);
      }
    }
  });

  test('vynechá podobné znaky', () {
    const o = GeneratorOptions(length: 64);
    for (var i = 0; i < 50; i++) {
      final pw = PasswordGenerator.generate(o);
      for (final c in PasswordGenerator.ambiguousChars.split('')) {
        expect(pw.contains(c), isFalse, reason: pw);
      }
    }
  });

  test('iba číslice', () {
    const o = GeneratorOptions(
      length: 12,
      lowercase: false,
      uppercase: false,
      symbols: false,
      avoidAmbiguous: false,
    );
    final pw = PasswordGenerator.generate(o, random: Random(1));
    expect(RegExp(r'^[0-9]{12}$').hasMatch(pw), isTrue);
  });

  test('bez skupín alebo prikrátke heslo vyhodí chybu', () {
    const none = GeneratorOptions(
      lowercase: false,
      uppercase: false,
      digits: false,
      symbols: false,
    );
    expect(() => PasswordGenerator.generate(none), throwsArgumentError);
    expect(
      () => PasswordGenerator.generate(const GeneratorOptions(length: 3)),
      throwsArgumentError,
    );
  });

  test('entropia a sila', () {
    const digitsOnly = GeneratorOptions(
      length: 10,
      lowercase: false,
      uppercase: false,
      symbols: false,
    );
    // 8 číslic (bez 0 a 1) → 10 × log2(8) = 30 bitov
    expect(PasswordGenerator.entropyBits(digitsOnly), closeTo(30, 1e-9));
    expect(PasswordGenerator.strengthOf(30), PasswordStrength.weak);
    expect(PasswordGenerator.strengthOf(60), PasswordStrength.fair);
    expect(PasswordGenerator.strengthOf(80), PasswordStrength.strong);
    expect(
      PasswordGenerator.strengthOf(
          PasswordGenerator.entropyBits(const GeneratorOptions())),
      PasswordStrength.veryStrong,
    );
  });
}
