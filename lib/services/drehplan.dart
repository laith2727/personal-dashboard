import 'dart:convert';

import 'package:flutter/material.dart' show DateUtils;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/calendar.dart';
import '../models/extra.dart';
import '../models/location.dart';
import '../models/project.dart';
import '../views/widgets/teilen_dialog.dart';
import 'shotlist_pdf.dart';
import 'sonne.dart';

/// Ein Blatt für Team und Kunde: Tag, Ort, Licht, Termine, Szenen, Packliste und Moodboard.
Future<void> shareDrehplan(Project p, DateTime tag, LocationItem? ort,
    List<CalendarItem> termine, List<Extra> bilder) async {
  final theme = await pdfSchrift();
  final datum = DateFormat('EEEE, d. MMMM y', 'de_DE').format(tag);
  final k = koordinaten(ort?.koordinaten) ?? koordinaten(ort?.mapsUrl);
  const klein = pw.TextStyle(fontSize: 10);
  pw.Widget titel(String t) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 16, bottom: 6),
      child: pw.Text(t,
          style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)));
  final amTag = termine
      .where((t) =>
          t.projektId == p.id && DateUtils.isSameDay(t.datumZeit, tag))
      .toList()
    ..sort((a, b) => a.datumZeit.compareTo(b.datumZeit));

  final doc = pw.Document(theme: theme);
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    maxPages: 100,
    build: (ctx) => [
      pw.Text('Drehplan: ${p.titel}',
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 4),
      pw.Text(datum),
      if (ort != null) ...[
        titel('Ort'),
        pw.Text(
            [ort.name, ort.adresse, ort.kontakt]
                .where((t) => (t ?? '').isNotEmpty)
                .join('\n'),
            style: klein),
      ],
      if (k != null) ...[
        titel('Licht'),
        for (final z in sonnenzeilen(
            sonnentag(DateTime(tag.year, tag.month, tag.day), k.$1, k.$2)))
          pw.Text('${z.$1}: ${z.$2}', style: klein),
      ],
      if (amTag.isNotEmpty) ...[
        titel('Zeitplan'),
        for (final t in amTag)
          pw.Text(
              '${t.ganztaegig ? 'ganztägig' : DateFormat('HH:mm').format(t.datumZeit)}  ${t.titel}',
              style: klein),
      ],
      if (p.shotlist.isNotEmpty) ...[
        titel('Shotlist'),
        ...shotTabellen(p.shotlist),
      ],
      if (p.checkliste.any((c) => !c.done)) ...[
        titel('Noch zu erledigen'),
        for (final c in p.checkliste.where((c) => !c.done))
          pw.Bullet(text: c.text, style: klein),
      ],
      if (bilder.isNotEmpty) ...[
        titel('Moodboard'),
        pw.Wrap(spacing: 8, runSpacing: 8, children: [
          for (final b in bilder)
            pw.SizedBox(
                width: 160,
                height: 120,
                child: pw.Image(pw.MemoryImage(base64Decode(b.text('daten'))),
                    fit: pw.BoxFit.contain)),
        ]),
      ],
    ],
  ));
  await teile(await doc.save(), 'Drehplan-${DateFormat('yyyy-MM-dd').format(tag)}.pdf', betreff: 'Drehplan ${p.titel}');
}
