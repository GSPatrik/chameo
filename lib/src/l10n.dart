// Texty aplikácie v slovenčine a angličtine.
//
// Každý text je tu raz, slovenská a anglická verzia vedľa seba:
//   String get copy => _('Kopírovať', 'Copy');
// V UI: `final s = S.of(context); Text(s.copy)`.

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'password_generator.dart';
import 'ui/theme.dart';
import 'updater.dart';
import 'vault_crypto.dart';

enum AppLanguage { system, sk, en }

const supportedLocales = [Locale('sk'), Locale('en')];

/// Jazyk podľa nastavenia; „podľa systému“ = prvý jazyk zariadenia, ktorý
/// poznáme (slovenčinu dostanú aj Česi), inak angličtina.
Locale resolveLocale(List<Locale>? preferred) {
  for (final locale in preferred ?? const <Locale>[]) {
    switch (locale.languageCode) {
      case 'sk' || 'cs':
        return const Locale('sk');
      case 'en':
        return const Locale('en');
    }
  }
  return const Locale('en');
}

Locale? localeFor(AppLanguage language) => switch (language) {
      AppLanguage.system => null,
      AppLanguage.sk => const Locale('sk'),
      AppLanguage.en => const Locale('en'),
    };

class SDelegate extends LocalizationsDelegate<S> {
  const SDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<S> load(Locale locale) =>
      SynchronousFuture(locale.languageCode == 'sk' ? S.sk : S.en);

  @override
  bool shouldReload(SDelegate old) => false;
}

@immutable
class S {
  const S._(this.isSlovak);

  static const sk = S._(true);
  static const en = S._(false);

  final bool isSlovak;

  static S of(BuildContext context) => Localizations.of<S>(context, S) ?? S.sk;

  String _(String sk, String en) => isSlovak ? sk : en;

  // --- Všeobecné ---------------------------------------------------------
  String get appTagline => _('Offline · nič citlivé sa neukladá', 'Offline · nothing sensitive is stored');
  String get working => _('Pracujem…', 'Working…');
  String get derivingKey => _('Odvodzujem kľúč…', 'Deriving key…');
  String get show => _('Zobraziť', 'Show');
  String get hide => _('Skryť', 'Hide');
  String get copy => _('Kopírovať', 'Copy');
  String get clearNow => _('Vymazať teraz', 'Clear now');
  String get clearAll => _('Vymazať všetko', 'Clear all');
  String get cancel => _('Zrušiť', 'Cancel');
  String get gotIt => _('Rozumiem', 'Got it');
  String get forget => _('Zabudnúť', 'Forget');
  String get masterPassword => _('Hlavné heslo', 'Master password');
  String get repeatMasterPassword => _('Zopakuj hlavné heslo', 'Repeat master password');
  String get enterMasterPassword => _('Zadaj hlavné heslo.', 'Enter the master password.');
  String get masterExpired => _(
        'Zapamätané hlavné heslo medzitým vypršalo – zadaj ho znova.',
        'The remembered master password has expired – enter it again.',
      );
  String copied(int? clearSeconds) => clearSeconds == null
      ? _('Skopírované.', 'Copied.')
      : _('Skopírované. Schránka sa vymaže o $clearSeconds s.',
          'Copied. The clipboard clears in $clearSeconds s.');
  String clipboardClearsIn(int seconds) =>
      _('Schránka sa vymaže o $seconds s', 'Clipboard clears in $seconds s');

  // --- Navigácia ---------------------------------------------------------
  String get navEncrypt => _('Zašifrovať', 'Encrypt');
  String get navDecrypt => _('Dešifrovať', 'Decrypt');
  String get navGenerator => _('Generátor', 'Generator');
  String get navSettings => _('Nastavenia', 'Settings');

