
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/models/customer.dart';
import 'package:personal_dashboard/models/dokument.dart';
import 'package:personal_dashboard/models/finanz.dart';
import 'package:personal_dashboard/services/kunden_import.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/supabase_service.dart';
import 'package:personal_dashboard/services/zahl.dart';

class _Mem implements LocalPersistence {
  String? data;
  @override
  Future<String?> load() async => data;
  @override
  Future<void> save(String json) async => data = json;
}

Dokument _r(String nr, [String status = 'entwurf']) => Dokument(typ: 'rechnung', nummer: nr, status: status, datum: DateTime.now());

void main() {
  setUp(() => LocalDb.instance = LocalDb(_Mem()));

  test('eine gelöschte Rechnungsnummer wird nicht neu vergeben', () async {
    final jahr = DateTime.now().year;
    await SupabaseService.saveDokument(_r('R-$jahr-001'));
    await SupabaseService.saveDokument(_r('R-$jahr-002'));
    final zweite = (await SupabaseService.getDokumente()).firstWhere((d) => d.nummer.endsWith('002'));
    await SupabaseService.deleteDokument(zweite.id);
    expect(await SupabaseService.nextDokumentNummer('rechnung', 'R'), 'R-$jahr-003');
    expect([_r('a', 'entwurf').offen, _r('b', 'gesendet').offen, _r('c', 'storniert').offen], [false, true, false]);
  });

  test('Papierkorb: zurückholen mit gleicher Kennung, Belege erst beim endgültigen Löschen weg', () async {
    await SupabaseService.saveFinanz(FinanzEintrag(typ: 'ausgabe', betrag: 5, datum: DateTime(2026), beschreibung: 'Taxi'));
    final f = (await SupabaseService.getFinanzen()).single;
    await SupabaseService.saveExtra('beleg', {'name': 'x'}, bezug: f.id);
    await SupabaseService.deleteFinanz(f.id);
    expect(await SupabaseService.getFinanzen(), isEmpty);
    expect(await SupabaseService.getExtras('beleg'), hasLength(1));
    await SupabaseService.wiederherstellen((await SupabaseService.getPapierkorb()).single);
    expect((await SupabaseService.getFinanzen()).single.id, f.id);
    await SupabaseService.deleteFinanz(f.id);
    expect(await SupabaseService.getPapierkorb(jetzt: DateTime.now().add(const Duration(days: 31))), isEmpty);
    expect(await SupabaseService.getExtras('beleg'), isEmpty);
  });

  test('Kunden aus CSV: Spalten erkannt, Vorhandene übersprungen', () {
    final e = kundenAusCsv('\uFEFFVorname;Nachname;E-Mail;PLZ;Ort\r\nKim;Sommer;kim@x.de;10115;Berlin\r\nAlt;Kunde;alt@x.de;;\r\n;;;;', [Customer(name: 'x', email: 'ALT@x.de')]);
    expect((e.neu.single.name, e.neu.single.plzOrt, e.uebersprungen), ('Kim Sommer', '10115 Berlin', 1));
    expect(() => kundenAusCsv('a,b\n1,2', []), throwsFormatException);
  });

  test('deutsche Zahlen', () => expect((komma(16.25 + 0.001), komma(3, 0)), ('16,3', '3')));

}
