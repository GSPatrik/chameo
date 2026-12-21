import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:chameo/src/master_vault.dart';

void main() {
  Uint8List bytes(String s) => Uint8List.fromList(s.codeUnits);

  test('zapamätá si kópiu a vydáva kópie', () {
    final vault = MasterPasswordVault();
    final original = bytes('tajne');
    vault.remember(original);
    original.fillRange(0, original.length, 0); // volajúci si svoje zmaže
    expect(vault.hasPassword, isTrue);

    final first = vault.take()!;
    expect(String.fromCharCodes(first), 'tajne');
    first.fillRange(0, first.length, 0); // použitie a zmazanie kópie
    expect(String.fromCharCodes(vault.take()!), 'tajne');
    vault.dispose();
  });

  test('zabudnúť', () {
    final vault = MasterPasswordVault()..remember(bytes('x'));
    var notified = 0;
    vault.addListener(() => notified++);
    vault.forget();
    expect(vault.hasPassword, isFalse);
    expect(vault.take(), isNull);
    expect(notified, 1);
    vault.dispose();
  });

  test('vypnuté pamätanie nič neuloží a vypnutie zabudne', () {
    final vault = MasterPasswordVault();
    vault.configure(enabled: false, forgetAfter: null);
    vault.remember(bytes('x'));
    expect(vault.hasPassword, isFalse);

    vault.configure(enabled: true, forgetAfter: null);
    vault.remember(bytes('x'));
    expect(vault.hasPassword, isTrue);
    vault.configure(enabled: false, forgetAfter: null);
    expect(vault.hasPassword, isFalse);
    vault.dispose();
  });

  test('po nečinnosti zabudne (aj keď časovač nebežal, napr. iOS v pozadí)', () {
    var now = DateTime(2026, 1, 1, 12);
    final vault = MasterPasswordVault(clock: () => now);
    vault.configure(enabled: true, forgetAfter: const Duration(minutes: 15));
    vault.remember(bytes('x'));

    now = now.add(const Duration(minutes: 10));
    expect(vault.take(), isNotNull); // použitie predĺži čas

    now = now.add(const Duration(minutes: 14));
    vault.checkDeadline();
    expect(vault.hasPassword, isTrue);

    now = now.add(const Duration(minutes: 2));
    vault.checkDeadline();
    expect(vault.hasPassword, isFalse);
    vault.dispose();
  });
}
