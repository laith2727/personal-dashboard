import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/zugang.dart';
import 'package:personal_dashboard/views/tools/galerien_view.dart';

class _Mem implements LocalPersistence {
  String? data;
  @override
  Future<String?> load() async => data;
  @override
  Future<void> save(String json) async => data = json;
}

void main() {
  testWidgets('beide Clouds verbunden: Ziel wählbar, bei Drive kein Passwort nötig; schmales Handy', (t) async {
    await initializeDateFormatting('de_DE');
    LocalDb.instance = LocalDb(_Mem());
    Zugang.speicher = _Mem();
    await Zugang.speichern(Zugang({'google_token': 't', 'google_drive': '1', 'google_mail': 'a@b.de', 'cloud_adresse': 'https://c.de', 'cloud_nutzer': 'a', 'cloud_passwort': 'p'}));
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: GalerienView()));
    await t.pumpAndSettle();
    // Drive verbunden, eigene Seite noch nicht: die Einrichtung zeigt nur den offenen Schritt
    expect(find.text('Google Drive verbinden'), findsNothing);
    expect(find.text('Seite einrichten'), findsOneWidget);
    await t.tap(find.text('Speicher und Einstellungen'));
    await t.pumpAndSettle();
    expect(find.text('Verbunden: a@b.de'), findsOneWidget);
    await t.tap(find.text('Neue Galerie'));
    await t.pumpAndSettle();
    expect(find.text('Dateien zu Nextcloud laden'), findsOneWidget);
    await t.tap(find.descendant(of: find.byType(SegmentedButton<String>), matching: find.text('Google Drive')));
    await t.pumpAndSettle();
    expect(find.text('Dateien zu Google Drive laden'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
