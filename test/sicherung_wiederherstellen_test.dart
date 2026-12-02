import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/services/abgleich.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/sicherung.dart';
import 'package:personal_dashboard/services/zugang.dart';

class _Mem implements LocalPersistence {
  String? data;
  @override
  Future<String?> load() async => data;
  @override
  Future<void> save(String json) async => data = json;
}

void _neuInstalliert() {
  LocalDb.instance = LocalDb(_Mem());
  Zugang.speicher = _Mem();
}

void main() {
  setUp(() async {
    _neuInstalliert();
    await LocalDb.instance.from('kunden').insert({'name': 'Nordlicht'});
    await Zugang.speichern(Zugang({'groq': 'gsk-geheim', 'google_token': 'dauer'}));
  });

  test('verschlüsselt: nach Neuinstallation sind Daten und Zugänge zurück', () async {
    final datei = await Sicherung.erstellen('lange-passphrase', abgleich: const AbgleichEinstellung(art: 'ordner', ordner: '/x'));
    expect(datei, isNot(contains('gsk-geheim')));
    expect(datei, isNot(contains('Nordlicht')));
    _neuInstalliert();
    await expectLater(Sicherung.einlesen(datei, 'falsche-passphrase'), throwsFormatException);
    expect((await Zugang.laden()).groq, '');
    final r = await Sicherung.einlesen(datei, 'lange-passphrase');
    expect((r.eintraege, r.abgleich!.ordner), (1, '/x'));
    expect((await Zugang.laden()).groq, 'gsk-geheim');
    expect((await Zugang.laden()).googleToken, 'dauer');
  });

  test('ohne Passphrase stehen keine Schlüssel in der Datei', () async {
    final datei = await Sicherung.erstellen('');
    expect(datei, contains('Nordlicht'));
    expect(datei, isNot(contains('gsk-geheim')));
    expect(datei, isNot(contains('dauer')));
    _neuInstalliert();
    expect((await Sicherung.einlesen(datei)).eintraege, 1);
  });

  test('zu kurze Passphrase wird abgelehnt', () async {
    await expectLater(Sicherung.erstellen('kurz'), throwsFormatException);
  });
}
