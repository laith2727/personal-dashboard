import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/models/dokument.dart';
import 'package:personal_dashboard/models/zeit.dart';
import 'package:personal_dashboard/services/abrechnung.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/supabase_service.dart';

class _Mem implements LocalPersistence {
  String? data;
  @override
  Future<String?> load() async => data;
  @override
  Future<void> save(String json) async => data = json;
}

Zeit _z(int minuten, {double? satz = 80, String? text, String? abg}) =>
    Zeit(start: DateTime(2026, 1, 1, 8), ende: DateTime(2026, 1, 1, 8).add(Duration(minutes: minuten)), stundensatz: satz, beschreibung: text, abgerechnet: abg);

void main() {
  test('Positionen aus Zeiten: gruppiert, ohne Satz und schon Berechnetes bleibt außen vor', () {
    final p = positionenAusZeiten([_z(60, text: 'Schnitt'), _z(30, text: 'Schnitt'), _z(20), _z(60, satz: null), _z(60, abg: 'R-1')]);
    expect(p.map((x) => (x.beschreibung, x.menge, x.einzelpreis)), [('Schnitt (Stunden)', 1.5, 80.0), ('Arbeitszeit (Stunden)', 0.33, 80.0)]);
  });

  test('Rechnung löschen gibt die Zeiten wieder frei; Extras anlegen, ändern, löschen', () async {
    LocalDb.instance = LocalDb(_Mem());
    await SupabaseService.saveZeit(_z(60, abg: 'R-9'));
    await SupabaseService.saveDokument(Dokument(typ: 'rechnung', nummer: 'R-9', datum: DateTime(2026)));
    await SupabaseService.deleteDokument((await SupabaseService.getDokumente()).single.id);
    expect((await SupabaseService.getZeiten()).single.abgerechnet, isNull);

    await SupabaseService.saveExtra('beleg', {'name': 'a'}, bezug: 'f1');
    final e = (await SupabaseService.getExtras('beleg', bezug: 'f1')).single;
    await SupabaseService.saveExtra('beleg', {'name': 'b'}, id: e.id, bezug: 'f1');
    expect((await SupabaseService.getExtras('beleg')).single.text('name'), 'b');
    await SupabaseService.deleteExtra(e.id);
    expect(await SupabaseService.getExtras('beleg'), isEmpty);
  });
}
