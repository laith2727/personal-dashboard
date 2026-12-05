import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/customer.dart';
import '../models/dokument.dart';
import '../models/profil.dart';
import '../models/rechnungs_layout.dart';
import 'shotlist_pdf.dart' show pdfSchrift;
import 'supabase_service.dart';
import 'unterschriften.dart';

final _geld = NumberFormat.currency(locale: 'de_DE', symbol: '€');
final _tag = DateFormat('dd.MM.yyyy');

/// Logo und eigene Vorlage; liegen als Extras bei den Daten und wandern mit dem Abgleich mit.
class RechnungsDesign {
  RechnungsDesign._();

  static Future<Uint8List?> logo() async {
    final e = (await SupabaseService.getExtras('logo')).lastOrNull;
    return e == null ? null : base64Decode(e.text('daten'));
  }

  /// Verkleinert auf höchstens 800 × 400 Punkte; PNG, damit freigestellte Logos durchsichtig bleiben.
  static Uint8List logoAufbereiten(Uint8List roh) {
    img.Image? bild;
    try {
      bild = img.decodeImage(roh);
    } catch (_) {}
    if (bild == null) throw const FormatException('Bitte ein Bild als PNG oder JPEG wählen.');
    bild = img.bakeOrientation(bild);
    if (bild.width > 800 || bild.height > 400) {
      final breit = bild.width / 800 >= bild.height / 400;
      bild = img.copyResize(bild, width: breit ? 800 : null, height: breit ? null : 400, interpolation: img.Interpolation.average);
    }
    bild.exif = img.ExifData();
    final png = img.encodePng(bild, level: 9);
    if (png.length > 600000) throw const FormatException('Das Logo bleibt zu groß. Bitte ein einfacheres Bild wählen.');
    return png;
  }

  static Future<void> speichereLogo(Uint8List? png) async {
    for (final e in await SupabaseService.getExtras('logo')) {
      await SupabaseService.deleteExtra(e.id);
    }
    if (png != null) await SupabaseService.saveExtra('logo', {'daten': base64Encode(png)});
  }

  static Future<RechnungsLayout?> layout() async {
    final e = (await SupabaseService.getExtras('rechnungslayout')).lastOrNull;
    return e == null ? null : RechnungsLayout.fromJson(e.daten);
  }

  static Future<void> speichereLayout(RechnungsLayout? l) async {
    final alt = await SupabaseService.getExtras('rechnungslayout');
    if (l == null) {
      for (final e in alt) {
        await SupabaseService.deleteExtra(e.id);
      }
    } else {
      await SupabaseService.saveExtra('rechnungslayout', l.toJson(), id: alt.lastOrNull?.id ?? '');
    }
  }
}

/// Alle Platzhalter, die in Bausteinen stehen dürfen.
Map<String, String> platzhalter(Dokument d, Profil p, Customer? k) {
  final rechnung = d.typ == 'rechnung';
  final ust = !p.kleinunternehmer && d.ustSatz > 0;
  return {
    'art': rechnung ? 'Rechnung' : 'Angebot',
    'nummer': d.nummer,
    'datum': _tag.format(d.datum),
    'fristwort': rechnung ? 'Zahlbar bis' : 'Gültig bis',
    'faellig': d.faelligAm == null ? '' : _tag.format(d.faelligAm!),
    'netto': _geld.format(d.netto),
    'ust': ust ? _geld.format(d.ust) : '',
    'ust_satz': ust ? d.ustSatz.toStringAsFixed(0) : '',
    'gesamt': _geld.format(p.kleinunternehmer ? d.netto : d.brutto),
    'kleinunternehmer': p.kleinunternehmer ? 'Gemäß § 19 UStG wird keine Umsatzsteuer berechnet.' : '',
    'notizen': d.notizen ?? '',
    'firma': p.firmenname ?? '',
    'inhaber': p.inhaber ?? '',
    'strasse': p.adresse ?? '',
    'ort': p.plzOrt ?? '',
    'email': p.email ?? '',
    'telefon': p.telefon ?? '',
    'steuernummer': p.steuernummer ?? '',
    'ustid': p.ustId ?? '',
    'iban': p.iban ?? '',
    'bic': p.bic ?? '',
    'kunde': k?.name ?? '',
    'kunde_firma': k?.unternehmen ?? '',
    'kunde_strasse': k?.adresse ?? '',
    'kunde_ort': k?.plzOrt ?? '',
  };
}

final _platz = RegExp(r'\{([a-z_]+)\}');
String _setze(String t, Map<String, String> w) => t.replaceAllMapped(_platz, (m) => w[m[1]] ?? m[0]!);

