import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/services/abgleich.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/sync_transport.dart';
import 'package:personal_dashboard/services/zugang.dart';
import 'package:personal_dashboard/services/zugang_uebertragung.dart';

class _Speicher implements LocalPersistence {
  String? inhalt;
  @override
  Future<String?> load() async => inhalt;
  @override
  Future<void> save(String json) async => inhalt = json;
}

void main() {
  test('Schlüssel liegen nur verschlüsselt in den Daten und kommen mit Passphrase zurück', () async {
    final speicher = _Speicher();
    LocalDb.instance = LocalDb(speicher);
    Zugang.speicher = _Speicher();
    await Zugang.speichern(Zugang({'groq': 'geheim-123', 'google_token': 'nur-hier'}));
    await zugaengeAblegen('passphrase!');
    expect(speicher.inhalt, isNot(contains('geheim-123')));
    Zugang.speicher = _Speicher(); // anderes Gerät
    await expectLater(zugaengeHolen('falsch-falsch'), throwsFormatException);
    await zugaengeHolen('passphrase!');
    final z = await Zugang.laden();
    expect((z.groq, z.googleToken), ('geheim-123', ''));
  });

  test('Abgleich nimmt Schlüssel mit, auch Änderungen und Entfernen; unerlaubt bleiben sie hier', () async {
    final ort = _Ort();
    final a = (LocalDb(_Speicher()), _Speicher()), b = (LocalDb(_Speicher()), _Speicher());
    Future<Zugang> lauf((LocalDb, _Speicher) g, [Map<String, String> aendern = const {}, bool erlaubt = true]) async {
      Zugang.speicher = g.$2;
      if (aendern.isNotEmpty) await Zugang.speichern((await Zugang.laden()).mit(aendern));
      await mitZugaengen(g.$1, () => abgleichen(g.$1, ort, null), erlaubt: erlaubt);
      return Zugang.laden();
    }

    await lauf(a, {'groq': 'eins', 'google_token': 'nur-a'});
    var z = await lauf(b, {'google_token': 'nur-b'});
    expect((z.groq, z.googleToken), ('eins', 'nur-b'));
    await lauf(b, {'groq': 'zwei'});
    expect((await lauf(a)).groq, 'zwei');
    await lauf(a, {'groq': ''});
    expect((await lauf(b)).groq, '');
    expect(ort.inhalt, isNot(contains('nur-')));
    expect(await a.$1.exportJson(), isNot(contains('_zugang')));
    await lauf(a, {'groq': 'drei'}, false);
    expect(ort.inhalt, isNot(contains('drei')));
  });
}

class _Ort implements SyncTransport {
  String? inhalt;
  @override
  Future<String?> download() async => inhalt;
  @override
  Future<bool> upload(String json) async {
    inhalt = json;
    return true;
  }
}
