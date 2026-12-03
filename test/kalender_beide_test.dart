import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:personal_dashboard/services/apple_kalender.dart';
import 'package:personal_dashboard/services/google_direkt.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/zugang.dart';

class _Speicher implements LocalPersistence {
  String? inhalt;
  @override
  Future<String?> load() async => inhalt;
  @override
  Future<void> save(String json) async => inhalt = json;
}

void main() {
  test('Apple und Google zusammen: jeder Termin landet in beiden, ein zweiter Lauf ändert nichts', () async {
    LocalDb.instance = LocalDb(_Speicher());
    Zugang.speicher = _Speicher();
    await Zugang.speichern(Zugang({
      'apple_id': 'a@b.de', 'apple_passwort': 'x', 'apple_kalender': 'https://cal.example/k/',
      'google_id': 'id', 'google_geheimnis': 'g', 'google_token': 't',
    }));
    final morgen = DateTime.now().toUtc().add(const Duration(days: 1));
    final zeit = '${morgen.toIso8601String().replaceAll(RegExp(r'[-:]'), '').split('.').first}Z';
    await LocalDb.instance.from('kalender').insert(
        {'typ': 'event', 'titel': 'Aus der App', 'datum_zeit': morgen.toIso8601String(), 'erledigt': false, 'ganztaegig': false});

    final apple = <String, (String, String)>{
      '/k/a.ics': ('"a"', 'BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nUID:a\r\nDTSTART:$zeit\r\nSUMMARY:Aus Apple\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n'),
    };
    var etag = 0;
    final appleServer = MockClient((r) async {
      if (r.method == 'PUT') {
        apple[r.url.path] = ('"${++etag}"', r.body);
        return http.Response('', 201, headers: {'etag': '"$etag"'});
      }
      return http.Response.bytes(
          utf8.encode('<d:multistatus xmlns:d="DAV:" xmlns:c="urn:ietf:params:xml:ns:caldav">${apple.entries.map((e) => '<d:response><d:href>${e.key}</d:href><d:getetag>${e.value.$1}</d:getetag><c:calendar-data>${const HtmlEscape().convert(e.value.$2)}</c:calendar-data></d:response>').join()}</d:multistatus>'),
          207);
    });

    final google = <String, Map>{
      'g1': {'id': 'g1', 'updated': '1', 'summary': 'Aus Google', 'start': {'dateTime': morgen.toIso8601String()}, 'end': {'dateTime': morgen.add(const Duration(hours: 1)).toIso8601String()}},
    };
    var nr = 1;
    final googleServer = MockClient((r) async {
      http.Response ok(Object j) => http.Response.bytes(utf8.encode(jsonEncode(j)), 200);
      if (r.url.host == 'oauth2.googleapis.com') return ok({'access_token': 'z'});
      if (r.method == 'GET') return ok({'items': google.values.toList()});
      final id = r.method == 'POST' ? 'g${++nr}' : r.url.pathSegments.last;
      return ok(google[id] = {...?google[id], ...jsonDecode(r.body) as Map, 'id': id, 'updated': '${++nr}'});
    });

    Future<List<Map<String, int>>> runde() async => [
          await GoogleDirekt.abgleichen(client: googleServer),
          await AppleKalender(client: appleServer).abgleichen(),
        ];
    await runde();
    await runde(); // Termine aus Apple gehen im zweiten Lauf zu Google
    final dritte = await runde();
    expect(dritte.map((e) => (e['pushed'], e['pulled'], e['deleted'])), everyElement((0, 0, 0)));
    const alle = ['Aus Apple', 'Aus Google', 'Aus der App'];
    expect([for (final r in await LocalDb.instance.zeilen('kalender')) r['titel']]..sort(), alle);
    expect([for (final e in google.values) e['summary']]..sort(), alle);
    expect([for (final e in apple.values) AppleKalender.termine(e.$2, istAufgabe: false).single['titel']]..sort(), alle);
  });
}