  // --- Bočné panely ------------------------------------------------------
  String get offlineMode => _('Offline režim', 'Offline mode');
  String get offlineText =>
      _('Heslá sa nikam neukladajú ani neposielajú.', 'Passwords are never stored or sent anywhere.');
  String get howItWorks => _('Ako to funguje', 'How it works');
  String get clipboard => _('Schránka', 'Clipboard');
  String clearsIn(int seconds) => _('Vymaže sa o $seconds s', 'Clears in $seconds s');
  String get nothingToClear => _('Nič nečaká na vymazanie', 'Nothing waiting to be cleared');
  String get cipher => _('Šifra', 'Cipher');
  String get cipherText => _('AES-256-GCM s náhodným nonce', 'AES-256-GCM with a random nonce');
  String get key => _('Kľúč', 'Key');
  String get keyText => _('Argon2id · 64 MiB · 3 iterácie', 'Argon2id · 64 MiB · 3 iterations');
  String get storage => _('Úložisko', 'Storage');
  String get storageText =>
      _('Heslá nikdy – uložia sa len nastavenia', 'Never passwords – only settings are saved');

  // --- Chyby šifrovania --------------------------------------------------
  String vaultError(Object error) {
    if (error is VaultException) {
      return switch (error.error) {
        VaultError.emptyInput => _('Vyplň všetky polia.', 'Fill in all fields.'),
        VaultError.invalidFormat => _(
            'Toto nie je platný zašifrovaný text (zlé Base64 alebo príliš krátky).',
            "This isn't valid encrypted text (bad Base64 or too short).",
          ),
        VaultError.unsupportedVersion => _(
            'Neznáma verzia formátu – text nepochádza z aplikácie Chameo alebo je poškodený.',
            "Unknown format version – the text isn't from Chameo or is damaged.",
          ),
        VaultError.wrongPasswordOrCorrupted => _(
            'Nesprávne hlavné heslo alebo bol text zmenený.',
            'Wrong master password, or the text was changed.',
          ),
      };
    }
    return _('Nastala neočakávaná chyba.', 'Something unexpected went wrong.');
  }

  // --- Zapamätané hlavné heslo -------------------------------------------
  String get masterRemembered => _('Hlavné heslo je zapamätané', 'Master password remembered');
  String get masterRememberedHint =>
      _('Len v pamäti, kým je Chameo otvorené.', 'In memory only, while Chameo is open.');

  // --- Šifrovanie --------------------------------------------------------
  String get encryptTitle => _('Zašifruj heslo', 'Encrypt a password');
  String get encryptSubtitle => _(
        'Výsledok je jeden riadok textu – vlož si ho do správcu hesiel.',
        'The result is a single line of text – paste it into your password manager.',
      );
  String get whatToEncrypt => _('Čo chceš zašifrovať', 'What to encrypt');
  String get password => _('Heslo', 'Password');
  String get generateStrong => _('Vygenerovať silné heslo', 'Generate a strong password');
  String get generatedStrong =>
      _('Vygenerované silné heslo (20 znakov).', 'Generated a strong password (20 characters).');
  String get enterSecret =>
      _('Zadaj heslo, ktoré chceš zašifrovať.', 'Enter the password you want to encrypt.');
  String get mastersDontMatch => _('Hlavné heslá sa nezhodujú.', "The master passwords don't match.");
  String get masterHelper => _(
        'Aspoň 12 znakov alebo 4 náhodné slová. Ak ho zabudneš, heslo sa nedá obnoviť.',
        "At least 12 characters or 4 random words. If you forget it, the password can't be recovered.",
      );
  String get rememberAfterEncrypt => _(
        'Po zašifrovaní si ho Chameo zapamätá, kým je otvorené.',
        "After encrypting, Chameo remembers it while it's open.",
      );
  String get encryptButton => _('Zašifrovať', 'Encrypt');
  String get encryptDone => _('Hotovo – vlož do správcu hesiel', 'Done – paste into your password manager');

  // --- Dešifrovanie ------------------------------------------------------
  String get decryptTitle => _('Dešifruj heslo', 'Decrypt a password');
  String get decryptSubtitle => _(
        'Vlož text zo správcu hesiel a zadaj hlavné heslo.',
        'Paste the text from your password manager and enter the master password.',
      );
  String get encryptedText => _('Zašifrovaný text', 'Encrypted text');
  String get encryptedTextLabel => _('Text začínajúci napr. AQ…', 'Text starting with e.g. AQ…');
  String get pasteFromClipboard => _('Vložiť zo schránky', 'Paste from clipboard');
  String get pasteEncrypted => _('Vlož zašifrovaný text.', 'Paste the encrypted text.');
  String get rememberedDoesntMatch => _(
        'Zapamätané hlavné heslo k tomuto textu nesedí (alebo bol text zmenený). '
            'Ak je zašifrovaný iným heslom, ťukni na Zabudnúť a zadaj ho.',
        "The remembered master password doesn't match this text (or the text was changed). "
            'If it was encrypted with another password, tap Forget and enter it.',
      );
  String get decryptButton => _('Dešifrovať', 'Decrypt');
  String get decryptedPassword => _('Dešifrované heslo', 'Decrypted password');
  String get fromShare => _('Vložené zo zdieľania.', 'Added from share.');

