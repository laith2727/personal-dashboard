import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/models/customer.dart';
import 'package:personal_dashboard/models/dokument.dart';
import 'package:personal_dashboard/models/profil.dart';
import 'package:personal_dashboard/services/erechnung.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/serien.dart';
import 'package:personal_dashboard/services/supabase_service.dart';

class _Mem implements LocalPersistence {
  String? data;
  @override
  Future<String?> load() async => data;
  @override
  Future<void> save(String json) async => data = json;
}

void main() {
  final p = Profil(firmenname: 'Studio <A&B>', inhaber: 'Max', adresse: 'Weg 1', plzOrt: '29485 Lemgow', email: 'a@b.de', telefon: '1', iban: 'DE00 1234', steuernummer: '12/3', kleinunternehmer: false);
  final k = Customer(name: 'Kim', adresse: 'Platz 2', plzOrt: '10115 Berlin', email: 'k@x.de');
  final d = Dokument(typ: 'rechnung', nummer: 'R-1', datum: DateTime(2026, 12, 1), ustSatz: 19, positionen: [Position(beschreibung: 'Dreh', menge: 1.5, einzelpreis: 33.33)]);

  test('XRechnung: Summen auf Cent, Sonderzeichen maskiert, Fehlendes wird genannt', () {
    final x = ERechnung.xml(d, p, k);
    expect(x, contains('Studio &lt;A&amp;B&gt;'));
    expect(x, contains('<cbc:TaxExclusiveAmount currencyID="EUR">50.00</cbc:TaxExclusiveAmount>'));
    expect(x, contains('<cbc:PayableAmount currencyID="EUR">59.50</cbc:PayableAmount>'));
    expect(x, contains('<cbc:ID>DE001234</cbc:ID>'));
    expect(ERechnung.fehlend(d, p, Customer(name: 'Kim')), hasLength(2));
    expect(() => ERechnung.xml(d, Profil(), k), throwsException);
    final klein = ERechnung.xml(d, p.copyWith(kleinunternehmer: true), k);
    expect(klein, contains('§ 19 UStG'));
    expect(klein, contains('<cbc:PayableAmount currencyID="EUR">50.00</cbc:PayableAmount>'));
  });

  test('Serie: Monatsende bleibt erhalten, Anlegen rückt weiter', () async {
    expect(naechsterTermin(DateTime(2027, 1, 31), 1, 31), DateTime(2027, 2, 28));
    expect(naechsterTermin(DateTime(2027, 2, 28), 1, 31), DateTime(2027, 3, 31));
    LocalDb.instance = LocalDb(_Mem());
    await Serien.anlegen(d, 1);
    final s = (await SupabaseService.getExtras('serie')).single;
    await Serien.erzeugen(s, 'R');
    expect((await SupabaseService.getDokumente()).single.positionen.single.beschreibung, 'Dreh');
    expect(serienTermin((await SupabaseService.getExtras('serie')).single), DateTime(2027, 2, 1));
  });
}
