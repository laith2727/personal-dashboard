import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../services/abgleich.dart';
import '../../services/file_export.dart';
import '../../services/sicherung.dart';

void _melde(BuildContext context, String text) {
  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

String _fehler(Object e) => e.toString().replaceFirst(RegExp(r'^(Exception|FormatException): '), '');

Future<String?> _passphrase(BuildContext context, {required String titel, required String text, required String knopf}) {
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titel),
      content: SizedBox(
        width: 400,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(text),
          const SizedBox(height: 16),
          TextField(
            controller: c,
            obscureText: true,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Passphrase'),
            onSubmitted: (v) => Navigator.pop(ctx, v),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: Text(knopf)),
      ],
    ),
  );
}

Future<void> sicherungErstellen(BuildContext context) async {
  final p = await _passphrase(context,
      titel: 'Sicherung erstellen',
      text: 'Mit einer Passphrase (mindestens 8 Zeichen) wird die Datei verschlüsselt und enthält auch Ihre Zugänge '
          'und die Abgleich-Einstellung. Ohne Passphrase werden nur Ihre Daten unverschlüsselt gespeichert. '
          'Eine vergessene Passphrase lässt sich nicht wiederherstellen.',
      knopf: 'Speichern');
  if (p == null || !context.mounted) return;
  try {
    final inhalt = await Sicherung.erstellen(p, abgleich: Abgleich.instance.einstellung);
    final tag = DateTime.now().toIso8601String().substring(0, 10);
    if (await FileExport.text('personal-dashboard-sicherung-$tag.json', inhalt) && context.mounted) {
      _melde(context, p.isEmpty ? 'Daten gespeichert (ohne Zugänge)' : 'Verschlüsselte Sicherung gespeichert');
    }
  } catch (e) {
    if (context.mounted) _melde(context, 'Sicherung fehlgeschlagen: ${_fehler(e)}');
  }
}

/// Gibt true zurück, wenn etwas eingelesen wurde.
Future<bool> sicherungEinlesen(BuildContext context) async {
  final res = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: const ['json'], withData: true);
  final bytes = res?.files.single.bytes;
  if (bytes == null || !context.mounted) return false;
  try {
    final text = utf8.decode(bytes);
    var passphrase = '';
    if (Sicherung.verschluesselt(text)) {
      final p = await _passphrase(context,
          titel: 'Verschlüsselte Sicherung', text: 'Geben Sie die Passphrase dieser Sicherung ein.', knopf: 'Einlesen');
      if (p == null) return false;
      passphrase = p;
    }
    final r = await Sicherung.einlesen(text, passphrase);
    if (r.abgleich != null && r.abgleich!.art != 'aus') await Abgleich.instance.speichern(r.abgleich!);
    if (context.mounted) _melde(context, '${r.eintraege} Einträge wiederhergestellt');
    return true;
  } catch (e) {
    if (context.mounted) _melde(context, _fehler(e));
    return false;
  }
}
