import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:intl/date_symbol_data_local.dart';
import 'package:personal_dashboard/models/shotlist.dart';
import 'package:personal_dashboard/services/google_direkt.dart';
import 'package:personal_dashboard/services/shotlist_pdf.dart';
import 'package:personal_dashboard/services/shotlist_plan.dart';
import 'package:personal_dashboard/views/widgets/teilen_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('alte Einträge bleiben lesbar und behalten nach dem Speichern ihre Kennung', () {
    final alt = ShotlistScene.fromJson({'szene_nummer': 1, 'beschreibung': 'Ringe', 'ist_erledigt': true});
    expect(alt.prio, 'soll');
    expect(alt.istErledigt, isTrue);
    expect(ShotlistScene.fromJson(alt.toJson()).id, alt.id);
    final kopie = alt.copyWith(neueKennung: true, istErledigt: false);
    expect(kopie.id, isNot(alt.id));
    expect(kopie.beschreibung, 'Ringe');
  });

  test('Zeitplan zählt die Dauern ab Drehbeginn', () {
    final s = [ShotlistScene(dauer: 45), ShotlistScene(dauer: 30), ShotlistScene()];
    expect(zeitplan(s, minuten('23:30')).values, ['23:30', '00:15', '00:45']);
    expect(zeitplan(s, null), isEmpty);
    expect(minuten('25:00'), isNull);
    expect(dauerText(135), '2 h 15 min');
  });

  test('CSV geht hin und zurück, fremde Dateien ohne Beschreibung werden abgelehnt', () {
    final s = nummeriert([ShotlistScene(szene: 'A', beschreibung: 'Zeile; mit "Zeichen"\nzwei', dauer: 5, prio: 'muss')]);
    final z = ausCsv('﻿${alsCsv(s)}').single;
    expect([z.szene, z.beschreibung, z.dauer, z.prio], ['A', 'Zeile; mit "Zeichen"\nzwei', 5, 'muss']);
    expect(ausCsv('Beschreibung,Größe\nTor,Totale').single.einstellungsGroesse, 'Totale');
    expect(() => ausCsv('a;b\n1;2'), throwsFormatException);
  });

  test('PDF entsteht als Tabelle und Storyboard, auch über viele Seiten', () async {
    await initializeDateFormatting('de_DE');
    final shots = [
      for (var i = 0; i < 80; i++) ...vorlage('Interview').take(1).map((v) => v.copyWith(neueKennung: true, szeneNummer: i + 1)),
    ];
    final bild = img.encodeJpg(img.Image(width: 16, height: 9));
    for (final storyboard in [false, true]) {
      final pdf = await shotlistPdf('Test', shots, beginn: 540, bilder: {shots.first.id: bild}, storyboard: storyboard);
      expect(ascii.decode(pdf.sublist(0, 4)), '%PDF');
    }
    expect((await shotlistPdf('Leer', const [], nurOffene: true)).length, greaterThan(500));
  });

  test('Teilen: am Mac eigene Wege, am Handy das Menü des Systems', () {
    expect(teilenZiele(web: false, system: TargetPlatform.macOS, pdf: true),
        [TeilenZiel.oeffnen, TeilenZiel.speichern, TeilenZiel.mail, TeilenZiel.whatsapp, TeilenZiel.drucken]);
    expect(teilenZiele(web: true, system: TargetPlatform.iOS, pdf: false), [TeilenZiel.speichern, TeilenZiel.system]);
  });

  test('Google-Fehler sagen, was zu tun ist', () {
    expect(GoogleDirekt.klartext('The user must be signed up for Google Calendar.'), contains('calendar.google.com'));
    expect(GoogleDirekt.klartext('Etwas anderes'), 'Etwas anderes');
  });
}
