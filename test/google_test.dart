import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:personal_dashboard/models/calendar.dart';
import 'package:personal_dashboard/services/google_direkt.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/supabase_service.dart';
import 'package:personal_dashboard/services/zugang.dart';

class _Mem implements LocalPersistence {
  String? data;
  @override
  Future<String?> load() async => data;
  @override
  Future<void> save(String json) async => data = json;
}

http.Response _json(Object o, [int status = 200]) => http.Response.bytes(utf8.encode(jsonEncode(o)), status);

void main() {
  setUp(() async {
    LocalDb.instance = LocalDb(_Mem());
    Zugang.speicher = _Mem();
    await Zugang.speichern(Zugang({'google_id': 'i', 'google_geheimnis': 'g', 'google_token': 't'}));
  });

  test('Abgleich: anlegen, nur bei Änderung senden, Google-Termine holen, ohne Doppelte', () async {
    final google = <String, Map<String, dynamic>>{};
    var gesendet = 0, version = 0;
    final c = MockClient((r) async {
      if (r.url.host == 'oauth2.googleapis.com') return _json({'access_token': 'a'});
      if (r.method == 'POST' || r.method == 'PATCH') {
        gesendet++;
        final id = r.method == 'POST' ? 'g${google.length + 1}' : r.url.pathSegments.last;
        google[id] = {...jsonDecode(r.body) as Map<String, dynamic>, 'id': id, 'updated': 'v${++version}'};
        return _json(google[id]!);
      }
      return _json({'items': google.values.toList()});
    });
    await SupabaseService.saveCalendarItem(CalendarItem(typ: 'task', titel: 'Schnitt', datumZeit: DateTime(2026, 12, 3, 10)));
    google['x'] = {'id': 'x', 'updated': 'v0', 'summary': 'Von Google', 'start': {'date': '2026-12-05'}, 'end': {'date': '2026-12-06'}};

    var r = await GoogleDirekt.abgleichen(client: c);
    expect((r['pushed'], r['pulled']), (1, 1));
    expect(google['g2']!['summary'], '☐ Schnitt');
    r = await GoogleDirekt.abgleichen(client: c);
    expect((r['pushed'], r['pulled'], gesendet), (0, 0, 1));

    var items = await SupabaseService.getCalendarItems();
    expect(items.length, 2);
    final g = items.firstWhere((i) => i.titel == 'Von Google');
    expect((g.ganztaegig, g.datumZeit, g.ende), (true, DateTime(2026, 12, 5), DateTime(2026, 12, 5)));

    await SupabaseService.saveCalendarItem(items.firstWhere((i) => i.titel == 'Schnitt').copyWith(erledigt: true));
    r = await GoogleDirekt.abgleichen(client: c);
    expect(r['pushed'], 1);
    expect(google['g2']!['summary'], '✓ Schnitt');

    google['g2'] = {...google['g2']!, 'status': 'cancelled'};
    r = await GoogleDirekt.abgleichen(client: c);
    expect(r['deleted'], 1);
    items = await SupabaseService.getCalendarItems();
    expect(items.map((i) => i.titel), ['Von Google']);
  });

  test('Gmail: keine zusätzlichen Kopfzeilen durch Zeilenumbrüche', () async {
    final m = GoogleDirekt.mail('a@b.de\r\nBcc: x@y.de', 'Hallo\nBcc: z@y.de', 'Text');
    expect(RegExp(r'^Bcc:', multiLine: true).hasMatch(m), false);
    await expectLater(GoogleDirekt.senden('kaputt', 'x', 'y'), throwsException);
  });

  test('abgelaufene Anmeldung trennt und meldet es', () async {
    final c = MockClient((_) async => _json({'error': 'invalid_grant'}, 400));
    await expectLater(GoogleDirekt.abgleichen(client: c), throwsException);
    expect((await Zugang.laden()).googleToken, '');
  });
}
