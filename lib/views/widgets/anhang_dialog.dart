import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';

import '../../models/extra.dart';
import '../../services/belege.dart';
import '../../services/scanner.dart';
import '../../services/supabase_service.dart';
import 'confirm.dart';
import 'teilen_dialog.dart';
import 'vollbild.dart';

/// Wählt eine Datei und legt sie als Anhang der Art [art] zum Eintrag [bezug] ab.
/// Gibt false zurück, wenn abgebrochen wurde. Fehler kommen als Ausnahme.
Future<bool> anhangHinzufuegen(String art, String bezug,
    {bool nurBild = false}) async {
  final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', if (!nurBild) 'pdf'],
      withData: true);
  final datei = res?.files.single;
  if (datei?.bytes == null) return false;
  // im Browser ist der Speicher knapp
  final a = aufbereiten(datei!.name, datei.bytes!,
      kante: kIsWeb ? 1000 : 1600, hoechstens: kIsWeb ? 400000 : 1500000);
  await anhangSpeichern(art, bezug, a);
  return true;
}

Future<void> anhangSpeichern(String art, String bezug, Anhang a) => SupabaseService.saveExtra(
    art, {'name': a.name, 'mime': a.mime, 'daten': base64Encode(a.bytes)},
    bezug: bezug);

/// Zeigt die Anhänge eines Eintrags mit Hinzufügen, Weitergeben und Löschen.
class AnhangListe extends StatefulWidget {
  const AnhangListe(
      {super.key,
      required this.art,
      required this.bezug,
      required this.knopf,
      this.nurBild = false});

  final String art, bezug, knopf;
  final bool nurBild;

  @override
  State<AnhangListe> createState() => _AnhangListeState();
}

class _AnhangListeState extends State<AnhangListe> {
  List<Extra> _alle = [];

  @override
  void initState() {
    super.initState();
    _laden();
  }

  void _melde(Object e) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', ''))));
  }

  Future<void> _laden() async {
    try {
      final a =
          await SupabaseService.getExtras(widget.art, bezug: widget.bezug);
      if (mounted) setState(() => _alle = a);
    } catch (e) {
      _melde(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final a in _alle)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (a.text('mime').startsWith('image/'))
                      InkWell(
                          onTap: () => zeigeAnhang(context, a),
                          child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.memory(base64Decode(a.text('daten')),
                                  fit: BoxFit.contain,
                                  height: 240,
                                  semanticLabel: '${a.text('name')} im Vollbild öffnen'))),
                    Row(children: [
                      Expanded(
                          child: InkWell(
                              onTap: () => zeigeAnhang(context, a),
                              child: Text(a.text('name'),
                                  overflow: TextOverflow.ellipsis))),
                      IconButton(
                        tooltip: 'Vollbild',
                        icon: const Icon(Icons.fullscreen),
                        onPressed: () => zeigeAnhang(context, a),
                      ),
                      IconButton(
                        tooltip: 'Weitergeben oder speichern',
                        icon: const Icon(Icons.ios_share),
                        onPressed: () async {
                          try {
                            await teile(
                                base64Decode(a.text('daten')), a.text('name'));
                          } catch (e) {
                            _melde(e);
                          }
                        },
                      ),
                      IconButton(
                        tooltip: 'Löschen',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          if (!await confirmDelete(
                              context, '„${a.text('name')}“ löschen?')) return;
                          await SupabaseService.deleteExtra(a.id);
                          await _laden();
                        },
                      ),
                    ]),
                  ]),
            ),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (kannScannen && !widget.nurBild)
              FilledButton.tonalIcon(
                icon: const Icon(Icons.document_scanner_outlined),
                label: const Text('Scannen'),
                onPressed: () async {
                  try {
                    final a = await scanne('Scan');
                    if (a == null) return;
                    await anhangSpeichern(widget.art, widget.bezug, a);
                    await _laden();
                  } catch (e) {
                    _melde(e);
                  }
                },
              ),
            OutlinedButton.icon(
              icon: const Icon(Icons.attach_file),
              label: Text(widget.knopf),
              onPressed: () async {
                try {
                  if (await anhangHinzufuegen(widget.art, widget.bezug,
                      nurBild: widget.nurBild)) await _laden();
                } catch (e) {
                  _melde(e);
                }
              },
            ),
          ]),
          if (kannScannen && kIsWeb && !widget.nurBild) const ScanHinweis(),
        ]);
  }
}

/// Im Browser macht „Scannen“ ein Foto; den Scanner mit Randerkennung erreicht man dort über die Dateien-App.
class ScanHinweis extends StatelessWidget {
  const ScanHinweis({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
            defaultTargetPlatform == TargetPlatform.iOS
                ? 'Im Browser macht „Scannen“ ein Foto. Mit automatischer Erkennung: in der App „Dateien“ „Dokumente scannen“ wählen und die PDF hier hinzufügen.'
                : 'Im Browser macht „Scannen“ ein Foto. Die automatische Erkennung gibt es in der Android-App.',
            style: Theme.of(context).textTheme.bodySmall),
      );
}
