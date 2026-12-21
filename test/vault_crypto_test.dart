// Testy šifrovacieho jadra. Argon2id beží s reálnymi parametrami (64 MiB),
// takže v debug/JIT režime môže každý test trvať niekoľko sekúnd.
@Timeout(Duration(minutes: 5))
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:chameo/src/vault_crypto.dart';

Uint8List _utf8(String s) => const Utf8Encoder().convert(s);

// Testovací vektor vygenerovaný nezávislou implementáciou v Pythone
// (tools/vault_tool.py: argon2-cffi + cryptography). Ak Dart dá rovnaký
// výsledok, sedí Argon2id, AES-GCM, AAD aj rozloženie bajtov.
const _password = 'správne kôň batéria svorka';
const _plaintext = 'Tajné-heslo_123 ľščťžýáíé';
final _salt = Uint8List.fromList(List.generate(16, (i) => i));
final _nonce = Uint8List.fromList(List.generate(12, (i) => 0xA0 + i));
const _vector =
    'AQABAgMEBQYHCAkKCwwNDg+goaKjpKWmp6ipqqufWzKwICFZgnqyFrleq77ssOWh5213+71q'
    'ewTNulRzxtuDbvqgKMW57nUHkYmefRNqlXo=';

Matcher _throwsVault(VaultError error) => throwsA(
      isA<VaultException>().having((e) => e.error, 'error', error),
    );

void main() {
  test('šifrovanie s pevnou soľou a nonce sedí s Python vektorom', () async {
    final out = await VaultCrypto.encryptWithSaltAndNonce(
      plaintext: _utf8(_plaintext),
      password: _utf8(_password),
      salt: _salt,
      nonce: _nonce,
    );
    expect(out, _vector);
  });

  test('dešifruje Python vektor', () async {
    final clear = await VaultCrypto.decrypt(
      encoded: _vector,
      password: _utf8(_password),
    );
    expect(utf8.decode(clear), _plaintext);
  });

  test('akceptuje base64url bez "=" a zalomené riadky', () async {
    final urlSafe = _vector
        .replaceAll('+', '-')
        .replaceAll('/', '_')
        .replaceAll('=', '');
    final wrapped = '  ${urlSafe.substring(0, 30)}\n${urlSafe.substring(30)}\n';
    final clear = await VaultCrypto.decrypt(
      encoded: wrapped,
      password: _utf8(_password),
    );
    expect(utf8.decode(clear), _plaintext);
  });

  test('tam a späť s náhodnou soľou; dva výstupy sa líšia', () async {
    final pw = _utf8('hlavné');
    final a = await VaultCrypto.encrypt(plaintext: _utf8('tajné'), password: pw);
    final b = await VaultCrypto.encrypt(plaintext: _utf8('tajné'), password: pw);
    expect(a, isNot(b));
    expect(base64.decode(a)[0], VaultCrypto.currentVersion);
    expect(
      base64.decode(a).length,
      VaultCrypto.headerLength + _utf8('tajné').length + VaultCrypto.tagLength,
    );
    expect(
      utf8.decode(await VaultCrypto.decrypt(encoded: a, password: pw)),
      'tajné',
    );
  });

  test('zlé hlavné heslo', () {
    expect(
      VaultCrypto.decrypt(encoded: _vector, password: _utf8('$_password!')),
      _throwsVault(VaultError.wrongPasswordOrCorrupted),
    );
  });

  test('zmenený bajt v zašifrovanom texte', () {
    final data = base64.decode(_vector);
    data[data.length - 20] ^= 0x01;
    expect(
      VaultCrypto.decrypt(encoded: base64.encode(data), password: _utf8(_password)),
      _throwsVault(VaultError.wrongPasswordOrCorrupted),
    );
  });

  test('neznáma verzia', () {
    final data = base64.decode(_vector)..[0] = 2;
    expect(
      VaultCrypto.decrypt(encoded: base64.encode(data), password: _utf8(_password)),
      _throwsVault(VaultError.unsupportedVersion),
    );
  });

  test('neplatné Base64 a príliš krátky vstup', () {
    expect(
      VaultCrypto.decrypt(encoded: 'nie je base64!!', password: _utf8('x')),
      _throwsVault(VaultError.invalidFormat),
    );
    final short = base64.encode(base64.decode(_vector).sublist(0, 40));
    expect(
      VaultCrypto.decrypt(encoded: short, password: _utf8('x')),
      _throwsVault(VaultError.invalidFormat),
    );
  });

  test('prázdne hlavné heslo alebo prázdny vstup', () {
    expect(
      VaultCrypto.decrypt(encoded: _vector, password: Uint8List(0)),
      _throwsVault(VaultError.emptyInput),
    );
    expect(
      VaultCrypto.decrypt(encoded: '  \n ', password: _utf8('x')),
      _throwsVault(VaultError.emptyInput),
    );
  });

  test('wipeBytes prepíše bajty nulami', () {
    final b = Uint8List.fromList([1, 2, 3]);
    wipeBytes(b);
    expect(b, [0, 0, 0]);
  });
}
