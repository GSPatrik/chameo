import 'package:chameo/src/changelog.dart';
import 'package:chameo/src/l10n.dart';
import 'package:chameo/src/password_generator.dart';
import 'package:chameo/src/platform_bridge.dart';
import 'package:chameo/src/ui/theme.dart';
import 'package:chameo/src/updater.dart';
import 'package:chameo/src/vault_crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('jazyk podľa systému: slovenčina aj pre češtinu, inak angličtina', () {
    expect(resolveLocale(const [Locale('sk', 'SK')]), const Locale('sk'));
    expect(resolveLocale(const [Locale('cs')]), const Locale('sk'));
    expect(resolveLocale(const [Locale('de'), Locale('en', 'US')]), const Locale('en'));
    expect(resolveLocale(const [Locale('de')]), const Locale('en'));
    expect(resolveLocale(null), const Locale('en'));
    expect(localeFor(AppLanguage.system), isNull);
    expect(localeFor(AppLanguage.en), const Locale('en'));
  });

  test('texty existujú v oboch jazykoch a líšia sa', () {
    for (final s in [S.sk, S.en]) {
      for (final text in [
        s.navEncrypt,
        s.encryptTitle,
        s.decryptTitle,
        s.generatorTitle,
        s.trayOpen,
        s.trayNotice,
        s.whatsNew,
        s.aboutBody(appVersion),
        s.copied(45),
        s.copied(null),
        s.updateError(const UpdateException(UpdateError.httpError, 503)),
        s.vaultError(const VaultException(VaultError.wrongPasswordOrCorrupted)),
        s.strength(PasswordStrength.veryStrong),
        s.paletteName(ChameoPalette.sunset),
      ]) {
        expect(text.trim(), isNotEmpty);
      }
    }
    expect(S.sk.encryptTitle, isNot(S.en.encryptTitle));
    expect(S.en.updateError(const UpdateException(UpdateError.httpError, 503)), contains('503'));
  });

  test('zoznam zmien obsahuje aktuálnu verziu (navrchu)', () {
    expect(changelog.first.version, appVersion,
        reason: 'Pri zvýšení verzie doplň záznam do lib/src/changelog.dart.');
    for (final entry in changelog) {
      expect(entry.sk, isNotEmpty);
      expect(entry.en.length, entry.sk.length, reason: 'Verzia ${entry.version}: sk a en majú iný počet bodov.');
    }
  });

  test('čo je nové: len verzie od poslednej videnej', () {
    expect(changesSince(appVersion, appVersion), isEmpty);
    // Aktualizácia z 1.3 (verzia sa ešte neukladala) → všetko od 1.3.0.
    expect(changesSince('', '1.4.1').map((e) => e.version), ['1.4.1', '1.4.0']);
    expect(changesSince('1.3.0', '1.4.0').map((e) => e.version), ['1.4.0']);
    expect(changesSince('1.4.0', '1.4.1').map((e) => e.version), ['1.4.1']);
    expect(changesSince('1.2.0', '1.4.0').map((e) => e.version), ['1.4.0', '1.3.0']);
  });

  test('zdieľaný text: rozpozná zašifrovaný reťazec Chameo', () {
    const vector = 'AQABAgMEBQYHCAkKCwwNDg+goaKjpKWmp6ipqqufWzKwICFZgnqyFrleq77ssOWh5213+71q'
        'ewTNulRzxtuDbvqgKMW57nUHkYmefRNqlXo=';
    expect(VaultCrypto.looksEncrypted(vector), isTrue);
    expect(VaultCrypto.looksEncrypted('  $vector\n'), isTrue);
    expect(VaultCrypto.looksEncrypted('moje-heslo-123'), isFalse);
    expect(VaultCrypto.looksEncrypted('AQAB'), isFalse);
    expect(VaultCrypto.looksEncrypted(''), isFalse);
  });

  test('požiadavka z platformy (zdieľanie, dlaždica)', () {
    expect(IncomingRequest.fromPlatform(null), isNull);
    expect(IncomingRequest.fromPlatform({'text': '   '}), isNull);
    final shared = IncomingRequest.fromPlatform({'text': 'abc'});
    expect(shared?.text, 'abc');
    expect(IncomingRequest.fromPlatform({'page': 'generator'})?.page, 'generator');
  });

  test('odkaz pre Obtainium vedie na repozitár', () {
    expect(obtainiumAddUrl, startsWith('https://apps.obtainium.imranr.dev/redirect.html?r=obtainium://add/'));
    expect(obtainiumAddUrl, endsWith(githubPageUrl));
  });
}
