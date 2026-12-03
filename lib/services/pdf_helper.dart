import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../views/widgets/teilen_dialog.dart';
import '../models/customer.dart';
import '../models/dokument.dart';
import '../models/profil.dart';
import '../models/rechnungs_layout.dart';
import 'rechnungs_design.dart';
import 'unterschriften.dart';
import '../models/vertrag.dart';

class PdfHelper {
  PdfHelper._();

  static Future<pw.Font> _schrift(String schnitt) async =>
      pw.Font.ttf(await rootBundle.load('assets/google_fonts/Inter-$schnitt.ttf'));

  static final _money = NumberFormat.currency(locale: 'de_DE', symbol: '€');
  static final _date = DateFormat('dd.MM.yyyy');

  static Future<Uint8List> build(
      Dokument d, Profil p, Customer? kunde) async {
    // mit eigenem Logo oder eigener Vorlage gilt die gestaltete Fassung
    Uint8List? logo;
    RechnungsLayout? vorlage;
    var unterschriften = const Unterschriften();
    try {
      logo = await RechnungsDesign.logo();
      vorlage = await RechnungsDesign.layout();
      unterschriften = await Unterschriften.fuer(d);
    } catch (_) {} // ohne Datenzugriff bleibt die Standardrechnung
    if (logo != null || vorlage != null) {
      return gestaltetesPdf(d, p, kunde, vorlage ?? RechnungsLayout.standard(), logo, unterschriften);
    }
    pw.ThemeData? theme;
    try {
      theme = pw.ThemeData.withFont(
        base: await _schrift('Regular'),
        bold: await _schrift('Bold'),
      );
    } catch (_) {}

    final doc = pw.Document(theme: theme);
    final istRechnung = d.typ == 'rechnung';
    final titel = istRechnung ? 'Rechnung' : 'Angebot';

    final absender = [
      if ((p.firmenname ?? '').isNotEmpty) p.firmenname!,
      if ((p.inhaber ?? '').isNotEmpty) p.inhaber!,
      if ((p.adresse ?? '').isNotEmpty) p.adresse!,
      if ((p.plzOrt ?? '').isNotEmpty) p.plzOrt!,
    ];
    final empfaenger = [
      if (kunde != null) ...[
        if ((kunde.unternehmen ?? '').isNotEmpty) kunde.unternehmen!,
        kunde.name,
        if ((kunde.adresse ?? '').isNotEmpty) kunde.adresse!,
        if ((kunde.plzOrt ?? '').isNotEmpty) kunde.plzOrt!,
      ],
    ];

    pw.Widget cell(String t,
            {bool bold = false, pw.TextAlign align = pw.TextAlign.left}) =>
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 4),
          child: pw.Text(t,
              textAlign: align,
              style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
        );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        footer: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Divider(color: PdfColors.grey400),
            pw.Text(
              [
                if ((p.steuernummer ?? '').isNotEmpty) 'Steuernr.: ${p.steuernummer}',
                if ((p.ustId ?? '').isNotEmpty) 'USt-IdNr.: ${p.ustId}',
                if ((p.iban ?? '').isNotEmpty) 'IBAN: ${p.iban}',
                if ((p.bic ?? '').isNotEmpty) 'BIC: ${p.bic}',
              ].join('  ·  '),
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
            ),
          ],
        ),
        build: (ctx) => [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  for (final z in empfaenger)
                    pw.Text(z, style: const pw.TextStyle(fontSize: 11)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  for (final z in absender)
                    pw.Text(z, style: const pw.TextStyle(fontSize: 10)),
                  if ((p.email ?? '').isNotEmpty)
                    pw.Text(p.email!, style: const pw.TextStyle(fontSize: 10)),
                  if ((p.telefon ?? '').isNotEmpty)
                    pw.Text(p.telefon!, style: const pw.TextStyle(fontSize: 10)),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 36),
          pw.Text('$titel ${d.nummer}',
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.Text(
            'Datum: ${_date.format(d.datum)}'
            '${d.faelligAm != null ? '   ·   ${istRechnung ? 'Zahlbar bis' : 'Gültig bis'}: ${_date.format(d.faelligAm!)}' : ''}',
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.SizedBox(height: 18),
          pw.Table(
            columnWidths: {
              0: const pw.FlexColumnWidth(5),
              1: const pw.FlexColumnWidth(1.2),
              2: const pw.FlexColumnWidth(1.8),
              3: const pw.FlexColumnWidth(1.8),
            },
            border: const pw.TableBorder(
              horizontalInside: pw.BorderSide(color: PdfColors.grey300),
              bottom: pw.BorderSide(color: PdfColors.grey500),
            ),
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                children: [
                  cell('Beschreibung', bold: true),
                  cell('Menge', bold: true, align: pw.TextAlign.right),
                  cell('Einzelpreis', bold: true, align: pw.TextAlign.right),
                  cell('Summe', bold: true, align: pw.TextAlign.right),
                ],
              ),
              for (final pos in d.positionen)
                pw.TableRow(children: [
                  cell(pos.beschreibung),
                  cell(NumberFormat('#,##0.##', 'de_DE').format(pos.menge),
                      align: pw.TextAlign.right),
                  cell(_money.format(pos.einzelpreis), align: pw.TextAlign.right),
                  cell(_money.format(pos.summe), align: pw.TextAlign.right),
                ]),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.SizedBox(
              width: 220,
              child: pw.Column(
                children: [
                  _sumRow('Netto', _money.format(d.netto)),
                  if (!p.kleinunternehmer && d.ustSatz > 0)
                    _sumRow('USt ${d.ustSatz.toStringAsFixed(0)} %',
                        _money.format(d.ust)),
                  pw.Divider(color: PdfColors.grey500),
                  _sumRow(
                      'Gesamt',
                      _money.format(
                          p.kleinunternehmer ? d.netto : d.brutto),
                      bold: true),
                ],
              ),
            ),
          ),
          pw.SizedBox(height: 18),
          if (p.kleinunternehmer)
            pw.Text(
              'Gemäß § 19 UStG wird keine Umsatzsteuer berechnet.',
              style: const pw.TextStyle(fontSize: 9),
            ),
          if ((d.notizen ?? '').isNotEmpty) ...[
            pw.SizedBox(height: 10),
            pw.Text(d.notizen!, style: const pw.TextStyle(fontSize: 10)),
          ],
          ...unterschriftenBlock(unterschriften, p, kunde),
        ],
      ),
    );
    return doc.save();
  }

  static Future<Uint8List> buildVertrag(Vertrag v, Profil p, Customer? kunde) async {
    pw.ThemeData? theme;
    try {
      theme = pw.ThemeData.withFont(
        base: await _schrift('Regular'),
        bold: await _schrift('Bold'),
      );
    } catch (_) {}
    final doc = pw.Document(theme: theme);

    pw.Widget sig(String? b64, String label, String? name) {
      return pw.Expanded(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(
              height: 60,
              child: b64 == null
                  ? pw.SizedBox()
                  : pw.Image(pw.MemoryImage(base64Decode(b64)),
                      fit: pw.BoxFit.contain, alignment: pw.Alignment.centerLeft),
            ),
            pw.Divider(color: PdfColors.grey600),
            pw.Text(label, style: const pw.TextStyle(fontSize: 9)),
            if ((name ?? '').isNotEmpty)
              pw.Text(name!, style: const pw.TextStyle(fontSize: 9)),
          ],
        ),
      );
    }

    final blocks = v.inhalt.split(RegExp(r'\n\s*\n'));
    final ich = (p.inhaber?.isNotEmpty ?? false) ? p.inhaber : p.firmenname;
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(48),
        footer: (ctx) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text('Seite ${ctx.pageNumber} / ${ctx.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
        ),
        build: (ctx) => [
          for (var i = 0; i < blocks.length; i++)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 10),
              child: pw.Text(
                blocks[i].trim(),
                style: pw.TextStyle(
                  fontSize: i == 0 ? 15 : 10.5,
                  fontWeight: i == 0 ? pw.FontWeight.bold : pw.FontWeight.normal,
                  lineSpacing: 2,
                ),
              ),
            ),
          pw.SizedBox(height: 24),
          pw.Row(children: [
            sig(v.unterschriftIch, 'Auftragnehmer / Fotograf', ich),
            pw.SizedBox(width: 30),
            sig(v.unterschriftGegenpartei, 'Vertragspartner', v.parteiName ?? kunde?.name),
          ]),
          if (v.unterschriebenAm != null)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 10),
              child: pw.Text(
                'Unterschrieben am ${DateFormat('dd.MM.yyyy, HH:mm').format(v.unterschriebenAm!)} Uhr',
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
              ),
            ),
        ],
      ),
    );
    return doc.save();
  }

  static Future<void> shareVertrag(Vertrag v, Profil p, Customer? kunde) async {
    final bytes = await buildVertrag(v, p, kunde);
    await teile(bytes, '${v.titel.replaceAll(RegExp(r'[^A-Za-z0-9äöüÄÖÜß _-]'), '')}.pdf');
  }

  static const mahnTitel = ['Zahlungserinnerung', '1. Mahnung', 'Letzte Mahnung'];

  /// Mahnschreiben zu einer offenen Rechnung; [stufe] 1 bis 3. Ohne Gebühren und Zinsen.
  static Future<void> shareMahnung(Dokument d, Profil p, Customer? kunde, int stufe, DateTime neueFrist) async {
    pw.ThemeData? theme;
    try {
      theme = pw.ThemeData.withFont(base: await _schrift('Regular'), bold: await _schrift('Bold'));
    } catch (_) {}
    final doc = pw.Document(theme: theme);
    final betrag = _money.format(p.kleinunternehmer ? d.netto : d.brutto);
    final titel = mahnTitel[stufe - 1];
    const klein = pw.TextStyle(fontSize: 10);
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(48),
      build: (ctx) => [
        for (final z in [p.firmenname, p.inhaber, p.adresse, p.plzOrt, p.email]) if ((z ?? '').isNotEmpty) pw.Text(z!, style: klein),
        pw.SizedBox(height: 28),
        for (final z in [kunde?.unternehmen, kunde?.name, kunde?.adresse, kunde?.plzOrt]) if ((z ?? '').isNotEmpty) pw.Text(z!),
        pw.SizedBox(height: 28),
        pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text(_date.format(DateTime.now()), style: klein)),
        pw.Text('$titel zur Rechnung ${d.nummer}', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 18),
        pw.Text('Guten Tag,\n\n'
            '${stufe == 1 ? 'sicher ist es Ihnen nur entgangen: ' : 'trotz unserer Erinnerung '}'
            'die Rechnung ${d.nummer} vom ${_date.format(d.datum)} über $betrag'
            '${d.faelligAm == null ? '' : ', fällig am ${_date.format(d.faelligAm!)},'} ist noch offen.\n\n'
            'Bitte überweisen Sie den Betrag bis zum ${_date.format(neueFrist)}'
            '${(p.iban ?? '').isEmpty ? '' : ' auf das Konto ${p.iban}'}.\n'
            '${stufe == 3 ? 'Geht bis dahin keine Zahlung ein, behalten wir uns weitere Schritte vor.\n' : ''}'
            '\nHaben Sie bereits gezahlt, betrachten Sie dieses Schreiben als gegenstandslos.\n\n'
            'Mit freundlichen Grüßen\n${p.inhaber ?? p.firmenname ?? ''}', style: const pw.TextStyle(fontSize: 11, lineSpacing: 3)),
      ],
    ));
    await teile(await doc.save(), '${titel.replaceAll(RegExp('[. ]+'), '-')}-${d.nummer}.pdf', betreff: '$titel zur Rechnung ${d.nummer}');
  }

  static pw.Widget _sumRow(String l, String v, {bool bold = false}) {
    final st = pw.TextStyle(
        fontSize: 11,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal);
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [pw.Text(l, style: st), pw.Text(v, style: st)],
      ),
    );
  }

  static Future<void> share(Dokument d, Profil p, Customer? kunde) async {
    final bytes = await build(d, p, kunde);
    await teile(bytes, '${d.nummer}.pdf', betreff: '${d.typ == 'rechnung' ? 'Rechnung' : 'Angebot'} ${d.nummer}');
  }
}
