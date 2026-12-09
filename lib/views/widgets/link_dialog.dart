import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Gibt einen Kundenlink weiter. [zurueck] macht ihn ungültig.
Future<void> zeigeKundenlink(BuildContext context,
    {required String link, required String betreff, String an = '', String telefon = '', required Future<void> Function() zurueck}) async {
  final text = 'Guten Tag,\n\n$betreff:\n$link\n\nViele Grüße';
  void melde(String t) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> oeffne(Uri u) async {
    try {
      if (!await launchUrl(u, mode: LaunchMode.externalApplication)) melde('Das ließ sich nicht öffnen. Kopieren Sie den Link.');
    } catch (_) {
      melde('Das ließ sich nicht öffnen. Kopieren Sie den Link.');
    }
  }

  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(betreff),
      content: SizedBox(
        width: 420,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SelectableText(link),
          const SizedBox(height: 12),
          Text('30 Tage gültig und nur einmal ausfüllbar. Wer den Link hat, kann ihn öffnen.', style: Theme.of(ctx).textTheme.bodySmall),
          const SizedBox(height: 16),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.icon(
                icon: const Icon(Icons.copy),
                label: const Text('Kopieren'),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: link));
                  melde('Link kopiert');
                }),
            OutlinedButton.icon(
                icon: const Icon(Icons.mail_outline),
                label: const Text('E-Mail'),
                onPressed: () => oeffne(Uri(
                    scheme: 'mailto',
                    path: an,
                    query: 'subject=${Uri.encodeComponent(betreff)}&body=${Uri.encodeComponent(text)}'))),
            OutlinedButton.icon(
                icon: const Icon(Icons.chat_outlined),
                label: const Text('WhatsApp'),
                // nur Nummern mit Ländervorwahl lassen sich direkt ansprechen
                onPressed: () => oeffne(Uri.https(
                    'wa.me', telefon.startsWith('+') ? '/${telefon.replaceAll(RegExp(r'[^0-9]'), '')}' : '/', {'text': text}))),
          ]),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () async {
              try {
                await zurueck();
                melde('Der Link ist nicht mehr gültig.');
              } catch (_) {
                melde('Der Link ließ sich nicht zurückziehen. Prüfen Sie die Verbindung.');
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Link zurückziehen')),
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Schließen')),
      ],
    ),
  );
}
