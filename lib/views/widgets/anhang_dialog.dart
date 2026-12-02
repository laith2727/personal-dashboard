import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../models/extra.dart';
import '../../services/belege.dart';
import '../../services/supabase_service.dart';
import 'confirm.dart';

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
  await SupabaseService.saveExtra(
      art, {'name': a.name, 'mime': a.mime, 'daten': base64Encode(a.bytes)},
      bezug: bezug);
  return true;
}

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
                      ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(base64Decode(a.text('daten')),
                              fit: BoxFit.contain,
                              height: 240,
                              semanticLabel: a.text('name'))),
                    Row(children: [
                      Expanded(
                          child: Text(a.text('name'),
                              overflow: TextOverflow.ellipsis)),
                      IconButton(
                        tooltip: 'Weitergeben oder speichern',
                        icon: const Icon(Icons.ios_share),
                        onPressed: () async {
                          try {
                            await Printing.sharePdf(
                                bytes: base64Decode(a.text('daten')),
                                filename: a.text('name'));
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
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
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
          ),
        ]);
  }
}