  // --- Generátor ---------------------------------------------------------
  String get generatorTitle => _('Generátor hesiel', 'Password generator');
  String get generatorSubtitle => _(
        'Silné náhodné heslo, ktoré si nemusíš pamätať. Rovno ho zašifruj.',
        "A strong random password you don't need to remember. Encrypt it right away.",
      );
  String get generatorOptions => _('Nastavenia', 'Options');
  String get length => _('Dĺžka', 'Length');
  String characters(int n) => _('$n znakov', '$n characters');
  String get lowercase => _('Malé písmená', 'Lowercase letters');
  String get uppercase => _('Veľké písmená', 'Uppercase letters');
  String get digits => _('Číslice', 'Digits');
  String get symbols => _('Symboly', 'Symbols');
  String get avoidAmbiguous => _('Vynechať podobné znaky', 'Avoid look-alike characters');
  String get avoidAmbiguousSample => _('bez I l 1 O 0 o', 'no I l 1 O 0 o');
  String get newPassword => _('Nové', 'New');
  String strength(PasswordStrength strength) => switch (strength) {
        PasswordStrength.weak => _('Slabé', 'Weak'),
        PasswordStrength.fair => _('Priemerné', 'Fair'),
        PasswordStrength.strong => _('Silné', 'Strong'),
        PasswordStrength.veryStrong => _('Veľmi silné', 'Very strong'),
      };
  String bits(int n) => _('≈ $n bitov', '≈ $n bits');

  // --- Nastavenia --------------------------------------------------------
  String get settingsSubtitle => _(
        'Na disk sa ukladajú len tieto nastavenia – nikdy heslá.',
        'Only these settings are saved to disk – never passwords.',
      );
  String get appearance => _('Vzhľad', 'Appearance');
  String get mode => _('Režim', 'Mode');
  String get modeSystem => _('Podľa systému', 'System');
  String get modeLight => _('Svetlý', 'Light');
  String get modeDark => _('Tmavý', 'Dark');
  String get amoled => _('AMOLED čierna', 'AMOLED black');
  String get amoledOnlyDark => _('Platí len v tmavom režime', 'Only applies in dark mode');
  String get amoledHint => _(
        'Úplne čierne pozadie, šetrí batériu na OLED displejoch',
        'Pure black background, saves battery on OLED screens',
      );
  String get colors => _('Farby', 'Colors');
  String paletteName(ChameoPalette palette) => switch (palette) {
        ChameoPalette.chameleon => _('Chameleón', 'Chameleon'),
        ChameoPalette.amethyst => _('Ametyst', 'Amethyst'),
        ChameoPalette.forest => _('Les', 'Forest'),
        ChameoPalette.ocean => _('Oceán', 'Ocean'),
        ChameoPalette.sunset => _('Západ slnka', 'Sunset'),
        ChameoPalette.gold => _('Zlato', 'Gold'),
      };

  String get language => _('Jazyk', 'Language');
  String get languageSystem => _('Podľa systému', 'System');

  String get clipboardAutoClear => _('Automaticky mazať schránku', 'Clear clipboard automatically');
  String get clipboardAutoClearOn => _(
        'Skopírované heslo sa zo schránky po čase vymaže.',
        'Copied passwords are removed from the clipboard after a while.',
      );
  String get clipboardAutoClearOff => _(
        'Skopírované heslá zostanú v schránke, kým ich neprepíšeš.',
        'Copied passwords stay in the clipboard until you overwrite them.',
      );
  String get clearAfter => _('Vymazať po', 'Clear after');

