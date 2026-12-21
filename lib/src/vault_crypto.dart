/// Šifrovacie jadro. Čistý Dart bez Flutteru, aby sa dalo spustiť v izoláte
/// a otestovať samostatne.
///
/// Formát výstupu, celý zakódovaný štandardným Base64:
///
/// | offset | dĺžka  | obsah                               |
/// |--------|--------|-------------------------------------|
/// | 0      | 1      | verzia formátu (0x01)               |
/// | 1      | 16     | soľ pre Argon2id                    |
/// | 17     | 12     | nonce pre AES-256-GCM               |
/// | 29     | n + 16 | zašifrovaný text + 16-bajtový tag   |
///
/// Prvých 29 bajtov (hlavička) ide do AES-GCM ako AAD, takže zmena verzie,
/// soli alebo nonce sa pri dešifrovaní odhalí.
///
/// Verzia 1: Argon2id v1.3, 64 MiB pamäte, 3 iterácie, paralelizmus 4,
/// 32-bajtový kľúč (RFC 9106, druhé odporúčané nastavenie).
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';

enum VaultError {
  /// Prázdne hlavné heslo alebo prázdny vstup.
  emptyInput,

  /// Nie je to platné Base64 alebo je to príliš krátke.
  invalidFormat,

  /// Prvý bajt nie je známa verzia formátu.
  unsupportedVersion,

  /// GCM tag nesedí: zlé hlavné heslo alebo zmenené dáta.
  wrongPasswordOrCorrupted,
}

class VaultException implements Exception {
  const VaultException(this.error);

  final VaultError error;

  @override
  String toString() => 'VaultException(${error.name})';
}

/// Parametre Argon2id pre jednu verziu formátu.
class KdfParams {
  const KdfParams({
    required this.memoryKiB,
    required this.iterations,
    required this.parallelism,
  });

  final int memoryKiB;
  final int iterations;
  final int parallelism;
}

/// Prepíše obsah zoznamu nulami (ak sa dá – nemodifikovateľný zoznam preskočí).
void wipeBytes(List<int> bytes) {
  try {
    for (var i = 0; i < bytes.length; i++) {
      bytes[i] = 0;
    }
  } on UnsupportedError {
    // Nemodifikovateľný zoznam sa prepísať nedá.
  }
}

abstract final class VaultCrypto {
  static const int currentVersion = 1;
  static const int saltLength = 16;
  static const int nonceLength = 12;
  static const int keyLength = 32;
  static const int tagLength = 16;
  static const int headerLength = 1 + saltLength + nonceLength;

  /// Každá verzia formátu má pevné parametre. Ak by si ich chcel zmeniť,
  /// pridaj verziu 2 – staré reťazce sa budú dať stále dešifrovať.
  static const Map<int, KdfParams> kdfParams = {
    1: KdfParams(memoryKiB: 64 * 1024, iterations: 3, parallelism: 4),
  };

  static final AesGcm _aes = AesGcm.with256bits();

  /// Zašifruje [plaintext] kľúčom odvodeným z [password].
  ///
  /// Bajty [plaintext] a [password] nemení – zmazať ich je úlohou volajúceho.
  static Future<String> encrypt({
    required Uint8List plaintext,
    required Uint8List password,
    Random? random,
  }) {
    final rng = random ?? Random.secure();
    return encryptWithSaltAndNonce(
      plaintext: plaintext,
      password: password,
      salt: _randomBytes(rng, saltLength),
      nonce: _randomBytes(rng, nonceLength),
    );
  }

  /// Ako [encrypt], ale s danou soľou a nonce. Len pre testy – v aplikácii
  /// musia byť soľ aj nonce vždy náhodné.
  static Future<String> encryptWithSaltAndNonce({
    required Uint8List plaintext,
    required Uint8List password,
    required Uint8List salt,
    required Uint8List nonce,
  }) async {
    if (password.isEmpty) {
      throw const VaultException(VaultError.emptyInput);
    }
    if (salt.length != saltLength || nonce.length != nonceLength) {
      throw ArgumentError('Soľ musí mať $saltLength B a nonce $nonceLength B.');
    }

    final header = Uint8List(headerLength)
      ..[0] = currentVersion
      ..setAll(1, salt)
      ..setAll(1 + saltLength, nonce);

    final key = await _deriveKey(password, salt, kdfParams[currentVersion]!);
    try {
      final box = await _aes.encrypt(
        plaintext,
        secretKey: key,
        nonce: nonce,
        aad: header,
      );
      final out = BytesBuilder(copy: false)
        ..add(header)
        ..add(box.cipherText)
        ..add(box.mac.bytes);
      return base64.encode(out.takeBytes());
    } finally {
      key.destroy();
    }
  }

