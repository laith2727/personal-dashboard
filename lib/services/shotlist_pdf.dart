import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/shotlist.dart';
import 'shotlist_plan.dart';

String dateiname(String t) {
  final s = t.replaceAll(RegExp(r'[^A-Za-z0-9äöüÄÖÜß]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
  return s.isEmpty ? 'Projekt' : s;
}

const _linie = PdfColors.grey400;
const _grau = PdfColors.grey700;
const _klein = pw.TextStyle(fontSize: 8, color: _grau);
const _text = pw.TextStyle(fontSize: 9);

/// Tabelle der Einstellungen, nach Szenen unterteilt. Spalten ohne Inhalt fehlen.
List<pw.Widget> shotTabellen(List<ShotlistScene> shots, {Map<String, String> plan = const {}, Map<String, Uint8List> bilder = const {}}) {
  final spalten = <(String, double, pw.Widget Function(ShotlistScene))>[
    (
      '',
      18,
      (s) => pw.Container(
          width: 9, height: 9, decoration: pw.BoxDecoration(border: pw.Border.all(color: _grau), color: s.istErledigt ? _grau : null))
    ),
    (
      'Nr.',
      24,
      (s) => pw.Text('${s.szeneNummer}${s.prio == 'muss' ? ' !' : ''}', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold))
    ),
    if (plan.isNotEmpty) ('Zeit', 34, (s) => pw.Text(plan[s.id] ?? '', style: _text)),
    if (shots.any((s) => bilder[s.id] != null))
      (
        'Bild',
        80,
        (s) => bilder[s.id] == null ? pw.SizedBox() : pw.Image(pw.MemoryImage(bilder[s.id]!), width: 72, height: 46, fit: pw.BoxFit.contain)
      ),
  ];
  void spalte(String name, double breite, List<String> Function(ShotlistScene) werte) {
    if (!shots.any((s) => werte(s).any((t) => t.isNotEmpty))) return;
    spalten.add((
      name,
      breite,
      (s) {
        final w = werte(s).where((t) => t.isNotEmpty).toList();
        return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          for (var i = 0; i < w.length; i++) pw.Text(w[i], style: i == 0 ? _text : _klein),
        ]);
      }
    ));
  }

  spalte('Beschreibung', 0, (s) => [s.beschreibung, s.notizen]);
  spalte('Einstellung', 84, (s) => [s.einstellungsGroesse, s.perspektive, s.kameraBewegung]);
  spalte('Technik', 84, (s) => [s.kamera, s.objektiv, s.bildrate]);
  spalte('Ort und Ton', 76, (s) => [s.ort, s.audioSfx]);
  spalte('Dauer', 40, (s) => [if (s.dauer > 0) dauerText(s.dauer)]);

  pw.Widget zelle(pw.Widget w) => pw.Padding(padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5), child: w);
  final breiten = <int, pw.TableColumnWidth>{
    for (var i = 0; i < spalten.length; i++) i: spalten[i].$2 == 0 ? const pw.FlexColumnWidth() : pw.FixedColumnWidth(spalten[i].$2),
  };
  final ergebnis = <pw.Widget>[];
  var i = 0;
  while (i < shots.length) {
    var j = i;
    while (j < shots.length && shots[j].szene == shots[i].szene) {
      j++;
    }
    final teil = shots.sublist(i, j);
    if (teil.first.szene.isNotEmpty) {
      ergebnis.add(pw.NewPage(freeSpace: 90)); // Überschrift nicht allein am Seitenende
      ergebnis.add(pw.Padding(
          padding: const pw.EdgeInsets.only(top: 12, bottom: 4),
          child: pw.Text('${teil.first.szene}   ${gesamtdauer(teil) > 0 ? dauerText(gesamtdauer(teil)) : ''}',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold))));
    }
    ergebnis.add(pw.Table(
      columnWidths: breiten,
      border:
          const pw.TableBorder(horizontalInside: pw.BorderSide(color: _linie, width: .5), bottom: pw.BorderSide(color: _linie, width: .5)),
      children: [
        pw.TableRow(
            repeat: true,
            decoration: const pw.BoxDecoration(color: PdfColors.grey200),
            children: [for (final s in spalten) zelle(pw.Text(s.$1, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)))]),
        for (final shot in teil) pw.TableRow(children: [for (final s in spalten) zelle(s.$3(shot))]),
      ],
    ));
    i = j;
  }
  return ergebnis;
}

