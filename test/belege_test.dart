import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:personal_dashboard/models/finanz.dart';
import 'package:personal_dashboard/services/belege.dart';
import 'package:personal_dashboard/services/jahresmappe.dart';
import 'package:personal_dashboard/services/preise.dart';

void main() {
  test('Bilder werden verkleinert, falsche und zu große Dateien abgelehnt', () {
    final png = img.encodePng(img.Image(width: 3000, height: 1000));
    final a = aufbereiten('quittung.png', png);
    expect((a.name, a.mime, img.decodeImage(a.bytes)!.width), ('quittung.jpg', 'image/jpeg', 1600));
    expect(() => aufbereiten('x.heic', Uint8List.fromList([1, 2, 3])), throwsException);
    expect(() => aufbereiten('x.pdf', Uint8List(2000000)), throwsException);
  });

  test('Jahres-CSV: nur das Jahr, keine Formeln, Beleg vermerkt', () {
    final csv = jahresCsv([
      FinanzEintrag(id: 'a', typ: 'ausgabe', betrag: 12.5, datum: DateTime(2026, 3, 1), beschreibung: '=1+1;x'),
      FinanzEintrag(typ: 'einnahme', betrag: 1, datum: DateTime(2025, 3, 1)),
    ], 2026, {'a'});
    expect(csv.trim().split('\n'), hasLength(2));
    expect(csv, contains("'=1+1 x;12,50;ja"));
  });

  test('Preisrechner: Aufschlag nur auf Arbeit', () {
    final p = preisPositionen(tage: 1, tagessatz: 800, stunden: 5, stundensatz: 80, km: 100, kmSatz: 0.3, nutzung: 25);
    expect(p.map((x) => x.summe), [800, 400, 300, 30]);
    expect(preisPositionen(km: 0), isEmpty);
  });
}