/// Was in einem Baustein steht; Editor und PDF zeigen dasselbe.
List<String> bausteinZeilen(Baustein b, Dokument d, Profil p, Customer? k) {
  final w = platzhalter(d, p, k);
  if (b.art == 'text') return [_setze(b.text, w)];
  if (b.art == 'positionen' || b.wortlaut.isEmpty) return const [];
  final zeilen = <String>[];
  for (final zeile in b.wortlaut.split('\n')) {
    if (!_platz.hasMatch(zeile)) {
      zeilen.add(zeile);
      continue;
    }
    final teile = [
      for (final t in zeile.split(RegExp(r'\s+·\s+')))
        if (_platz.allMatches(t).every((m) => w[m[1]] != '')) _setze(t, w)
    ];
    if (teile.isNotEmpty) zeilen.add(teile.join('  ·  '));
  }
  return zeilen;
}

/// Die vier Spaltenüberschriften der Positionen.
List<String> spalten(Baustein b) {
  final eigene = b.wortlaut.split('·').map((t) => t.trim()).toList();
  final standard = Baustein.standardTexte['positionen']!.split(' · ');
  return [for (var i = 0; i < 4; i++) i < eigene.length && eigene[i].isNotEmpty ? eigene[i] : standard[i]];
}

/// Unterschriften unter Angebot oder Rechnung; leer, wenn keine vorliegt.
List<pw.Widget> unterschriftenBlock(Unterschriften u, Profil p, Customer? k) {
  if (u.ich == null && u.kunde == null) return const [];
  pw.Widget feld(Uint8List? bild, String name) => pw.Expanded(
        child: bild == null
            ? pw.SizedBox()
            : pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                pw.SizedBox(height: 48, child: pw.Image(pw.MemoryImage(bild), fit: pw.BoxFit.contain, alignment: pw.Alignment.centerLeft)),
                pw.Divider(color: PdfColors.grey600),
                pw.Text(name, style: const pw.TextStyle(fontSize: 9)),
              ]),
      );
  final am = u.am == null ? '' : ', unterschrieben am ${_tag.format(u.am!)}';
  return [
    pw.SizedBox(height: 24),
    pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
      feld(u.ich, (p.inhaber ?? '').isNotEmpty ? p.inhaber! : p.firmenname ?? ''),
      pw.SizedBox(width: 32),
      feld(u.kunde, '${k?.name ?? 'Kunde'}$am'),
    ]),
  ];
}