  String get rememberMaster => _('Pamätať, kým je Chameo otvorené', 'Remember while Chameo is open');
  String get rememberMasterHint => _(
        'Len v pamäti zariadenia, nikam sa neukladá. Po zatvorení appky zmizne.',
        'Kept in memory only, never saved. Gone when the app closes.',
      );
  String get forgetAfterIdle => _('Zabudnúť po nečinnosti', 'Forget after inactivity');
  String forgetChoice(int minutes) => switch (minutes) {
        0 => _('Až pri zatvorení', 'When closed'),
        60 => _('1 hodine', '1 hour'),
        _ => '$minutes min',
      };
  String get vaultHas => _('Hlavné heslo je teraz zapamätané.', 'The master password is remembered now.');
  String get vaultEmpty => _(
        'Zapamätá sa po prvom šifrovaní alebo dešifrovaní, alebo ho nastav teraz.',
        'It will be remembered after the first encryption or decryption, or set it now.',
      );
  String get vaultOff =>
      _('Vypnuté – hlavné heslo zadávaš zakaždým.', 'Off – you enter the master password every time.');
  String get setNow => _('Nastaviť', 'Set');
  String get setMasterTitle => _('Nastaviť hlavné heslo', 'Set master password');
  String get setMasterBody => _(
        'Chameo si ho zapamätá len v pamäti, kým je otvorené. Ak je iné ako to, '
            'ktorým sú heslá zašifrované, dešifrovanie zlyhá.',
        "Chameo keeps it in memory only while it's open. If it differs from the one "
            'your passwords were encrypted with, decryption will fail.',
      );
  String get passwordsDontMatch => _('Heslá sa nezhodujú.', "The passwords don't match.");
  String get remember => _('Zapamätať', 'Remember');

  String get desktop => _('Počítač', 'Desktop');
  String get closeToTray => _('Zatvorením okna skryť do lišty', 'Close to the system tray');
  String get closeToTrayHint => _(
        'Chameo ostane v lište pri hodinách. Ukončíš ho cez jej menu (pravé tlačidlo).',
        'Chameo stays in the tray next to the clock. Quit it from the tray menu (right-click).',
      );
  String get shortcuts => _('Klávesové skratky', 'Keyboard shortcuts');
  String get trayNotice => _(
        'Chameo beží ďalej v lište. Ukončíš ho pravým tlačidlom na ikonu.',
        'Chameo keeps running in the tray. Right-click the icon to quit.',
      );
  String get trayOpen => _('Otvoriť Chameo', 'Open Chameo');
  String get trayQuit => _('Ukončiť', 'Quit');

