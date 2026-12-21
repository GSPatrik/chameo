import 'package:flutter/material.dart';

import '../changelog.dart';
import '../l10n.dart';
import '../updater.dart';
import 'logo.dart';
import 'theme.dart';

void showAboutChameo(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (context) {
      final c = context.colors;
      final s = S.of(context);
      return _ChameoDialog(
        title: s.howChameoWorks,
        actionLabel: s.gotIt,
        child: Text(s.aboutBody(appVersion), style: TextStyle(color: c.textMuted, height: 1.5)),
      );
    },
  );
}

/// Okno „Čo je nové“ – po aktualizácii, alebo z Nastavení.
void showWhatsNew(BuildContext context, [List<ChangelogEntry>? entries]) {
  final shown = entries ?? changesSince('', appVersion);
  if (shown.isEmpty) return;
  showDialog<void>(
    context: context,
    builder: (context) {
      final c = context.colors;
      final s = S.of(context);
      return _ChameoDialog(
        title: s.whatsNewIn(shown.first.version),
        actionLabel: s.nice,
        child: Column(
          key: const Key('whats-new'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final entry in shown) ...[
              if (shown.length > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 8),
                  child: Text(
                    entry.version,
                    style: TextStyle(fontWeight: FontWeight.w800, color: c.text),
                  ),
                ),
              for (final item in entry.items(slovak: s.isSlovak))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 7, right: 10),
                        child: Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
                        ),
                      ),
                      Expanded(
                        child: Text(item, style: TextStyle(color: c.textMuted, height: 1.45)),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      );
    },
  );
}

class _ChameoDialog extends StatelessWidget {
  const _ChameoDialog({required this.title, required this.actionLabel, required this.child});

  final String title;
  final String actionLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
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
              title,
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: c.text),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(child: child),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: c.accentText),
          child: Text(actionLabel),
        ),
      ],
    );
  }
}
