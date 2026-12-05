import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:personal_dashboard/models/customer.dart';
import 'package:personal_dashboard/models/profil.dart';
import 'package:personal_dashboard/models/project.dart';
import 'package:personal_dashboard/models/calendar.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/supabase_service.dart';
import 'package:personal_dashboard/services/vorgaben.dart';
import 'package:personal_dashboard/services/zugang.dart';
import 'package:personal_dashboard/views/dashboard.dart';

class _Mem implements LocalPersistence {
  String? d;
  @override
  Future<String?> load() async => d;
  @override
  Future<void> save(String j) async => d = j;
}

void main() {
  testWidgets('Erste Schritte: einmal erledigt ausgeblendet, wieder eingeschaltet bleiben sie', (t) async {
    await initializeDateFormatting('de_DE');
    LocalDb.instance = LocalDb(_Mem());
    Zugang.speicher = _Mem();
    Vorgaben.aktuell = const Vorgaben();
    await SupabaseService.saveProfil(Profil(userId: 'lokal', vorname: 'Max', inhaber: 'Max', adresse: 'Weg 1', plzOrt: '12345 Ort', iban: 'DE00', eingerichtet: true));
    await SupabaseService.saveCustomer(Customer(name: 'K', createdAt: DateTime(2026)));
    await SupabaseService.saveProject(Project(titel: 'P', typ: ProjektTyp.values.first, status: ProjektStatus.values.first));
    await SupabaseService.saveCalendarItem(CalendarItem(titel: 'T', typ: 'event', datumZeit: DateTime.now()));
    t.view.physicalSize = const Size(390, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: DashboardView()));
    await t.pumpAndSettle();
    expect(find.text('Erste Schritte'), findsNothing);
    await t.tap(find.byTooltip('Startseite anpassen'));
    await t.pumpAndSettle();
    await t.tap(find.text('Erste Schritte'));
    await t.pumpAndSettle();
    await t.tap(find.text('Fertig'));
    await t.pumpAndSettle();
    expect(find.text('Erste Schritte'), findsOneWidget);
    expect(Vorgaben.aktuell.startseiteAus, isNot(contains('Erste Schritte')));
    expect(t.takeException(), isNull);
  });

  test('zwei Einträge einer Einstellung: der zuletzt geänderte gilt', () async {
    LocalDb.instance = LocalDb(_Mem());
    await SupabaseService.saveExtra('navigation', {'ausgeblendet': ['/a']});
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await SupabaseService.saveExtra('navigation', {'ausgeblendet': ['/b']});
    final alt = (await SupabaseService.getExtras('navigation')).first;
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await SupabaseService.saveExtra('navigation', {'ausgeblendet': ['/c']}, id: alt.id);
    expect((await SupabaseService.getExtras('navigation')).last.daten['ausgeblendet'], ['/c']);
  });
}
