// Zoznam zmien – jeden zdroj pre okno „Čo je nové“ v appke aj pre text
// vydania na GitHube (tools/release_notes.dart). Bez importov Flutteru,
// aby ho vedel spustiť aj čistý Dart.
//
// Nová verzia = nový záznam NAVRCHU zoznamu.

class ChangelogEntry {
  const ChangelogEntry(this.version, {required this.sk, required this.en});

  final String version;
  final List<String> sk;
  final List<String> en;

  List<String> items({required bool slovak}) => slovak ? sk : en;
}

const List<ChangelogEntry> changelog = [
  ChangelogEntry(
    '1.4.1',
    sk: ['Oprava: dlaždica v rýchlych nastaveniach sa volá „Chameo generátor“ (nie len „Chameo“).'],
    en: ['Fix: the Quick Settings tile is called “Chameo generator” (not just “Chameo”).'],
  ),
  ChangelogEntry(
    '1.4.0',
    sk: [
      'Anglická verzia – jazyk si vyberieš v Nastaveniach (predvolene podľa systému).',
      'Android: zdieľaj text do Chameo z inej appky – zašifrovaný text sa otvorí na dešifrovanie, iný na zašifrovanie.',
      'Android: dlaždica „Chameo generátor“ v rýchlych nastaveniach (stiahni lištu dole a uprav dlaždice).',
      'Android: automatické aktualizácie cez Obtainium (Nastavenia → Aktualizácie).',
      'Windows: ikona v lište pri hodinách, zatvorením okna sa Chameo skryje do lišty (dá sa vypnúť).',
      'Počítač: klávesové skratky Ctrl+E, Ctrl+D, Ctrl+G a Ctrl+, (nastavenia).',
      'Okno „Čo je nové“ po aktualizácii.',
    ],
    en: [
      'English version – pick the language in Settings (follows the system by default).',
      'Android: share text to Chameo from another app – encrypted text opens for decryption, anything else for encryption.',
      'Android: “Chameo generator” Quick Settings tile (pull down the shade and edit tiles).',
      'Android: automatic updates via Obtainium (Settings → Updates).',
      'Windows: tray icon next to the clock; closing the window hides Chameo to the tray (can be turned off).',
      'Desktop: keyboard shortcuts Ctrl+E, Ctrl+D, Ctrl+G and Ctrl+, (settings).',
      '“What’s new” window after an update.',
    ],
  ),
  ChangelogEntry(
    '1.3.0',
    sk: [
      'Nastavenia: mazanie schránky (30 – 120 s, dá sa vypnúť), vzhľad a hlavné heslo.',
      'Hlavné heslo si Chameo môže pamätať v pamäti, kým je otvorené.',
      'Aktualizácie tlačidlom priamo v appke a stiahnutie z GitHubu.',
    ],
    en: [
      'Settings: clipboard clearing (30 – 120 s, can be turned off), appearance and master password.',
      'Chameo can keep the master password in memory while it is open.',
      'In-app updates on a button press and downloads from GitHub.',
    ],
  ),
];

/// Posledná verzia, ktorá si nepamätala, čo už používateľ videl.
const _lastVersionWithoutTracking = '1.3.0';

/// Záznamy novšie ako [lastSeen] až po [current] (vrátane), najnovšie prvé.
/// Prázdne [lastSeen] = aktualizácia zo staršej verzie (1.3 a menej).
List<ChangelogEntry> changesSince(String lastSeen, String current) {
  final since = lastSeen.isEmpty ? _lastVersionWithoutTracking : lastSeen;
  bool newer(String a, String b) {
    List<int> parts(String v) => v.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final x = parts(a);
    final y = parts(b);
    for (var i = 0; i < 3; i++) {
      final p = i < x.length ? x[i] : 0;
      final q = i < y.length ? y[i] : 0;
      if (p != q) return p > q;
    }
    return false;
  }

  return [
    for (final e in changelog)
      if (!newer(e.version, current) && newer(e.version, since)) e,
  ];
}
