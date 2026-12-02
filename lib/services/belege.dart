import 'dart:typed_data';

import 'package:image/image.dart' as img;

class Anhang {
  Anhang(this.name, this.mime, this.bytes);
  final String name, mime;
  final Uint8List bytes;
}

/// Macht Dateien klein genug für den Speicher: Bilder werden verkleinert, PDFs nur geprüft.
/// shortcut: Anhänge liegen als Text in der Datenbank und wandern mit jedem Abgleich mit;
/// bei vielen Belegen eigene Dateien und einzelnen Abgleich bauen.
Anhang aufbereiten(String name, Uint8List bytes,
    {int kante = 1600, int hoechstens = 1500000}) {
  final klein = name.toLowerCase();
  if (klein.endsWith('.pdf')) {
    if (bytes.length > hoechstens)
      throw Exception(
          'Das PDF ist zu groß (höchstens ${hoechstens ~/ 1000} KB).');
    return Anhang(name, 'application/pdf', bytes);
  }
  img.Image? bild;
  try {
    bild = img.decodeImage(bytes);
  } catch (_) {}
  if (bild == null)
    throw Exception(
        'Bitte ein Bild (JPEG, PNG) oder ein PDF wählen. HEIC-Fotos vorher als JPEG speichern.');
  bild = img.bakeOrientation(bild);
  if (bild.width > kante || bild.height > kante) {
    bild = img.copyResize(bild,
        width: bild.width >= bild.height ? kante : null,
        height: bild.height > bild.width ? kante : null);
  }
  // Metadaten wie der Aufnahmeort werden nicht mitgespeichert
  bild.exif = img.ExifData();
  final jpg = img.encodeJpg(bild, quality: 75);
  if (jpg.length > hoechstens)
    throw Exception('Das Bild bleibt zu groß. Bitte ein kleineres wählen.');
  return Anhang(
      '${name.replaceAll(RegExp(r'\.[^.]*$'), '')}.jpg', 'image/jpeg', jpg);
}
