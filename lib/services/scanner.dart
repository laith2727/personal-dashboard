import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'belege.dart';
import 'kamera_stub.dart' if (dart.library.js_interop) 'kamera_web.dart';

/// Scannen gibt es nur auf Telefon und Tablet, nicht in den Programmen für Mac und Windows.
bool get kannScannen => defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

/// Eine Seite wird ein Bild, mehrere werden ein PDF. Bei vielen Seiten sinkt die Auflösung, bis es passt.
Future<Anhang> scanAnhang(List<Uint8List> seiten, String name, {int kante = 1600, int hoechstens = 1500000}) async {
  if (seiten.length == 1) return aufbereiten('$name.jpg', seiten.single, kante: kante, hoechstens: hoechstens);
  for (var k = kante; k >= 700; k -= 300) {
    final doc = pw.Document();
    for (final s in seiten) {
      final a = aufbereiten('seite.jpg', s, kante: k, hoechstens: hoechstens);
      final b = img.decodeJpg(a.bytes)!;
      doc.addPage(pw.Page(
          pageFormat: PdfPageFormat(595, 595 * b.height / b.width),
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Image(pw.MemoryImage(a.bytes), fit: pw.BoxFit.contain)));
    }
    final pdf = await doc.save();
    if (pdf.length <= hoechstens) return Anhang('$name.pdf', 'application/pdf', pdf);
  }
  throw Exception('Der Scan ist zu groß. Bitte scannen Sie weniger Seiten auf einmal.');
}

/// Öffnet den Scanner. null heißt abgebrochen. Direkt aus dem Antippen aufrufen.
Future<Anhang?> scanne(String name) async {
  final seiten = await seitenAufnehmen();
  if (seiten.isEmpty) return null;
  final h = DateTime.now();
  String z(int n) => '$n'.padLeft(2, '0');
  // im Browser ist der Speicher knapp
  return scanAnhang(seiten, '$name ${z(h.day)}.${z(h.month)}.${h.year}', kante: kIsWeb ? 1000 : 1600, hoechstens: kIsWeb ? 400000 : 1500000);
}