/// PDF nach eigener Vorlage. Die Positionen wachsen nach unten; was darunter liegt, rückt mit.
Future<Uint8List> gestaltetesPdf(Dokument d, Profil p, Customer? k, RechnungsLayout l, Uint8List? logo,
    [Unterschriften unterschriften = const Unterschriften()]) async {
  final tabelle = l.von('positionen');
  final sichtbar = l.bausteine.where((b) => b.sichtbar && b.art != 'positionen').toList();
  final fuss = sichtbar.where((b) => b.art == 'fusszeile').toList();
  final oben = sichtbar.where((b) => b.art != 'fusszeile' && b.y < tabelle.y).toList();
  final unten = sichtbar.where((b) => b.art != 'fusszeile' && b.y >= tabelle.y).toList();

  pw.Widget inhalt(Baustein b) {
    final farbe = PdfColor.fromInt(b.farbe);
    if (b.art == 'linie') return pw.Container(color: farbe);
    if (b.art == 'unterschrift') {
      final bild = unterschriften.ich;
      if (bild == null) return pw.SizedBox();
      return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Expanded(child: pw.Image(pw.MemoryImage(bild), fit: pw.BoxFit.contain, alignment: _bild(b.ausrichtung))),
        pw.Container(height: .8, color: PdfColors.grey600),
        pw.SizedBox(height: 4),
        pw.Text((p.inhaber ?? '').isNotEmpty ? p.inhaber! : p.firmenname ?? '',
            textAlign: _text(b.ausrichtung), style: pw.TextStyle(fontSize: b.groesse, color: farbe)),
      ]);
    }
    if (b.art == 'logo') {
      return logo == null ? pw.SizedBox() : pw.Image(pw.MemoryImage(logo), fit: pw.BoxFit.contain, alignment: _bild(b.ausrichtung));
    }
    final zeilen = bausteinZeilen(b, d, p, k);
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, mainAxisSize: pw.MainAxisSize.min, children: [
      for (var i = 0; i < zeilen.length; i++)
        pw.Text(zeilen[i],
            textAlign: _text(b.ausrichtung),
            style: pw.TextStyle(
                fontSize: b.groesse,
                color: farbe,
                fontWeight: b.fett || (b.art == 'summen' && i == zeilen.length - 1) ? pw.FontWeight.bold : pw.FontWeight.normal)),
    ]);
  }

  pw.Widget flaeche(List<Baustein> teile, double ab, double hoehe) => pw.SizedBox(
      width: seitenBreite,
      height: hoehe,
      child: pw.Stack(children: [
        for (final b in teile)
          pw.Positioned(
              left: b.x,
              top: b.y - ab,
              child: pw.SizedBox(width: b.w, height: const {'logo', 'linie', 'unterschrift'}.contains(b.art) ? b.h : null, child: inhalt(b))),
      ]));
  double ende(List<Baustein> teile, double ab) => teile.fold(0.0, (m, b) => b.y + b.h - ab > m ? b.y + b.h - ab : m);

  final start = tabelle.y + tabelle.h;
  final untenAb = unten.fold<double>(start, (m, b) => b.y < m ? b.y : m);
  final abstand = (untenAb - start).clamp(12.0, 80.0);

  pw.Widget zelle(String t, {bool fett = false, bool rechts = false}) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 4),
      child: pw.Text(t,
          textAlign: rechts ? pw.TextAlign.right : pw.TextAlign.left,
          style: pw.TextStyle(
              fontSize: tabelle.groesse,
              color: PdfColor.fromInt(tabelle.farbe),
              fontWeight: fett ? pw.FontWeight.bold : pw.FontWeight.normal)));

  final doc = pw.Document(theme: await pdfSchrift());
  doc.addPage(pw.MultiPage(
    maxPages: 40,
    pageTheme: pw.PageTheme(
      pageFormat: PdfPageFormat.a4,
      margin: pw.EdgeInsets.only(bottom: fuss.isEmpty ? 40 : (seitenHoehe - fuss.first.y + 8).clamp(40.0, 240.0)),
      buildForeground: (_) => pw.FullPage(ignoreMargins: true, child: flaeche(fuss, 0, seitenHoehe)),
    ),
    header: (c) => c.pageNumber == 1 ? pw.SizedBox() : pw.SizedBox(height: 40),
    build: (_) => [
      flaeche(oben, 0, tabelle.y),
      pw.Padding(
        padding: pw.EdgeInsets.only(left: tabelle.x, right: (seitenBreite - tabelle.x - tabelle.w).clamp(0.0, seitenBreite)),
        child: pw.Table(
          columnWidths: const {
            0: pw.FlexColumnWidth(5),
            1: pw.FlexColumnWidth(1.2),
            2: pw.FlexColumnWidth(1.8),
            3: pw.FlexColumnWidth(1.8)
          },
          border: const pw.TableBorder(
              horizontalInside: pw.BorderSide(color: PdfColors.grey300), bottom: pw.BorderSide(color: PdfColors.grey500)),
          children: [
            pw.TableRow(repeat: true, decoration: pw.BoxDecoration(color: PdfColor.fromInt(l.akzent)), children: [
              for (final (i, t) in spalten(tabelle).indexed) zelle(t, fett: true, rechts: i > 0),
            ]),
            for (final pos in d.positionen)
              pw.TableRow(children: [
                zelle(pos.beschreibung),
                zelle(NumberFormat('#,##0.##', 'de_DE').format(pos.menge), rechts: true),
                zelle(_geld.format(pos.einzelpreis), rechts: true),
                zelle(_geld.format(pos.summe), rechts: true),
              ]),
          ],
        ),
      ),
      if (unten.isNotEmpty) ...[pw.SizedBox(height: abstand), flaeche(unten, untenAb, ende(unten, untenAb))],
      // die eigene Unterschrift sitzt in ihrem Baustein; darunter folgt nur die des Kunden
      for (final w in unterschriftenBlock(Unterschriften(kunde: unterschriften.kunde, am: unterschriften.am), p, k)) pw.Padding(padding: const pw.EdgeInsets.symmetric(horizontal: 40), child: w),
    ],
  ));
  return doc.save();
}

pw.TextAlign _text(String a) => a == 'rechts' ? pw.TextAlign.right : (a == 'mitte' ? pw.TextAlign.center : pw.TextAlign.left);
pw.Alignment _bild(String a) => a == 'rechts' ? pw.Alignment.topRight : (a == 'mitte' ? pw.Alignment.topCenter : pw.Alignment.topLeft);
