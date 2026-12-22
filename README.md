<p align="center"><img src="assets/branding/logo_lockup.png" alt="Chameo" width="520"></p>

# Chameo

*Ako chameleón: text zmení podobu, aby zapadol a nebol čitateľný – no pod povrchom je stále ten istý.*

Šifrovač hesiel pre Android, Windows, macOS, Linux a iOS (Flutter).
Zašifruje heslo hlavným heslom do jedného Base64 reťazca, ktorý si vložíš do
správcu hesiel, a vie ho dešifrovať späť. Má aj generátor silných hesiel.

## Stiahnuť
a
| | |
|---|---|
| **Windows** | [Chameo-Setup.exe](https://github.com/GSPatrik/chameo/releases/latest/download/Chameo-Setup.exe) – spusti a nainštaluj (bez práv správcu, so zástupcom v Štarte) |
| **Android** | [Chameo.apk](https://github.com/GSPatrik/chameo/releases/latest/download/Chameo.apk) – otvor priamo v mobile a nainštaluj |
| Všetky verzie | [Releases](https://github.com/GSPatrik/chameo/releases) |

Odkazy vždy vedú na najnovšiu verziu. Aktualizácia neskôr: v appke
**Nastavenia → Skontrolovať aktualizácie** (na Windows sa stiahne a nainštaluje
sama, na Androide sa stiahne nové APK).

**Automatické aktualizácie na Androide:** nainštaluj si
[Obtainium](https://github.com/ImranR98/Obtainium) a potom ťukni na
[<img src="https://raw.githubusercontent.com/ImranR98/Obtainium/main/assets/graphics/badge_obtainium.png" alt="Get it on Obtainium" height="40" align="center">](https://apps.obtainium.imranr.dev/redirect.html?r=obtainium://add/https://github.com/GSPatrik/chameo)
(alebo v appke **Nastavenia → Aktualizácie → Pridať do Obtainium**). Obtainium
ti potom každú novú verziu ponúkne samo.

Pri Windows sa môže zobraziť varovanie SmartScreen (inštalátor nie je podpísaný
certifikátom): *Viac informácií → Spustiť aj tak*. Pri Androide povoľ inštaláciu
z prehliadača a pri varovaní Play Protect zvoľ *Napriek tomu inštalovať*.

## Čo vie

- **Kľúč:** Argon2id (64 MiB, 3 iterácie, paralelizmus 4) z hlavného hesla a náhodnej 16 B soli → 256 bitov
- **Šifra:** AES-256-GCM s náhodným 12 B nonce, hlavička je AAD
- **Žiadna databáza, heslá sa nikde neukladajú** – na disk ide len súbor s nastaveniami
- **Hlavné heslo si zapamätá len v pamäti,** kým je appka otvorená (zabudne po 5 / 15 / 60 min nečinnosti alebo pri zatvorení) – dá sa vypnúť
- **Schránka** sa po skopírovaní vymaže po 30 / 45 / 60 / 90 / 120 s (predvolene 45 s) – dá sa vypnúť
- **Generátor hesiel:** 8–64 znakov, výber skupín znakov, vynechanie podobných znakov (I l 1 O 0 o), odhad sily
- **Vzhľad:** svetlý / tmavý / podľa systému, AMOLED čierna a 6 farebných paliet – logo v appke mení farbu s paletou
- **Updater:** na internet sa pripojí *len* po ťuknutí na „Skontrolovať aktualizácie“ (jedna požiadavka na api.github.com); po aktualizácii ukáže, čo je nové
- **Slovenčina a angličtina** – podľa systému, alebo si jazyk vyberieš v Nastaveniach
- **Android:** *Zdieľať → Chameo* z inej appky (zašifrovaný text sa otvorí na dešifrovanie, iný na zašifrovanie) a dlaždica **Chameo generátor** v rýchlych nastaveniach
- **Windows:** ikona v lište pri hodinách – zatvorením okna sa Chameo skryje do lišty (dá sa vypnúť), ukončíš ho cez jej menu; druhé spustenie len ukáže už bežiace okno
- **Klávesové skratky na počítači:** Ctrl+E zašifrovať, Ctrl+D dešifrovať, Ctrl+G generátor, Ctrl+, nastavenia
- Kľúč a bajty hesiel sa po použití prepíšu nulami, výpočet beží v samostatnom izoláte

## Ako vznikajú inštalátory

Pri každom pushi do `main` GitHub spustí testy. Ak `version` v `pubspec.yaml`
ešte nie je vydaná, zostaví aj `Chameo-Setup.exe` a `Chameo.apk` a zverejní ich
ako Release. Nové vydanie teda znamená:

1. zvýšiť `version` v `pubspec.yaml` a `appVersion` v `lib/src/updater.dart`,
2. pridať záznam navrch `lib/src/changelog.dart` (z neho vznikne okno „Čo je
   nové“ v appke aj text vydania na GitHube),
3. pushnúť do `main`.

Push na inú vetvu inštalátor aj APK len zostaví, bez vydania – tak sa dá
všetko overiť skôr, než to dostanú používatelia. APK sa podpisuje kľúčom zo
secretu `ANDROID_KEYSTORE_BASE64`; bez neho sa zostavenie zastaví.

## Zostavenie na vlastnom PC (Windows)

Dvojklik na **`Nainstaluj_a_zostav.bat`**. Skript doinštaluje, čo chýba (Git,
Flutter, Visual Studio Build Tools, Inno Setup, pre Android JDK 17 a Android
SDK), spustí testy a do priečinka `vystup` zostaví inštalátor, prenosnú verziu
a APK. Lokálne zostavenie nemá zapnutý updater (nevie, z ktorého GitHubu sa
aktualizovať). Ak je projekt v ceste s medzerou alebo diakritikou, skript ho
skopíruje do `C:\src\chameo`.

## Ručné spustenie

```bash
flutter create --project-name chameo --org com.example --platforms=android,ios,windows,macos,linux .
flutter pub get
dart run flutter_launcher_icons
dart run tools/apply_branding.dart
flutter test
flutter run --release
```

`--org com.example` nechaj tak – `android/.../com/example/chameo/MainActivity.kt`
je pripravený na tomto mieste. Na Androide blokuje snímky obrazovky a
kopírovaný text označí ako citlivý (Android 13+ ho neukáže v náhľade a
klávesnica ho neuloží do histórie schránky).

## Čo sa ukladá

Jediný súbor, ktorý Chameo zapisuje, je `nastavenia.json` (vzhľad, jazyk,
schránka, či si pamätať hlavné heslo, lišta, posledná videná verzia), napr.
`{"mode":"dark","palette":"ocean","clipboardSeconds":45,"rememberMaster":true,...}`.
Heslá, hlavné heslo ani kľúč nikdy – zapamätané hlavné heslo je len v pamäti.

| platforma | umiestnenie |
|---|---|
| Windows | `%APPDATA%\Chameo\nastavenia.json` (odinštalovanie ho zmaže) |
| Android | súkromný priečinok appky (zmaže sa s appkou) |
| iOS / macOS | `Library/Application Support/Chameo` v sandboxe appky |
| Linux | `~/.config/chameo/nastavenia.json` |

## Formát

Celý výstup je štandardné Base64 (pri dešifrovaní sa akceptuje aj base64url,
chýbajúce `=` a zalomené riadky):

| offset | dĺžka  | obsah                         |
|-------:|-------:|-------------------------------|
| 0      | 1      | verzia formátu (`0x01`)       |
| 1      | 16     | soľ pre Argon2id              |
| 17     | 12     | nonce pre AES-256-GCM         |
| 29     | n + 16 | zašifrovaný text + GCM tag    |

Parametre Argon2id určuje verzia. Keby si ich chcel zmeniť, pridaj verziu 2
do `VaultCrypto.kdfParams` – staré reťazce pôjdu stále dešifrovať.

## Záloha bez aplikácie

`tools/vault_tool.py` robí to isté v Pythone, takže heslá dešifruješ aj bez appky:

```bash
pip install argon2-cffi cryptography
python tools/vault_tool.py decrypt
```

Z neho je aj testovací vektor v `test/vault_crypto_test.dart`.

## Čo aplikácia nevie zaručiť

- **Mazanie z pamäte je „best effort“.** Dart má garbage collector a `String` je nemenný,
  takže text z políčok zostane v pamäti, kým ho GC neuvoľní. Prepisujú sa bajty kľúča a hesla.
- **História schránky** (Windows `Win+V`, správcovia schránky, Universal Clipboard) si môže
  kópiu nechať aj po vymazaní. Na Androide to rieši `MainActivity.kt`.
- **iOS v pozadí** appku uspí, schránka sa vymaže až po návrate.
- **Diakritika v hlavnom hesle** sa kóduje ako UTF-8 bez normalizácie – najistejšie je heslo bez nej.
- **Zapamätané hlavné heslo** je v pamäti, kým je appka otvorená – kto má v tom čase
  prístup k odomknutému zariadeniu, môže dešifrovať. Ak to nechceš, vypni to v nastaveniach.
- **Zabudnuté hlavné heslo sa obnoviť nedá.**
- APK z GitHubu a APK zostavené na vlastnom PC majú iný podpis – pri prechode medzi nimi
  treba starú verziu v mobile najprv odinštalovať (stratia sa len nastavenia).

## Dizajn

- Tmavá téma s fialovým akcentom a chameleónskym gradientom (zelená → tyrkysová → fialová),
  na počítači bočný panel (od 1240 px aj stĺpec s kartami), na mobile spodná navigácia.
- Výsledok aj vygenerované heslo sa „premenia“: náhodné znaky sa zľava ustália na skutočný text.
- Písma Manrope a JetBrains Mono sú pribalené (SIL Open Font License, `assets/fonts/OFL-*.txt`),
  appka si nič nesťahuje.
- Logo: zámok so stočeným chvostom chameleóna namiesto kľúčovej dierky, v nápise je zámok
  namiesto posledného „o“. Zdroje v `assets/branding/` (SVG aj PNG pre ikony).

## Štruktúra

```
lib/main.dart                     appka, téma, životný cyklus
lib/src/vault_crypto.dart         Argon2id + AES-256-GCM + formát (čistý Dart)
lib/src/password_generator.dart   generátor hesiel a odhad sily
lib/src/crypto_runner.dart        šifrovanie v izoláte, mazanie bajtov
lib/src/clipboard_guard.dart      kopírovanie s automatickým vymazaním
lib/src/master_vault.dart         zapamätané hlavné heslo (len v pamäti)
lib/src/settings.dart             nastavenia a ich uloženie (nastavenia.json)
lib/src/updater.dart              kontrola a inštalácia aktualizácií z GitHubu
lib/src/l10n.dart                 všetky texty appky po slovensky a anglicky
lib/src/changelog.dart            zoznam zmien („Čo je nové“ a text vydania)
lib/src/platform_bridge.dart      zdieľanie a dlaždica (Android), lišta (Windows)
lib/src/ui/                       téma, logo, rozloženie, stránky, nastavenia
test/                             testy jadra (s Python vektorom), nastavení, updatera a UI
installer/chameo.iss               Inno Setup inštalátor pre Windows
tools/setup_windows.ps1           inštalácia nástrojov a build (spúšťa ho .bat)
tools/apply_branding.dart         názov, tmavý štart, internet pre updater, zdieľanie,
                                  dlaždica, ikona v lište (úpravy súborov z flutter create)
tools/release_notes.dart          text vydania na GitHub zo zoznamu zmien
windows/runner/tray_icon.cpp      ikona v lište a jedna spustená kópia (Windows)
android/app/src/main/kotlin/…     schránka, zdieľanie, dlaždica generátora (Android)
.github/workflows/release.yml     GitHub: testy, inštalátor, APK, vydanie
tools/vault_tool.py               záložná implementácia v Pythone
Nainstaluj_a_zostav.bat           dvojklik: všetko stiahne a zostaví
```
