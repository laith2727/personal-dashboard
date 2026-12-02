import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:personal_dashboard/services/abgleich.dart';
import 'package:personal_dashboard/services/google_abgleich.dart';
import 'package:personal_dashboard/services/local_db.dart';

class _Speicher implements LocalPersistence {
  String? inhalt;
  @override
  Future<String?> load() async => inhalt;
  @override
  Future<void> save(String json) async => inhalt = json;
}

void main() {
  String? datei;
  var version = 0;
  var angelegt = 0;
  final drive = MockClient((r) async {
    if (r.url.path.startsWith('/upload/')) {
      if (r.method == 'POST') {
        angelegt++;
        expect(r.body, contains('appDataFolder'));
        datei = r.body.split('\r\n\r\n')[2].split('\r\n--pd-abgleich--').first;
      } else {
        datei = r.body;
      }
      version++;
      return http.Response('{}', 200);
    }
    if (r.url.queryParameters['alt'] == 'media') return http.Response.bytes(utf8.encode(datei!), 200);
    expect(r.url.queryParameters['spaces'], 'appDataFolder');
    return http.Response(
        jsonEncode({
          'files': [if (datei != null) {'id': 'f1', 'version': '$version'}]
        }),
        200);
  });
  GoogleDriveAbgleich transport() => GoogleDriveAbgleich(client: drive, anmeldung: (_) async => {});

  test('zwei Geräte gleichen sich über den App-Bereich in Drive ab', () async {
    final a = LocalDb(_Speicher()), b = LocalDb(_Speicher());
    await a.from('kunden').insert({'name': 'Müller'});
    await abgleichen(a, transport(), null);
    await abgleichen(b, transport(), null);
    expect((await b.zeilen('kunden')).single['name'], 'Müller');
    expect(angelegt, 1);
  });

  test('hat inzwischen ein anderes Gerät geschrieben, wird nicht überschrieben', () async {
    final t = transport();
    await t.download();
    version++;
    expect(await t.upload('{}'), isFalse);
  });
}
