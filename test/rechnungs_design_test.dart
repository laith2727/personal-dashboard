import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:intl/date_symbol_data_local.dart';
import 'package:personal_dashboard/models/customer.dart';
import 'package:personal_dashboard/models/dokument.dart';
import 'package:personal_dashboard/models/profil.dart';
import 'package:personal_dashboard/models/rechnungs_layout.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/rechnungs_design.dart';
import 'package:personal_dashboard/views/tools/rechnungs_editor_view.dart';

class _Mem implements LocalPersistence {
  String? d;
  @override
  Future<String?> load() async => d;
  @override
  Future<void> save(String j) async => d = j;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => LocalDb.instance = LocalDb(_Mem()));

  test('Vorlage bleibt auf der Seite und bekommt fehlende Pflichtteile zurück', () {
    final l = RechnungsLayout.fromJson({
      'bausteine': [
        {'id': 'x', 'art': 'text', 'x': 9999, 'y': -5, 'w': 100, 'h': 20, 'text': 'Hallo {kunde}'}
      ]
    });
    final t = l.bausteine.first;
    expect((t.x, t.y), (seitenBreite - 100, 0));
    expect(l.von('positionen').w, greaterThan(0));
    expect(bausteinZeilen(t, Dokument(typ: 'rechnung', nummer: '1', datum: DateTime(2026)), Profil(userId: ''), Customer(name: 'Eva')), ['Hallo Eva']);
  });

  test('Logo wird verkleinert, speichern und entfernen geht', () async {
    final png = RechnungsDesign.logoAufbereiten(img.encodePng(img.Image(width: 3000, height: 600)));
    final b = img.decodePng(png)!;
    expect((b.width, b.height), (800, 160));
    await RechnungsDesign.speichereLogo(png);
    expect(await RechnungsDesign.logo(), png);
    await RechnungsDesign.speichereLogo(null);
    expect(await RechnungsDesign.logo(), isNull);
    expect(() => RechnungsDesign.logoAufbereiten(utf8.encode('nein')), throwsFormatException);
  });

  test('Jeder Text lässt sich ändern; Fehlendes fällt weg; gesperrt bleibt liegen', () async {
    await initializeDateFormatting('de_DE');
    final d = Dokument(typ: 'rechnung', nummer: 'R-7', datum: DateTime(2026, 12, 4), positionen: [Position(einzelpreis: 100)]);
    final p = Profil(userId: '', iban: 'DE00', kleinunternehmer: true);
    final l = RechnungsLayout.standard();
    expect(bausteinZeilen(l.von('datum'), d, p, null), ['Datum: 04.12.2026']);
    expect(bausteinZeilen(l.von('fusszeile'), d, p, null), ['IBAN: DE00']);
    expect(bausteinZeilen(l.von('summen'), d, p, null), hasLength(2));
    final t = l.von('titel')..text = 'Quittung Nr. {nummer}';
    t.gesperrt = true;
    final zurueck = RechnungsLayout.fromJson(l.toJson()).von('titel');
    expect((bausteinZeilen(zurueck, d, p, null).single, zurueck.gesperrt), ('Quittung Nr. R-7', true));
    l.von('positionen').text = 'Leistung · Anzahl';
    expect(spalten(l.von('positionen')), ['Leistung', 'Anzahl', 'Einzelpreis', 'Summe']);
  });

  testWidgets('Rückgängig und Wiederholen: ein Zug ist ein Schritt, mit Tasten und Knöpfen', (t) async {
    await initializeDateFormatting('de_DE');
    t.view.physicalSize = const Size(1200, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: RechnungsEditorView()));
    await t.pumpAndSettle();
    final titel = find.byKey(const ValueKey('titel'));
    Offset lage() => t.getTopLeft(titel);
    final start = lage();
    await t.timedDrag(titel, const Offset(0, 60), const Duration(milliseconds: 300));
    await t.pumpAndSettle();
    final unten = lage();
    await t.timedDrag(titel, const Offset(40, 0), const Duration(milliseconds: 300));
    await t.pumpAndSettle();
    final rechts = lage();
    expect(rechts, isNot(unten));
    Future<void> taste(LogicalKeyboardKey halte, LogicalKeyboardKey t2, {bool um = false}) async {
      await t.sendKeyDownEvent(halte);
      if (um) await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await t.sendKeyEvent(t2);
      if (um) await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await t.sendKeyUpEvent(halte);
      await t.pumpAndSettle();
    }

    await taste(LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.keyZ);
    expect(lage(), unten);
    await taste(LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.keyZ);
    expect(lage(), start);
    await taste(LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.keyZ, um: true);
    expect(lage(), unten);
    await taste(LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.keyY);
    expect(lage(), rechts);
    await t.tap(find.byTooltip('Rückgängig'));
    await t.pumpAndSettle();
    expect(lage(), unten);
    expect(t.takeException(), isNull);
  });

  testWidgets('Gesperrter Baustein lässt sich nicht ziehen', (t) async {
    await initializeDateFormatting('de_DE');
    final l = RechnungsLayout.standard();
    l.von('titel').gesperrt = true;
    // die Datenbank wurde außerhalb der Testuhr angelegt
    await t.runAsync(() => RechnungsDesign.speichereLayout(l));
    t.view.physicalSize = const Size(1200, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: RechnungsEditorView()));
    await t.pumpAndSettle();
    final titel = find.byKey(const ValueKey('titel'));
    final vorher = t.getTopLeft(titel);
    await t.drag(titel, const Offset(0, 60));
    await t.pumpAndSettle();
    expect(t.getTopLeft(titel), vorher);
    expect(find.text('Zum Ändern entsperren.'), findsOneWidget);
    expect(find.text('Text'), findsOneWidget); // nur der Knopf zum Hinzufügen, kein Textfeld
    expect(t.takeException(), isNull);
  });

  test('PDF nach eigener Vorlage, auch mit vielen Positionen', () async {
    await initializeDateFormatting('de_DE');
    final d = Dokument(typ: 'rechnung', nummer: 'R-1', datum: DateTime(2026, 12, 3), positionen: [for (var i = 0; i < 120; i++) Position(beschreibung: 'P$i', einzelpreis: 1)]);
    final pdf = await gestaltetesPdf(d, Profil(userId: '', iban: 'DE00'), null, RechnungsLayout.standard(), img.encodePng(img.Image(width: 80, height: 40)));
    expect(ascii.decode(pdf.sublist(0, 4)), '%PDF');
  });

  for (final breite in [390.0, 1200.0]) {
    testWidgets('Editor bei Breite $breite: Baustein ziehen verschiebt ihn', (t) async {
      await initializeDateFormatting('de_DE');
      t.view.physicalSize = Size(breite, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(const MaterialApp(home: RechnungsEditorView()));
      await t.pumpAndSettle();
      final titel = find.byKey(const ValueKey('titel'));
      final vorher = t.getTopLeft(titel);
      await t.drag(titel, const Offset(0, 60));
      await t.pumpAndSettle();
      expect(t.getTopLeft(titel).dy, greaterThan(vorher.dy + 20));
      expect(t.takeException(), isNull);
    });
  }
}
