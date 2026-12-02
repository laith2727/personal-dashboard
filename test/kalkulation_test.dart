import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:personal_dashboard/models/profil.dart';
import 'package:personal_dashboard/services/kalkulation.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/supabase_service.dart';
import 'package:personal_dashboard/services/zugang.dart';
import 'package:personal_dashboard/views/einrichtung/einrichtung_view.dart';

class _Mem implements LocalPersistence {
  String? data;
  @override
  Future<String?> load() async => data;
  @override
  Future<void> save(String json) async => data = json;
}

void main() {
  test('Kalkulation: Kosten, Leben und Steuern ergeben den Satz', () {
    final r = kalkuliere(
        {...vorgaben, 'netto': 2000, 'steuer': 20, 'anschaffung': 10000, 'jahre': 5, 'tage': 5, 'urlaub': 30, 'krank': 10, 'feiertage': 10, 'abrechenbar': 50, 'wagnis': 0},
        [Ausgabe('Miete', betrag: 500), Ausgabe('Versicherung', betrag: 600, jaehrlich: true)]);
    expect((r.betrieb, r.abschreibung, r.gewinn, r.umsatz), (6600, 2000, 30000, 38600));
    expect((r.arbeitstage, r.abrechenbareTage, r.tagessatz, r.stundensatz), (210, 105, 370, 50));
    expect(kalkuliere({...vorgaben, 'abrechenbar': 0, 'netto': 1}, []).tagessatz, 0);
  });

  test('Speichern übergibt die Sätze an den Preisrechner, ohne Doppelte', () async {
    LocalDb.instance = LocalDb(_Mem());
    final d = await KalkulationDaten.laden();
    expect(d.ausgaben.length, uebliche.values.expand((g) => g).length);
    d.werte['netto'] = 2500;
    await d.speichern();
    await d.speichern();
    expect(await SupabaseService.getExtras('kalkulation'), hasLength(1));
    expect((await SupabaseService.getExtras('preise')).single.zahl('tagessatz'), greaterThan(0));
    expect((await KalkulationDaten.laden()).werte['netto'], 2500);
  });

  testWidgets('Einrichtung: alle Schritte auf dem Handy, Eingaben werden mit „Weiter“ gespeichert', (t) async {
    await initializeDateFormatting('de_DE');
    LocalDb.instance = LocalDb(_Mem());
    Zugang.speicher = _Mem();
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    var fertig = false;
    await t.pumpWidget(MaterialApp(home: EinrichtungView(profil: Profil(), onFertig: () => fertig = true, onNeuPruefen: () {})));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byType(Checkbox));
    await t.pumpAndSettle();
    await t.tap(find.byType(Checkbox));
    await t.pump();
    Future<void> weiter() async {
      await t.tap(find.byType(FilledButton).last);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }

    await weiter();
    await t.enterText(find.widgetWithText(TextFormField, 'Vorname'), 'Kim');
    await weiter();
    await weiter();
    await weiter();
    expect(find.text('Kosten und Preise'), findsOneWidget);
    await t.ensureVisible(find.widgetWithText(TextFormField, 'Gewünschtes Netto im Monat (€)'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextFormField, 'Gewünschtes Netto im Monat (€)'), '2000');
    await weiter();
    expect(find.text('Ihre Zugänge'), findsOneWidget);
    await t.ensureVisible(find.widgetWithText(TextField, 'YouTube-Kanal (zum Beispiel @name)'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'YouTube-Kanal (zum Beispiel @name)'), '@kim');
    await weiter();
    expect(find.text('Geräte und Erinnerungen'), findsOneWidget);
    await t.tap(find.text('Einrichtung abschließen'));
    await t.pumpAndSettle();
    expect(fertig, isTrue);
    expect((await SupabaseService.getExtras('kalkulation')).single.zahl('netto'), 2000);
    expect((await Zugang.laden()).youtubeKanal, '@kim');
    expect((await SupabaseService.getProfil()).vorname, 'Kim');
  });
}
