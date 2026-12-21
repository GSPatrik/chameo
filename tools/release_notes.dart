// Vypíše text vydania na GitHub (Markdown) pre danú verziu zo zoznamu zmien.
//
//   dart run tools/release_notes.dart 1.4.0 > release-notes.md

import 'dart:io';

import 'package:chameo/src/changelog.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('Použitie: dart run tools/release_notes.dart <verzia>');
    exit(64);
  }
  final version = args.single;
  // Aktuálna verzia a staršie s rovnakým začiatkom (1.4.1 ukáže aj 1.4.0),
  // aby bolo vidieť všetko nové od predošlej väčšej verzie.
  final minor = version.split('.').take(2).join('.');
  final entries = [
    for (final e in changelog)
      if (e.version.split('.').take(2).join('.') == minor && !_newer(e.version, version)) e,
  ];
  if (entries.isEmpty || entries.first.version != version) {
    stderr.writeln('Verzia $version nie je v lib/src/changelog.dart – doplň ju navrch zoznamu.');
    exit(1);
  }

  final out = StringBuffer()
    ..writeln('## Čo je nové')
    ..writeln();
  for (final entry in entries) {
    if (entries.length > 1) out..writeln('### ${entry.version}')..writeln();
    for (final item in entry.sk) {
      out.writeln('- $item');
    }
    if (entries.length > 1) out.writeln();
  }
  out
    ..writeln()
    ..writeln('## Inštalácia')
    ..writeln()
    ..writeln('**Windows:** stiahni `Chameo-Setup.exe` a spusti ho. Ak Windows zobrazí varovanie, '
        'zvoľ *Viac informácií → Spustiť aj tak*.')
    ..writeln()
    ..writeln('**Android:** stiahni `Chameo.apk` priamo v mobile a otvor ho. Povoľ inštaláciu z '
        'prehliadača; pri varovaní Play Protect zvoľ *Napriek tomu inštalovať*. Automatické '
        'aktualizácie: [Obtainium](https://github.com/ImranR98/Obtainium).')
    ..writeln()
    ..writeln('Aktualizácia neskôr: v appke **Nastavenia → Skontrolovať aktualizácie**.')
    ..writeln()
    ..writeln('<details><summary>English</summary>')
    ..writeln()
    ..writeln("### What's new")
    ..writeln();
  for (final entry in entries) {
    if (entries.length > 1) out..writeln('**${entry.version}**')..writeln();
    for (final item in entry.en) {
      out.writeln('- $item');
    }
    if (entries.length > 1) out.writeln();
  }
  out
    ..writeln()
    ..writeln('**Windows:** download `Chameo-Setup.exe` and run it (SmartScreen: *More info → Run anyway*). '
        '**Android:** download `Chameo.apk` on the phone and open it. Later updates: '
        '**Settings → Check for updates**.')
    ..writeln()
    ..writeln('</details>');
  stdout.write(out);
}

bool _newer(String a, String b) {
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