  String get updates => _('Aktualizácie', 'Updates');
  String get noRelease => _('Zatiaľ nie je zverejnená žiadna verzia.', 'No version has been published yet.');
  String upToDate(String version) =>
      _('Máš najnovšiu verziu ($version).', 'You have the latest version ($version).');
  String get updateCheckFailed => _('Kontrola aktualizácií zlyhala.', 'Checking for updates failed.');
  String get apkDownloading => _(
        'APK sa sťahuje v prehliadači – po stiahnutí ho otvor a nainštaluj.',
        'The APK is downloading in your browser – open it when done to install.',
      );
  String get updateFailed => _(
        'Aktualizácia zlyhala. Stiahni ju ručne z GitHubu.',
        'The update failed. Download it manually from GitHub.',
      );
  String localBuild(String version) => _(
        'Kontrola aktualizácií funguje vo verzii stiahnutej z GitHubu. Táto verzia '
            '($version) bola zostavená lokálne.',
        'Update checks work in the version downloaded from GitHub. This version '
            '($version) was built locally.',
      );
  String installedVersion(String version) => _(
        'Nainštalovaná verzia $version. Na internet sa Chameo pripojí len po stlačení tlačidla.',
        'Installed version $version. Chameo only connects to the internet when you press the button.',
      );
  String get checking => _('Kontrolujem…', 'Checking…');
  String get checkUpdates => _('Skontrolovať aktualizácie', 'Check for updates');
  String versionAvailable(String version) =>
      _('Je dostupná verzia $version', 'Version $version is available');
  String downloading(int percent) => _('Sťahujem… $percent %', 'Downloading… $percent %');
  String get downloadAndInstall => _('Stiahnuť a nainštalovať', 'Download and install');
  String get download => _('Stiahnuť', 'Download');
  String installQuestion(String version) => _('Nainštalovať $version?', 'Install $version?');
  String get installBody => _(
        'Chameo sa zavrie, nainštaluje sa nová verzia a znova sa otvorí. '
            'Zapamätané hlavné heslo sa zabudne a schránka sa vymaže.',
        'Chameo will close, install the new version and reopen. '
            'The remembered master password is forgotten and the clipboard is cleared.',
      );
  String get later => _('Neskôr', 'Later');
  String get install => _('Nainštalovať', 'Install');
  String get obtainiumTitle => _('Automatické aktualizácie', 'Automatic updates');
  String get obtainiumBody => _(
        'Obtainium ti nové verzie ponúkne samo, aj keď Chameo neotvoríš. '
            'Najprv si ho nainštaluj, potom ťukni na tlačidlo.',
        "Obtainium offers new versions automatically, even when you don't open Chameo. "
            'Install it first, then tap the button.',
      );
  String get addToObtainium => _('Pridať do Obtainium', 'Add to Obtainium');
  String updateError(UpdateException e) => switch (e.kind) {
        UpdateError.unexpectedResponse =>
          _('Neočakávaná odpoveď GitHubu.', 'Unexpected response from GitHub.'),
        UpdateError.httpError => _('GitHub odpovedal chybou ${e.code}. Skús neskôr.',
            'GitHub returned error ${e.code}. Try again later.'),
        UpdateError.offline => _('Nie je pripojenie na internet.', 'No internet connection.'),
        UpdateError.timeout =>
          _('GitHub neodpovedá. Skús neskôr.', "GitHub isn't responding. Try again later."),
        UpdateError.tls =>
          _('Zabezpečené spojenie s GitHubom zlyhalo.', 'The secure connection to GitHub failed.'),
        UpdateError.downloadFailed => _('Sťahovanie zlyhalo (${e.code}).', 'Download failed (${e.code}).'),
      };

  String get about => _('O aplikácii', 'About');
  String get howChameoWorks => _('Ako funguje Chameo', 'How Chameo works');
  String aboutBody(String version) => _(
        'Z hlavného hesla a náhodnej 16-bajtovej soli sa cez Argon2id '
            '(64 MiB, 3 iterácie) odvodí 256-bitový kľúč. Heslo sa zašifruje '
            'cez AES-256-GCM s náhodným 12-bajtovým nonce.\n\n'
            'Výsledok je Base64 z [verzia | soľ | nonce | šifrovaný text + tag]. '
            'Ten si ulož do správcu hesiel.\n\n'
            'Chameo nemá databázu. Hlavné heslo, kľúč ani heslá sa nikde neukladajú – '
            'na disk ide len súbor s nastaveniami. Hlavné heslo si môže pamätať v '
            'pamäti, kým je appka otvorená. Keď appku prepneš preč, polia sa vymažú.\n\n'
            'Na internet sa pripojí jedine po ťuknutí na „Skontrolovať aktualizácie“.\n\n'
            'Ak zabudneš hlavné heslo, zašifrované heslá sa obnoviť nedajú.\n\n'
            'Verzia $version',
        'A 256-bit key is derived from the master password and a random 16-byte salt '
            'with Argon2id (64 MiB, 3 iterations). The password is encrypted with '
            'AES-256-GCM and a random 12-byte nonce.\n\n'
            'The result is Base64 of [version | salt | nonce | ciphertext + tag]. '
            'Store it in your password manager.\n\n'
            'Chameo has no database. The master password, the key and your passwords are '
            'never saved – only a settings file goes to disk. The master password can be '
            'kept in memory while the app is open. When you switch away, the fields are cleared.\n\n'
            'It only goes online when you tap “Check for updates”.\n\n'
            "If you forget the master password, encrypted passwords can't be recovered.\n\n"
            'Version $version',
      );
  String get whatsNew => _('Čo je nové', "What's new");
  String whatsNewIn(String version) => _('Čo je nové vo verzii $version', "What's new in $version");
  String get nice => _('Super', 'Nice');
}
