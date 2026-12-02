import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:personal_dashboard/services/google_drive.dart';
import 'package:personal_dashboard/services/zugang.dart';

http.Response _j(Object o, [int status = 200, Map<String, String> kopf = const {}]) => http.Response(jsonEncode(o), status, headers: kopf);

void main() {
  test('Drive: Ordner, Hochladen als Strom, Link erst nach der Freigabe, Sperren', () async {
    var anmeldungen = 0;
    final aufrufe = <String>[];
    final c = MockClient((r) async {
      aufrufe.add('${r.method} ${r.url.path}');
      if (r.method == 'GET' && r.url.path == '/drive/v3/files') return _j({'files': []});
      if (r.method == 'POST' && r.url.path == '/drive/v3/files') return _j({'id': jsonDecode(r.body)['parents'] == null ? 'oben' : 'galerie'});
      if (r.url.path == '/upload/drive/v3/files') {
        expect(r.headers['X-Upload-Content-Length'], '4');
        expect(jsonDecode(r.body), {'name': 'a.jpg', 'parents': ['galerie']});
        return _j({}, 200, {'location': 'https://www.googleapis.com/upload/session/1'});
      }
      if (r.method == 'PUT') {
        expect((r.body, r.headers['Content-Type']), ('bild', 'image/jpeg'));
        return _j({'id': 'datei'});
      }
      if (r.url.path.endsWith('/permissions')) {
        expect(jsonDecode(r.body), {'role': 'reader', 'type': 'anyone'});
        return _j({});
      }
      if (r.method == 'DELETE') return http.Response('', 204);
      return _j({'webViewLink': 'https://drive.google.com/x'});
    });
    final d = GoogleDrive(client: c, anmeldung: (_) async {
      anmeldungen++;
      return {'Authorization': 'Bearer t'};
    });
    final ordner = await d.galerieOrdner('Feier', DateTime(2026, 12, 2));
    await d.lade(ordner, 'a.jpg', Stream.value(utf8.encode('bild')), 4);
    expect(await d.teile(ordner), ('https://drive.google.com/x', 'drive:galerie'));
    await d.sperre('drive:galerie');
    expect(aufrufe.last, 'DELETE /drive/v3/files/galerie/permissions/anyoneWithLink');
    expect(anmeldungen, 1);
    await expectLater(d.teile(ordner, passwort: 'x'), throwsException);
  });

  test('Drive: fremde Upload-Adresse wird abgelehnt, fehlendes Recht verständlich', () async {
    Future<Map<String, String>> kopf(http.Client _) async => {};
    final fremd = GoogleDrive(client: MockClient((_) async => _j({}, 200, {'location': 'https://boese.example/x'})), anmeldung: kopf);
    await expectLater(fremd.lade('o', 'a.jpg', const Stream.empty(), 0), throwsException);
    final ohne = GoogleDrive(client: MockClient((_) async => _j({'error': {'message': 'Request had insufficient authentication scopes.'}}, 403)), anmeldung: kopf);
    await expectLater(ohne.galerieOrdner('x', DateTime(2026)), throwsA(predicate((e) => '$e'.contains('Haken für Drive'))));
  });

  test('Drive gilt nur mit Anmeldung und erteiltem Recht', () {
    expect(Zugang({'google_drive': '1'}).googleDrive, isFalse);
    expect(Zugang({'google_token': 't'}).googleDrive, isFalse);
    expect(Zugang({'google_token': 't', 'google_drive': '1'}).googleDrive, isTrue);
  });
}
