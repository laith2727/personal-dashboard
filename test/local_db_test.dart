import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/models/customer.dart';
import 'package:personal_dashboard/services/local_db.dart';

class _Mem implements LocalPersistence {
  String? data;
  @override
  Future<String?> load() async => data;
  @override
  Future<void> save(String json) async => data = json;
}

void main() {
  test('insert, select, update, delete wie bei Supabase', () async {
    final db = LocalDb(_Mem());
    final neu = await db.from('kunden').insert({'name': 'B', 'user_id': 'u'}).select().single();
    await db.from('kunden').insert({'name': 'A', 'user_id': 'u'});
    expect(neu['id'], isNotEmpty);
    expect(neu['created_at'], isNotNull);

    final liste = await db.from('kunden').select().order('name');
    expect((liste as List).map((e) => e['name']), ['A', 'B']);

    await db.from('kunden').update({'name': 'C'}).eq('id', neu['id']);
    final c = await db.from('kunden').select().eq('id', neu['id']).maybeSingle();
    expect(c['name'], 'C');
    expect(c['updated_at'], isNotNull);

    await db.from('kunden').delete().eq('id', neu['id']);
    expect(await db.from('kunden').select().eq('id', neu['id']).maybeSingle(), null);
    expect((await db.from('kunden').select() as List).length, 1);
  });

  test('upsert über Schlüsselspalten, like, range, single-Fehler', () async {
    final db = LocalDb(_Mem());
    await db.from('p').upsert([
      {'user_id': 'u', 'k': '1', 'v': 1},
      {'user_id': 'u', 'k': '2', 'v': 2},
    ], onConflict: 'user_id,k');
    await db.from('p').upsert({'user_id': 'u', 'k': '1', 'v': 9}, onConflict: 'user_id,k');
    final alle = await db.from('p').select().order('k') as List;
    expect(alle.length, 2);
    expect(alle.first['v'], 9);

    await db.from('d').insert({'nummer': 'R-2026-001'});
    await db.from('d').insert({'nummer': 'A-2026-001'});
    expect((await db.from('d').select().like('nummer', 'R-2026-%') as List).length, 1);

    for (var i = 0; i < 5; i++) {
      await db.from('r').insert({'n': i});
    }
    final seite = await db.from('r').select().order('n', ascending: false).range(1, 2) as List;
    expect(seite.map((e) => e['n']), [3, 2]);

    expect(() async => await db.from('r').select().eq('n', 99).single(), throwsException);
  });

  test('Stand wird gespeichert und wieder geladen; Rückgaben sind Kopien', () async {
    final mem = _Mem();
    final db = LocalDb(mem);
    final row = await db.from('kunden').insert({'name': 'X'}).select().single();
    row['name'] = 'verändert';
    final wieder = LocalDb(mem);
    final liste = await wieder.from('kunden').select() as List;
    expect(liste.single['name'], 'X');
    await wieder.deleteAll();
    expect(await LocalDb(mem).from('kunden').select(), isEmpty);
  });

  test('Modelle laufen durch den lokalen Speicher', () async {
    final db = LocalDb(_Mem());
    final c = Customer(name: 'Muster GmbH', email: 'a@b.de');
    await db.from('kunden').insert({...c.toJson(), 'user_id': 'lokal'});
    final rows = await db.from('kunden').select() as List;
    final back = Customer.fromJson(Map<String, dynamic>.from(rows.single));
    expect(back.name, 'Muster GmbH');
  });

  test('Sicherung aus der Online-Version einlesen', () async {
    final db = LocalDb(_Mem());
    final alt = await db.from('kunden').insert({'name': 'weg'}).select().single();
    await db.from('kunden').delete().eq('id', alt['id']);
    final n = await db.importJson('{"exportiert_am":"x","user_id":"abc",'
        '"kunden":[{"id":"1","user_id":"abc","name":"Online"},{"id":"${alt['id']}","name":"zurück"}],'
        '"profiles":[{"user_id":"abc","vorname":"L"}],"instagram_insights":[{"user_id":"abc"}]}');
    expect(n, 3);
    final k = await db.from('kunden').select().order('name') as List;
    expect(k.map((e) => e['name']), ['Online', 'zurück']);
    expect(k.first['user_id'], 'lokal');
    expect((await db.from('profiles').select().maybeSingle())['vorname'], 'L');
    await expectLater(db.importJson('kein json'), throwsFormatException);
    await expectLater(db.importJson('{"a":1}'), throwsFormatException);
  });

  test('voller Speicher: die neue Zeile bleibt nicht hängen, Weiterarbeiten geht', () async {
    final p = _Voll();
    final db = LocalDb(p);
    await expectLater(Future(() async => await db.from('extras').insert({'art': 'x' * 100})), throwsException);
    await db.from('extras').insert({'art': 'klein'});
    expect((await db.from('extras').select() as List).map((r) => r['art']), ['klein']);
  });

  test('als alt eingelesene Kontodaten verlieren beim Abgleich gegen jede andere Fassung', () async {
    final neu = LocalDb(_Mem()), anderes = LocalDb(_Mem());
    await neu.importJson('{"kunden":[{"id":"k","name":"alt"}]}', alsAlt: true);
    await anderes.importJson('{"kunden":[{"id":"k","name":"neuer"}]}');
    await neu.mergeJson(await anderes.snapshotJson());
    expect((await neu.zeilen('kunden')).single['name'], 'neuer');
  });
}

class _Voll implements LocalPersistence {
  @override
  Future<String?> load() async => null;
  @override
  Future<void> save(String json) async {
    if (json.contains('xxxxxxxxxx')) throw Exception('voll');
  }
}
