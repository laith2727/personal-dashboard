import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:personal_dashboard/models/dokument.dart';
import 'package:personal_dashboard/models/profil.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/pdf_helper.dart';
import 'package:personal_dashboard/services/supabase_service.dart';
import 'package:personal_dashboard/services/unterschriften.dart';
import 'package:personal_dashboard/views/widgets/signature_dialog.dart';

class _Speicher implements LocalPersistence {
  String? inhalt;
  @override
  Future<String?> load() async => inhalt;
  @override
  Future<void> save(String json) async => inhalt = json;
}

void main() {
  testWidgets('Handy hochkant: Feld ist quer, die Unterschrift kommt zugeschnitten zurück', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    String? ergebnis;
    await t.pumpWidget(MaterialApp(
        home: Builder(builder: (c) => TextButton(onPressed: () async => ergebnis = await showSignatureDialog(c, 'Angebot A-1'), child: const Text('los')))));
    await t.tap(find.text('los'));
    await t.pumpAndSettle();
    final feld = find.byKey(const Key('unterschriftsfeld'));
    expect(t.widget<RotatedBox>(find.byType(RotatedBox)).quarterTurns, 1);
    expect(t.getRect(feld).height, greaterThan(t.getRect(feld).width)); // auf dem Bildschirm hochkant = beim Drehen quer
    // beim gedrehten Handy ist „nach rechts“ auf dem Bildschirm „nach unten“
    await t.dragFrom(t.getCenter(feld), const Offset(0, 300));
    await t.pump();
    await t.runAsync(() async {
      await t.tap(find.text('Übernehmen'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await t.pumpAndSettle();
    final bild = img.decodePng(base64Decode(ergebnis!))!;
    expect(bild.width, greaterThan(bild.height * 5));
    expect(t.takeException(), isNull);
  });

  test('Unterschrift des Kunden gilt nur für den unterschriebenen Inhalt und steht im PDF', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    LocalDb.instance = LocalDb(_Speicher());
    final png = base64Encode(img.encodePng(img.Image(width: 40, height: 10)));
    final d = Dokument(id: 'd1', typ: 'angebot', nummer: 'A-1', datum: DateTime(2026, 12, 4), positionen: [Position(beschreibung: 'Dreh', einzelpreis: 100)]);
    final ohne = (await PdfHelper.build(d, Profil(), null)).length;
    await Unterschriften.speichereMeine(png);
    await Unterschriften.speichereKunde(d, png);
    final u = await Unterschriften.fuer(d);
    expect((u.ich != null, u.kunde != null, u.am != null), (true, true, true));
    expect((await PdfHelper.build(d, Profil(), null)).length, greaterThan(ohne));
    expect((await Unterschriften.fuer(d.copyWith(status: 'angenommen'))).kunde, isNotNull);
    expect((await Unterschriften.fuer(d.copyWith(positionen: [Position(einzelpreis: 900)]))).kunde, isNull);
    await Unterschriften.speichereKunde(d, null);
    expect(await SupabaseService.getExtras('doksignatur'), isEmpty);
  });
}
