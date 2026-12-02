import 'dart:convert';
import 'dart:typed_data';


import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/extra.dart';
import '../models/finanz.dart';

final _tag = DateFormat('dd.MM.yyyy');

/// Freitext für Tabellenprogramme: Trennzeichen und Zeilenumbrüche raus, keine Formeln.
String _feld(String? s) {
  final t = (s ?? '').replaceAll(RegExp(r'[;\r\n]+'), ' ').trim();
  return RegExp(r'^[=+\-@]').hasMatch(t) ? "'$t" : t;
}

List<FinanzEintrag> desJahres(List<FinanzEintrag> alle, int jahr) =>
    alle.where((e) => e.datum.year == jahr).toList()
      ..sort((a, b) => a.datum.compareTo(b.datum));

String jahresCsv(List<FinanzEintrag> alle, int jahr, Set<String> mitBeleg) {
  final b = StringBuffer('Datum;Typ;Kategorie;Beschreibung;Betrag;Beleg\n');
  for (final e in desJahres(alle, jahr)) {
    b.writeln([
      _tag.format(e.datum),
      e.istEinnahme ? 'Einnahme' : 'Ausgabe',
      _feld(e.kategorie),
      _feld(e.beschreibung),
      e.betrag.toStringAsFixed(2).replaceAll('.', ','),
      mitBeleg.contains(e.id) ? 'ja' : 'nein',
    ].join(';'));
  }
  return b.toString();
}

/// Übersicht des Jahres als PDF, dahinter die Fotobelege.
Future<void> shareJahresmappe(
    List<FinanzEintrag> alle, int jahr, List<Extra> belege) async {
  pw.ThemeData? theme;
  try {
    pw.Font f(ByteData d) => pw.Font.ttf(d);
    theme = pw.ThemeData.withFont(
        base: f(await rootBundle.load('assets/google_fonts/Inter-Regular.ttf')),
        bold: f(await rootBundle.load('assets/google_fonts/Inter-Bold.ttf')));
  } catch (_) {}
  final liste = desJahres(alle, jahr);
  final geld = NumberFormat.currency(locale: 'de_DE', symbol: '€');
  double summe(bool ein) => liste
      .where((e) => e.istEinnahme == ein)
      .fold(0.0, (s, e) => s + e.betrag);
  List<List<String>> kategorien(bool ein) {
    final m = <String, double>{};
    for (final e in liste.where((e) => e.istEinnahme == ein)) {
      m[e.kategorie ?? 'Ohne Kategorie'] =
          (m[e.kategorie ?? 'Ohne Kategorie'] ?? 0) + e.betrag;
    }
    return [
      for (final x in m.entries) [x.key, geld.format(x.value)]
    ];
  }

  final doc = pw.Document(theme: theme);
  pw.Widget tabelle(List<String> kopf, List<List<String>> zeilen) =>
      pw.TableHelper.fromTextArray(
          headers: kopf,
          data: zeilen,
          cellStyle: const pw.TextStyle(fontSize: 9),
          headerStyle:
              pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold));
  pw.Widget titel(String t) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 16, bottom: 6),
      child: pw.Text(t,
          style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)));
  final ids = {for (final e in liste) e.id};
  final dazu = belege.where((b) => ids.contains(b.bezug)).toList();
  doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      maxPages: 200,
      build: (ctx) => [
            pw.Text('Einnahmen und Ausgaben $jahr',
                style:
                    pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 8),
            pw.Text(
                'Einnahmen ${geld.format(summe(true))}   Ausgaben ${geld.format(summe(false))}   Überschuss ${geld.format(summe(true) - summe(false))}'),
            titel('Einnahmen nach Kategorie'),
            tabelle(['Kategorie', 'Betrag'], kategorien(true)),
            titel('Ausgaben nach Kategorie'),
            tabelle(['Kategorie', 'Betrag'], kategorien(false)),
            titel('Buchungen'),
            tabelle([
              'Datum',
              'Typ',
              'Kategorie',
              'Beschreibung',
              'Betrag'
            ], [
              for (final e in liste)
                [
                  _tag.format(e.datum),
                  e.istEinnahme ? 'Einnahme' : 'Ausgabe',
                  e.kategorie ?? '',
                  e.beschreibung ?? '',
                  geld.format(e.betrag)
                ]
            ]),
            if (dazu.any((b) => !b.text('mime').startsWith('image/'))) ...[
              titel('PDF-Belege, bitte getrennt weitergeben'),
              for (final b
                  in dazu.where((b) => !b.text('mime').startsWith('image/')))
                pw.Text(b.text('name'), style: const pw.TextStyle(fontSize: 9)),
            ],
          ]));
  for (final b in dazu.where((b) => b.text('mime').startsWith('image/'))) {
    final e = liste.firstWhere((x) => x.id == b.bezug);
    doc.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (ctx) => pw.Column(children: [
              pw.Text(
                  'Beleg zum ${_tag.format(e.datum)}: ${e.beschreibung ?? e.kategorie ?? ''}, ${geld.format(e.betrag)}'),
              pw.SizedBox(height: 12),
              pw.Expanded(
                  child: pw.Image(pw.MemoryImage(base64Decode(b.text('daten'))),
                      fit: pw.BoxFit.contain)),
            ])));
  }
  await Printing.sharePdf(
      bytes: await doc.save(), filename: 'Jahresuebersicht-$jahr.pdf');
}
