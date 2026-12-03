import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:personal_dashboard/models/customer.dart';
import 'package:personal_dashboard/models/extra.dart';
import 'package:personal_dashboard/services/galerie.dart';
import 'package:personal_dashboard/services/google_drive.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/supabase_service.dart';
import 'package:personal_dashboard/services/nextcloud.dart';

void main() {
  test('Nextcloud: Ordner, Hochladen, Freigabe mit Passwort und Ablauf', () async {
    final aufrufe = <String>[];
    final c = MockClient((r) async {
      aufrufe.add('${r.method} ${r.url.path}');
      expect(r.headers['Authorization'], 'Basic ${base64Encode(utf8.encode('anna:app-pw'))}');
      if (r.method == 'MKCOL') return http.Response('', r.url.path.endsWith('Galerien') ? 405 : 201);
      if (r.method == 'PUT') {
        expect(r.body, 'bild');
        return http.Response('', 201);
      }
      expect(r.headers['OCS-APIRequest'], 'true');
      expect(r.bodyFields, containsPair('permissions', '1'));
      expect(r.bodyFields, containsPair('expireDate', '2027-01-31'));
      return http.Response(jsonEncode({'ocs': {'data': {'url': 'https://c.de/s/abc', 'id': 7}}}), 200);
    });
    final n = Nextcloud('c.de/nc/remote.php/dav/', 'anna', 'app-pw', client: c);
    expect(n.basis, 'https://c.de/nc');
    final ordner = await n.galerieOrdner('Hochzeit A/B', DateTime.fromMillisecondsSinceEpoch(5000));
    expect(ordner, 'Hochzeit A B 5');
    await n.lade(ordner, '../x.jpg', Stream.value(utf8.encode('bild')), 4);
    expect(await n.teile(ordner, passwort: 'geheim', ablauf: DateTime(2027, 1, 31)), ('https://c.de/s/abc', '7'));
    expect(aufrufe[2], 'PUT /nc/remote.php/dav/files/anna/Galerien/Hochzeit%20A%20B%205/%20x.jpg');
  });

  test('Nextcloud: ohne https und bei falschem Passwort verständliche Fehler', () async {
    expect(() => Nextcloud('http://c.de', 'a', 'b'), throwsException);
    final n = Nextcloud('https://c.de', 'a', 'b', client: MockClient((_) async => http.Response('', 401)));
    await expectLater(n.teste(), throwsA(predicate((e) => '$e'.contains('abgelehnt'))));
  });

  test('Nachricht an den Kunden', () {
    final g = Extra(art: 'galerie', daten: {'titel': 'Feier', 'link': 'https://c.de/s/1', 'passwort': 'pw', 'ablauf': '2027-01-31'});
    final t = galerieNachricht(g, Customer(name: 'Kim'), 'Max');
    final d = Extra(art: 'galerie', daten: {'titel': 'Kim & Jo', 'link': 'https://drive.google.com/x', 'freigabe': 'drive:abc'});
    expect(galerieLink(d, apiSchluessel: '', seite: 'https://s.de'), 'https://drive.google.com/x');
    final u = Uri.parse(galerieLink(d, apiSchluessel: 'AIza_1', seite: 'https://s.de', absender: 'Max'));
    expect(u.path, '/galerie.html');
    expect(Uri.splitQueryString(u.fragment), {'o': 'abc', 'k': 'AIza_1', 't': 'Kim & Jo', 'v': 'Max'});
    expect(t, allOf(contains('Guten Tag Kim,'), contains('Passwort: pw'), contains('31.01.2027'), endsWith('Max')));
    expect(galerieAbgelaufen(g, DateTime(2027, 1, 31, 23)), isFalse);
    expect(galerieAbgelaufen(g, DateTime(2027, 2, 1)), isTrue);
  });

  test('Neuer Kunde bekommt eine Galerie mit Ordner und Link in Drive', () async {
    LocalDb.instance = LocalDb(_Speicher());
    final id = await SupabaseService.saveCustomer(Customer(name: 'Kim', createdAt: DateTime(2026)));
    expect(id, (await SupabaseService.getCustomers()).single.id);
    final drive = GoogleDrive(
        anmeldung: (_) async => {},
        client: MockClient((r) async => http.Response(
            jsonEncode(r.method == 'GET' && r.url.query.contains('webViewLink') ? {'webViewLink': 'https://drive.google.com/o1'} : {'id': 'o1', 'files': [{'id': 'oben'}]}), 200)));
    await kundenGalerie(Customer(id: id, name: 'Kim', createdAt: DateTime(2026)), drive: drive);
    final g = (await SupabaseService.getExtras('galerie')).single;
    expect((g.text('kunde_id'), g.text('freigabe'), g.text('link')), (id, 'drive:o1', 'https://drive.google.com/o1'));
  });
}

class _Speicher implements LocalPersistence {
  String? inhalt;
  @override
  Future<String?> load() async => inhalt;
  @override
  Future<void> save(String json) async => inhalt = json;
}
