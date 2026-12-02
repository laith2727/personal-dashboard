import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/services/local_db.dart';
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
}
