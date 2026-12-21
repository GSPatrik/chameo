import 'package:flutter/material.dart';

import '../updater.dart';
import 'logo.dart';
import 'theme.dart';

void showAboutChameo(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (context) {
      final c = context.colors;
      return AlertDialog(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            const ChameoMark(size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Ako funguje Chameo',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: c.text),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Text(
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
            'Verzia $appVersion',
            style: TextStyle(color: c.textMuted, height: 1.5),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(foregroundColor: c.accentText),
            child: const Text('Rozumiem'),
          ),
        ],
      );
    },
  );
}
