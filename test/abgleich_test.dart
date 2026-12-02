import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/services/abgleich.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/sync_crypto.dart';
import 'package:personal_dashboard/services/sync_transport.dart';

class _Mem implements LocalPersistence {
  String? data;
  @override
  Future<String?> load() async => data;
  @override
  Future<void> save(String json) async => data = json;
}

class _Ablage implements SyncTransport {
  String? inhalt;
  int uploads = 0;
  @override
  Future<String?> download() async => inhalt;
  @override
  Future<bool> upload(String i) async {
    inhalt = i;
    uploads++;
    return true;
  }
}

Future<List<String>> _namen(LocalDb db) async =>
    [for (final r in await db.from('kunden').select().order('name') as List) r['name'] as String];

void main() {
  test('zwei Geräte: Anlegen, Ändern und Löschen kommen beim anderen an', () async {
    final a = LocalDb(_Mem()), b = LocalDb(_Mem());
    final ablage = _Ablage();
    final anna = await a.from('kunden').insert({'name': 'Anna'}).select().single();
    await b.from('kunden').insert({'name': 'Bert'});
    await abgleichen(a, ablage, null);
    await abgleichen(b, ablage, null);
    await abgleichen(a, ablage, null);
    expect(await _namen(a), ['Anna', 'Bert']);
    expect(await _namen(b), ['Anna', 'Bert']);

    await Future<void>.delayed(const Duration(milliseconds: 5));
    await b.from('kunden').update({'name': 'Anne'}).eq('id', anna['id']);
    await abgleichen(b, ablage, null);
    await abgleichen(a, ablage, null);
    expect(await _namen(a), ['Anne', 'Bert']);

    await Future<void>.delayed(const Duration(milliseconds: 5));
    await a.from('kunden').delete().eq('id', anna['id']);
    await abgleichen(a, ablage, null);
    await abgleichen(b, ablage, null);
    expect(await _namen(b), ['Bert']);

    final vorher = ablage.uploads;
    await abgleichen(b, ablage, null);
    expect(ablage.uploads, vorher, reason: 'ohne Änderung wird nicht geschrieben');
  });

  test('verschlüsselt: Klartext nicht lesbar, falsche Passphrase überschreibt nichts', () async {
    final a = LocalDb(_Mem()), b = LocalDb(_Mem());
    final ablage = _Ablage();
    await a.from('kunden').insert({'name': 'Geheimkunde'});
    await abgleichen(a, ablage, SyncCrypto('richtig-lang'));
    expect(ablage.inhalt, isNot(contains('Geheimkunde')));

    final gespeichert = ablage.inhalt;
    await b.from('kunden').insert({'name': 'B'});
    await expectLater(abgleichen(b, ablage, SyncCrypto('falsch-lang')), throwsFormatException);
    await expectLater(abgleichen(b, ablage, null), throwsFormatException);
    expect(ablage.inhalt, gespeichert);

    await abgleichen(b, ablage, SyncCrypto('richtig-lang'));
    expect(await _namen(b), ['B', 'Geheimkunde']);
  });

  test('gleicher Import auf zwei Geräten ergibt einen Eintrag', () async {
    final a = LocalDb(_Mem()), b = LocalDb(_Mem());
    final ablage = _Ablage();
    for (final db in [a, b]) {
      await db.from('social_posts').upsert({'user_id': 'lokal', 'externe_id': 'x'}, onConflict: 'user_id,externe_id');
    }
    await abgleichen(a, ablage, null);
    await abgleichen(b, ablage, null);
    expect((await b.from('social_posts').select() as List).length, 1);
  });

  test('Einstellung wird geprüft', () {
    expect(const AbgleichEinstellung(art: 'webdav', url: 'http://x', benutzer: 'a', passwort: 'b').problem, isNotNull);
    expect(const AbgleichEinstellung(art: 'ordner').problem, isNotNull);
    expect(const AbgleichEinstellung(art: 'ordner', ordner: '/tmp', passphrase: 'kurz').problem, isNotNull);
    expect(const AbgleichEinstellung().problem, null);
  });

  test('Alles löschen: nur dieses Gerät oder überall', () async {
    final a = LocalDb(_Mem()), b = LocalDb(_Mem());
    final ablage = _Ablage();
    await a.from('kunden').insert({'name': 'A'});
    await abgleichen(a, ablage, null);
    await abgleichen(b, ablage, null);

    await allesLoeschen(a);
    expect(await _namen(a), isEmpty);
    await abgleichen(b, ablage, null);
    expect(await _namen(b), ['A'], reason: 'nur dieses Gerät: andere behalten ihre Daten');

    await abgleichen(a, ablage, null);
    await b.from('kunden').insert({'name': 'B'});
    await abgleichen(b, ablage, null);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await allesLoeschen(a, ueberall: ablage);
    await abgleichen(b, ablage, null);
    expect(await _namen(b), isEmpty);
    expect(ablage.inhalt, isNot(contains('"name"')));
  });
}