  /// Dešifruje reťazec z [encrypt]. Vráti bajty pôvodného textu (UTF-8).
  ///
  /// Akceptuje aj base64url, chýbajúce '=' a medzery či nové riadky,
  /// ktoré niekedy pridajú správcovia hesiel.
  static Future<Uint8List> decrypt({
    required String encoded,
    required Uint8List password,
  }) async {
    if (password.isEmpty) {
      throw const VaultException(VaultError.emptyInput);
    }
    final data = _decodeBase64(encoded);
    if (data.isEmpty) {
      throw const VaultException(VaultError.invalidFormat);
    }

    final params = kdfParams[data[0]];
    if (params == null) {
      throw const VaultException(VaultError.unsupportedVersion);
    }
    if (data.length < headerLength + tagLength) {
      throw const VaultException(VaultError.invalidFormat);
    }

    final header = Uint8List.sublistView(data, 0, headerLength);
    final salt = Uint8List.sublistView(data, 1, 1 + saltLength);
    final nonce = Uint8List.sublistView(data, 1 + saltLength, headerLength);
    final cipherText =
        Uint8List.sublistView(data, headerLength, data.length - tagLength);
    final tag = Uint8List.sublistView(data, data.length - tagLength);

    final key = await _deriveKey(password, salt, params);
    try {
      final clear = await _aes.decrypt(
        SecretBox(cipherText, nonce: nonce, mac: Mac(tag)),
        secretKey: key,
        aad: header,
      );
      if (clear is Uint8List) return clear;
      final copy = Uint8List.fromList(clear);
      wipeBytes(clear);
      return copy;
    } on SecretBoxAuthenticationError {
      throw const VaultException(VaultError.wrongPasswordOrCorrupted);
    } finally {
      key.destroy();
    }
  }

  /// Argon2id: heslo + soľ → 256-bitový kľúč.
  ///
  /// Vrátený kľúč sa pri `destroy()` prepíše nulami.
  static Future<SecretKeyData> _deriveKey(
    Uint8List password,
    Uint8List salt,
    KdfParams p,
  ) async {
    final kdf = DartArgon2id(
      parallelism: p.parallelism,
      memory: p.memoryKiB,
      iterations: p.iterations,
      hashLength: keyLength,
    );
    // Heslo obalíme bez kopírovania; jeho bajty zmaže volajúci.
    final passwordKey = SecretKeyData(password);
    SecretKey? derived;
    try {
      derived = await kdf.deriveKey(secretKey: passwordKey, nonce: salt);
      final derivedData = await derived.extract();
      final keyBytes = Uint8List.fromList(derivedData.bytes);
      wipeBytes(derivedData.bytes);
      return SecretKeyData(keyBytes, overwriteWhenDestroyed: true);
    } finally {
      derived?.destroy();
      passwordKey.destroy();
    }
  }

  /// Vyzerá [text] ako výstup Chameo? (Base64, známa verzia, dosť dlhý.)
  /// Nič nedešifruje – slúži len na rozhodnutie, kam vložiť zdieľaný text.
  static bool looksEncrypted(String text) {
    try {
      final data = _decodeBase64(text.trim());
      return data.length >= headerLength + tagLength && kdfParams.containsKey(data[0]);
    } on VaultException {
      return false;
    }
  }

  static Uint8List _decodeBase64(String input) {
    final compact = input.replaceAll(RegExp(r'\s'), '');
    if (compact.isEmpty) {
      throw const VaultException(VaultError.emptyInput);
    }
    try {
      // normalize() prevedie base64url na base64 a doplní '='.
      return base64.decode(base64.normalize(compact));
    } on FormatException {
      throw const VaultException(VaultError.invalidFormat);
    }
  }

  static Uint8List _randomBytes(Random rng, int length) {
    final out = Uint8List(length);
    for (var i = 0; i < length; i++) {
      out[i] = rng.nextInt(256);
    }
    return out;
  }
}