pw.Widget _kachel(ShotlistScene s, Uint8List? bild, String? zeit) => pw.Container(
      width: 249,
      decoration: pw.BoxDecoration(border: pw.Border.all(color: _linie, width: .5)),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Container(
            height: 130,
            color: PdfColors.grey100,
            alignment: pw.Alignment.center,
            child: bild == null ? pw.Text('Skizze', style: _klein) : pw.Image(pw.MemoryImage(bild), fit: pw.BoxFit.contain)),
        pw.Container(
          height: 66,
          padding: const pw.EdgeInsets.all(6),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text('${s.szeneNummer}  ${[s.einstellungsGroesse, s.kameraBewegung].where((t) => t.isNotEmpty).join(', ')}',
                maxLines: 1, style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
            pw.Text(s.beschreibung, maxLines: 2, style: _text),
            pw.Spacer(),
            pw.Text([if (zeit != null) zeit, s.szene, s.objektiv, s.audioSfx].where((t) => t.isNotEmpty).join('  ·  '),
                maxLines: 1, style: _klein),
          ]),
        ),
      ]),
    );

Future<pw.ThemeData?> pdfSchrift() async {
  try {
    return pw.ThemeData.withFont(
        base: pw.Font.ttf(await rootBundle.load('assets/google_fonts/Inter-Regular.ttf')),
        bold: pw.Font.ttf(await rootBundle.load('assets/google_fonts/Inter-Bold.ttf')));
  } catch (_) {
    return null;
  }
}

/// Querformat: als Tabelle oder als Storyboard mit drei Bildern je Reihe. [beginn] in Minuten seit Mitternacht.
Future<Uint8List> shotlistPdf(String titel, List<ShotlistScene> alle,
    {int? beginn, Map<String, Uint8List> bilder = const {}, bool storyboard = false, bool nurOffene = false}) async {
  final shots = [
    for (final s in alle)
      if (!nurOffene || !s.istErledigt) s
  ];
  final plan = zeitplan(alle, beginn);
  final dauer = gesamtdauer(shots);
  final doc = pw.Document(theme: await pdfSchrift());
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4.landscape,
    margin: const pw.EdgeInsets.all(32),
    maxPages: 200,
    header: (c) => pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 8),
      padding: const pw.EdgeInsets.only(bottom: 6),
      decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(width: 1.5))),
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
        pw.Expanded(child: pw.Text(titel, style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold))),
        pw.Text(
            [
              '${shots.length} Einstellungen',
              if (dauer > 0) dauerText(dauer),
              if (beginn != null) 'ab ${uhrzeit(beginn)} Uhr',
              'Stand ${DateFormat('dd.MM.yyyy').format(DateTime.now())}',
            ].join('  ·  '),
            style: _klein),
      ]),
    ),
    footer: (c) => pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
      pw.Text(shots.any((s) => s.prio == 'muss') && !storyboard ? '! = muss gedreht werden' : '', style: _klein),
      pw.Text('Seite ${c.pageNumber} von ${c.pagesCount}', style: _klein),
    ]),
    build: (_) => shots.isEmpty
        ? [pw.Text('Keine offenen Einstellungen.', style: _text)]
        : storyboard
            ? [
                pw.Wrap(spacing: 14, runSpacing: 14, children: [for (final s in shots) _kachel(s, bilder[s.id], plan[s.id])])
              ]
            : shotTabellen(shots, plan: plan, bilder: bilder),
  ));
  return doc.save();
}
