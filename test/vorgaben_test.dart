import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/vorgaben.dart';

class _Speicher implements LocalPersistence {
  String? inhalt;
  @override
  Future<String?> load() async => inhalt;
  @override
  Future<void> save(String json) async => inhalt = json;
}

void main() {
  test('Vorgaben werden gespeichert, wieder geladen und nicht doppelt angelegt', () async {
    LocalDb.instance = LocalDb(_Speicher());
    expect((await Vorgaben.laden()).zahlungsziel, 14);
    await Vorgaben.speichern(Vorgaben.aktuell.mit(zahlungsziel: 30, startseiteAus: {'Ziele'}));
    await Vorgaben.speichern(Vorgaben.aktuell.mit(ustSatz: 7));
    Vorgaben.aktuell = const Vorgaben();
    final v = await Vorgaben.laden();
    expect((v.zahlungsziel, v.ustSatz), (30, 7.0));
    expect(v.startseiteAus, {'Ziele'});
    expect((await LocalDb.instance.zeilen('extras')).where((e) => e['art'] == 'vorgaben'), hasLength(1));
  });
}
