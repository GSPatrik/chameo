// Spúšťa šifrovanie mimo UI vlákna, aby Argon2id (pár sekúnd) nezamrazil
// aplikáciu. Funkcie sú top-level, aby izolát nedostal kópiu stavu widgetu.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'vault_crypto.dart';

/// Hlavné heslo z textového poľa ako UTF-8 bajty (dajú sa neskôr zmazať).
Uint8List masterBytes(String text) => const Utf8Encoder().convert(text);

/// Zašifruje [plaintext] hlavným heslom. Vráti Base64 reťazec.
///
/// [masterPassword] prevezme a po použití ho prepíše nulami.
Future<String> encryptInBackground({
  required String plaintext,
  required Uint8List masterPassword,
}) async {
  final pt = const Utf8Encoder().convert(plaintext);
  try {
    return await compute(_encryptEntry, (pt, masterPassword), debugLabel: 'encrypt');
  } finally {
    wipeBytes(pt);
    wipeBytes(masterPassword);
  }
}

/// Dešifruje reťazec hlavným heslom. Vráti pôvodný text.
///
/// [masterPassword] prevezme a po použití ho prepíše nulami.
/// Pri chybe vyhodí [VaultException].
Future<String> decryptInBackground({
  required String encoded,
  required Uint8List masterPassword,
}) async {
  try {
    return await compute(_decryptEntry, (encoded, masterPassword), debugLabel: 'decrypt');
  } finally {
    wipeBytes(masterPassword);
  }
}

// Bežia v samostatnom izoláte. Bajty, ktoré sem prídu, sú kópie –
// preto sa mažú aj tu, aj u volajúceho.

Future<String> _encryptEntry((Uint8List, Uint8List) message) async {
  final (pt, pw) = message;
  try {
    return await VaultCrypto.encrypt(plaintext: pt, password: pw);
  } finally {
    wipeBytes(pt);
    wipeBytes(pw);
  }
}

Future<String> _decryptEntry((String, Uint8List) message) async {
  final (encoded, pw) = message;
  try {
    final clear = await VaultCrypto.decrypt(encoded: encoded, password: pw);
    try {
      return utf8.decode(clear);
    } on FormatException {
      throw const VaultException(VaultError.invalidFormat);
    } finally {
      wipeBytes(clear);
    }
  } finally {
    wipeBytes(pw);
  }
}
