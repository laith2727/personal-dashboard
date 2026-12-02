import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:personal_dashboard/models/customer.dart';
import 'package:personal_dashboard/models/equipment.dart';
import 'package:personal_dashboard/models/extra.dart';
import 'package:personal_dashboard/services/ausruestung.dart';
import 'package:personal_dashboard/services/galerie.dart';
import 'package:personal_dashboard/services/nextcloud.dart';
import 'package:personal_dashboard/views/tools/planer_view.dart';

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
    expect(t, allOf(contains('Guten Tag Kim,'), contains('Passwort: pw'), contains('31.01.2027'), endsWith('Max')));
    expect(galerieAbgelaufen(g, DateTime(2027, 1, 31, 23)), isFalse);
    expect(galerieAbgelaufen(g, DateTime(2027, 2, 1)), isTrue);
  });

  test('Planer: Speicher und Akkus wachsen mit dem Auftrag, eigene Geräte werden erkannt', () {
    const a = Auftrag(art: 'hochzeit', foto: true, video: true, stunden: 10, ton: true, drohne: true, mbit: 200);
    final l = packvorschlag(a);
    Posten p(String name) => l.firstWhere((x) => x.name == name);
    expect(p('Kameragehäuse').menge, 2);
    expect(p('Kamera-Akkus').menge, 20);
    expect(speicherbedarf(a).gb, closeTo(2500 * 35 / 1000 + 150 * 60 * 200 / 8 / 1000, 0.1));
    expect(p('Speicherkarte 128 GB').menge, (speicherbedarf(a).gb * 1.3 / 128).ceil());
    expect(l.map((x) => x.gruppe), containsAll(['Drohne', 'Ton']));
    final eigene = [Equipment(name: 'Sigma 24-70 mm'), Equipment(name: 'Alt 70-200', status: 'verkauft')];
    expect(passende(p('Standardzoom 24-70 mm'), eigene).single.name, 'Sigma 24-70 mm');
    expect(passende(p('Telezoom 70-200 mm'), eigene), isEmpty);
    for (final art in auftragsArten.keys) {
      expect(packvorschlag(Auftrag(art: art, video: true)), isNotEmpty, reason: art);
    }
    expect(kiPosten('Text\n+ Ersatzsicherung\n  + **Klammern**\n- nein'), ['Ersatzsicherung', 'Klammern']);
  });

  testWidgets('Planer passt auf ein schmales Handy', (t) async {
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: PlanerView()));
    await t.pump();
    expect(find.text('Ausrüstungsplaner'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
