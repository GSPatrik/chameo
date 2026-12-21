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
  ChangelogEntry? entry;
  for (final e in changelog) {
    if (e.version == version) entry = e;
  }
  if (entry == null) {
    stderr.writeln('Verzia $version nie je v lib/src/changelog.dart – doplň ju navrch zoznamu.');
    exit(1);
  }

  final out = StringBuffer()
    ..writeln('## Čo je nové')
    ..writeln();
  for (final item in entry.sk) {
    out.writeln('- $item');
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
  for (final item in entry.en) {
    out.writeln('- $item');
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
