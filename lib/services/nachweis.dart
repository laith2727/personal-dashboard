import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/customer.dart';
import '../models/extra.dart';
import '../models/profil.dart';
import '../models/zeit.dart';
import 'supabase_service.dart';

/// Stundennachweis: eine feste Abschrift der Zeiten, die Kunde und Anbieter unterschreiben.
/// Spätere Änderungen an den Zeiteinträgen ändern ihn nicht. Liegt als Extra bei den Daten.
class Nachweis {
  const Nachweis({this.id = '', required this.kundeId, required this.titel, required this.zeilen, this.ich, this.kunde, this.am});

  final String id, kundeId, titel;
  final List<Map<String, dynamic>> zeilen;
  final String? ich, kunde;
  final DateTime? am;

  bool get fertig => ich != null && kunde != null;

  Duration get dauer => Duration(minutes: zeilen.fold(0, (s, z) => s + (z['minuten'] as num).toInt()));

  Set<String> get zeitIds => {for (final z in zeilen) '${z['id']}'};

  static Nachweis aus(String kundeId, String titel, List<Zeit> zeiten, String Function(Zeit) text, {String? ich}) {
    final sortiert = [...zeiten]..sort((a, b) => a.start.compareTo(b.start));
    return Nachweis(kundeId: kundeId, titel: titel, ich: ich, zeilen: [
      for (final z in sortiert)
        {
          'id': z.id,
          'start': z.start.toIso8601String(),
          'ende': z.ende!.toIso8601String(),
          'minuten': (z.dauer.inSeconds / 60).round(),
          'text': text(z),
        }
    ]);
  }

  factory Nachweis.vonExtra(Extra e) => Nachweis(
        id: e.id,
        kundeId: e.bezug ?? '',
        titel: e.text('titel'),
        zeilen: [for (final z in e.daten['zeilen'] as List? ?? const []) Map<String, dynamic>.from(z as Map)],
        ich: e.daten['ich'] as String?,
        kunde: e.daten['kunde'] as String?,
        am: DateTime.tryParse(e.text('am')),
      );

  Nachweis mit({String? ich, String? kunde, DateTime? am}) => Nachweis(
      id: id,
      kundeId: kundeId,
      titel: titel,
      zeilen: zeilen,
      ich: ich ?? this.ich,
      kunde: kunde ?? this.kunde,
      am: kunde == null ? this.am : am ?? DateTime.now());

  static Future<List<Nachweis>> alle() async =>
      [for (final e in (await SupabaseService.getExtras('nachweis')).reversed) Nachweis.vonExtra(e)];

  Future<void> speichern() => SupabaseService.saveExtra(
      'nachweis', {'titel': titel, 'zeilen': zeilen, 'ich': ich, 'kunde': kunde, 'am': am?.toIso8601String()},
      id: id, bezug: kundeId);

  static String stunden(Duration d) => '${NumberFormat('#,##0.00', 'de_DE').format(d.inMinutes / 60)} h';

  Future<Uint8List> pdf(Profil p, Customer? k) async {
    pw.ThemeData? thema;
    try {
      Future<pw.Font> schrift(String s) async => pw.Font.ttf(await rootBundle.load('assets/google_fonts/Inter-$s.ttf'));
      thema = pw.ThemeData.withFont(base: await schrift('Regular'), bold: await schrift('Bold'));
    } catch (_) {}
    final datum = DateFormat('dd.MM.yyyy'), uhr = DateFormat('HH:mm');
    const klein = pw.TextStyle(fontSize: 10);
    pw.Widget unterschrift(String? b64, String name) => pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.SizedBox(
                height: 60,
                child: b64 == null ? null : pw.Image(pw.MemoryImage(base64Decode(b64)), fit: pw.BoxFit.contain)),
            pw.Divider(color: PdfColors.grey600),
            pw.Text(name, style: const pw.TextStyle(fontSize: 9)),
          ]),
        );
    final doc = pw.Document(theme: thema);
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(48),
      build: (_) => [
        for (final z in [p.firmenname, p.inhaber, p.adresse, p.plzOrt])
          if ((z ?? '').isNotEmpty) pw.Text(z!, style: klein),
        pw.SizedBox(height: 24),
        pw.Text('Stundennachweis', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        pw.Text([k?.unternehmen, k?.name].where((x) => (x ?? '').isNotEmpty).join(', '), style: klein),
        pw.SizedBox(height: 16),
        pw.TableHelper.fromTextArray(
          headers: ['Datum', 'Von bis', 'Tätigkeit', 'Stunden'],
          data: [
            for (final z in zeilen)
              [
                datum.format(DateTime.parse(z['start'] as String)),
                '${uhr.format(DateTime.parse(z['start'] as String))} bis ${uhr.format(DateTime.parse(z['ende'] as String))}',
                '${z['text']}',
                stunden(Duration(minutes: (z['minuten'] as num).toInt())),
              ]
          ],
          cellStyle: klein,
          headerStyle: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
          columnWidths: const {0: pw.FixedColumnWidth(84), 1: pw.FixedColumnWidth(96), 3: pw.FixedColumnWidth(60)},
          cellAlignments: const {3: pw.Alignment.centerRight},
        ),
        pw.SizedBox(height: 12),
        pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text('Gesamt ${stunden(dauer)}', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold))),
        pw.SizedBox(height: 40),
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          unterschrift(ich, p.inhaber ?? p.firmenname ?? 'Auftragnehmer'),
          pw.SizedBox(width: 32),
          unterschrift(kunde, '${k?.name ?? 'Auftraggeber'}${am == null ? '' : ', ${datum.format(am!)}'}'),
        ]),
      ],
    ));
    return doc.save();
  }
}
