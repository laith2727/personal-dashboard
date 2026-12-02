import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:personal_dashboard/services/apple_kalender.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/zugang.dart';

class _Speicher implements LocalPersistence {
  String? inhalt;
  @override
  Future<String?> load() async => inhalt;
  @override
  Future<void> save(String json) async => inhalt = json;
}

String _antwort(Map<String, (String, String)> dateien) => '<?xml version="1.0"?><d:multistatus xmlns:d="DAV:" '
    'xmlns:c="urn:ietf:params:xml:ns:caldav">${[
      for (final e in dateien.entries)
        '<d:response><d:href>${e.key}</d:href><d:propstat><d:prop><d:getetag>${e.value.$1}</d:getetag>'
            '<c:calendar-data>${const HtmlEscape().convert(e.value.$2)}</c:calendar-data></d:prop></d:propstat></d:response>'
    ].join()}</d:multistatus>';

void main() {
  test('iCalendar hin und zurück: Umlaute, lange Zeilen, ganztägig, Aufgaben', () {
    final r = {
      'titel': 'Hochzeit Müller; Shooting, Teil 2 mit sehr langem Titel, damit die Zeile umbrochen werden muss',
      'typ': 'task',
      'erledigt': true,
      'datum_zeit': '2026-12-05T00:00:00.000Z',
      'ende': '2026-12-06T00:00:00.000Z',
      'ganztaegig': true,
      'notizen': 'Zeile 1\nZeile 2',
    };
    final ics = AppleKalender.ics(r, 'abc@x');
    expect(ics.split('\r\n').every((z) => utf8.encode(z).length <= 75), isTrue);
    expect(ics, contains('DTEND;VALUE=DATE:20261207'));
    final t = AppleKalender.termine(ics, istAufgabe: true).single;
    expect((t['titel'], t['erledigt'], t['notizen'], t['ganztaegig'], t['ende']),
        (r['titel'], true, 'Zeile 1\nZeile 2', true, '2026-12-06T00:00:00.000Z'));
  });

  test('Abgleich: Neues hochladen, Fremdes holen, im Kalender Gelöschtes entfernen', () async {
    LocalDb.instance = LocalDb(_Speicher());
    Zugang.speicher = _Speicher();
    await Zugang.speichern(
        Zugang({'apple_id': 'a@b.de', 'apple_passwort': 'x', 'apple_kalender': 'https://cal.example/k/'}));
    final morgen = DateTime.now().toUtc().add(const Duration(days: 1));
    await LocalDb.instance.from('kalender').insert({
      'typ': 'event',
      'titel': 'Dreh',
      'datum_zeit': morgen.toIso8601String(),
      'erledigt': false,
      'ganztaegig': false
    });
    final server = <String, (String, String)>{
      '/k/fremd.ics': (
        '"1"',
        'BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nUID:f\r\nDTSTART:${AppleKalenderTest.zeit(morgen)}\r\nSUMMARY:Aus Apple\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n'
      ),
    };
    final c = MockClient((r) async {
      if (r.method == 'PUT') {
        expect(r.headers['If-None-Match'], '*');
        server[r.url.path] = ('"2"', r.body);
        return http.Response('', 201, headers: {'etag': '"2"'});
      }
      expect(r.method, 'REPORT');
      return http.Response(_antwort(server), 207);
    });
    final a = await AppleKalender(client: c).abgleichen();
    expect((a['pushed'], a['pulled']), (1, 1));
    final titel = [for (final r in await LocalDb.instance.zeilen('kalender')) r['titel']]..sort();
    expect(titel, ['Aus Apple', 'Dreh']);
    server.remove('/k/fremd.ics');
    final b = await AppleKalender(client: c).abgleichen();
    expect((b['pushed'], b['pulled'], b['deleted']), (0, 0, 1));
    expect([for (final r in await LocalDb.instance.zeilen('kalender')) r['titel']], ['Dreh']);
  });
}

class AppleKalenderTest {
  static String zeit(DateTime d) => '${d.toIso8601String().replaceAll(RegExp(r'[-:]'), '').split('.').first}Z';
}
