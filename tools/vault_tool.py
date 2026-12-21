#!/usr/bin/env python3
"""
Záložný nástroj pre formát Chameo (verzia 1).

Robí presne to isté ako aplikácia, takže keby si ju niekedy nemal po ruke,
svoje heslá dešifruješ aj týmto skriptom. Nič neukladá a nič neposiela.

Inštalácia:  pip install argon2-cffi cryptography
Použitie:    python vault_tool.py decrypt
             python vault_tool.py encrypt

Formát (celé zakódované ako Base64):
    1 B   verzia (0x01)
    16 B  soľ pre Argon2id
    12 B  nonce pre AES-256-GCM
    n B   zašifrovaný text
    16 B  GCM tag
Prvých 29 bajtov (verzia + soľ + nonce) je AAD pre AES-GCM.
Verzia 1: Argon2id v1.3, 64 MiB, 3 iterácie, paralelizmus 4, kľúč 32 B.

Pozn.: Python nevie spoľahlivo mazať dáta z pamäte, skript je len záloha.
"""
import argparse
import base64
import binascii
import getpass
import os
import re
import sys

from argon2.low_level import Type, hash_secret_raw
from cryptography.exceptions import InvalidTag
from cryptography.hazmat.primitives.ciphers.aead import AESGCM

SALT_LEN = 16
NONCE_LEN = 12
TAG_LEN = 16
KEY_LEN = 32
HEADER_LEN = 1 + SALT_LEN + NONCE_LEN
CURRENT_VERSION = 1
KDF_PARAMS = {
    1: dict(memory_cost=64 * 1024, time_cost=3, parallelism=4),
}


class VaultError(Exception):
    pass


def derive_key(password: bytes, salt: bytes, version: int) -> bytearray:
    params = KDF_PARAMS[version]
    return bytearray(
        hash_secret_raw(
            secret=password,
            salt=salt,
            hash_len=KEY_LEN,
            type=Type.ID,
            version=19,  # Argon2 v1.3
            **params,
        )
    )


def _wipe(buf: bytearray) -> None:
    for i in range(len(buf)):
        buf[i] = 0


def encrypt(plaintext: str, password: str, *, salt: bytes = None, nonce: bytes = None) -> str:
    if not password:
        raise VaultError("Hlavné heslo je prázdne.")
    salt = os.urandom(SALT_LEN) if salt is None else salt
    nonce = os.urandom(NONCE_LEN) if nonce is None else nonce
    if len(salt) != SALT_LEN or len(nonce) != NONCE_LEN:
        raise ValueError("Zlá dĺžka soli alebo nonce.")
    header = bytes([CURRENT_VERSION]) + salt + nonce
    key = derive_key(password.encode("utf-8"), salt, CURRENT_VERSION)
    try:
        ct_and_tag = AESGCM(bytes(key)).encrypt(nonce, plaintext.encode("utf-8"), header)
    finally:
        _wipe(key)
    return base64.b64encode(header + ct_and_tag).decode("ascii")


def _decode(encoded: str) -> bytes:
    compact = re.sub(r"\s+", "", encoded)
    if not compact:
        raise VaultError("Prázdny vstup.")
    compact = compact.replace("-", "+").replace("_", "/")
    compact += "=" * (-len(compact) % 4)
    try:
        return base64.b64decode(compact, validate=True)
    except (binascii.Error, ValueError) as e:
        raise VaultError("Text nie je platné Base64.") from e


def decrypt(encoded: str, password: str) -> str:
    if not password:
        raise VaultError("Hlavné heslo je prázdne.")
    data = _decode(encoded)
    version = data[0]
    if version not in KDF_PARAMS:
        raise VaultError(f"Nepodporovaná verzia formátu: {version}.")
    if len(data) < HEADER_LEN + TAG_LEN:
        raise VaultError("Text je príliš krátky.")
    header = data[:HEADER_LEN]
    salt = data[1 : 1 + SALT_LEN]
    nonce = data[1 + SALT_LEN : HEADER_LEN]
    key = derive_key(password.encode("utf-8"), salt, version)
    try:
        plaintext = AESGCM(bytes(key)).decrypt(nonce, data[HEADER_LEN:], header)
    except InvalidTag as e:
        raise VaultError("Nesprávne hlavné heslo alebo bol text zmenený.") from e
    finally:
        _wipe(key)
    return plaintext.decode("utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description="Záložný nástroj Chameo (formát v1).")
    parser.add_argument("mode", choices=["encrypt", "decrypt"])
    args = parser.parse_args()
    try:
        if args.mode == "encrypt":
            secret = getpass.getpass("Heslo na zašifrovanie: ")
            master = getpass.getpass("Hlavné heslo: ")
            if master != getpass.getpass("Zopakuj hlavné heslo: "):
                print("Hlavné heslá sa nezhodujú.", file=sys.stderr)
                return 1
            print(encrypt(secret, master))
        else:
            encoded = input("Zašifrovaný text: ")
            master = getpass.getpass("Hlavné heslo: ")
            print(decrypt(encoded, master))
    except VaultError as e:
        print(f"Chyba: {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
