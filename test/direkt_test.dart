import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:personal_dashboard/services/direkt.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/supabase_service.dart';

class _Mem implements LocalPersistence {
  String? data;
  @override
  Future<String?> load() async => data;
  @override
  Future<void> save(String json) async => data = json;
}

http.Response _json(Object o, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(o)), status);

void main() {
  test('KI: Anfrage mit Schlüssel, Antwort mit Umlauten; ohne Schlüssel verständliche Meldung', () async {
    final c = MockClient((r) async {
      expect(r.headers['Authorization'], 'Bearer abc');
      expect(jsonDecode(r.body)['messages'].last['content'], 'Hallo');
      return _json({'choices': [{'message': {'content': 'Grüße'}}]});
    });
    expect(await Direkt.ki('abc', 'Hallo', null, [], client: c), 'Grüße');
    await expectLater(Direkt.ki('', 'x', null, [], client: c), throwsException);
    await expectLater(Direkt.ki('abc', 'x', null, [], client: MockClient((_) async => _json({}, 401))), throwsException);
  });

  test('KI: ist das Modell weg, wird eines aus der Liste genommen', () async {
    final versucht = <String>[];
    final c = MockClient((r) async {
      if (r.url.path.endsWith('/models')) {
        return _json({'data': [{'id': 'whisper-large'}, {'id': 'gemma-x'}, {'id': 'llama-4-70b'}]});
      }
      final m = jsonDecode(r.body)['model'] as String;
      versucht.add(m);
      return m == 'llama-4-70b'
          ? _json({'choices': [{'message': {'content': 'ok'}}]})
          : _json({'error': {'message': 'The model `$m` does not exist or you do not have access to it.'}}, 404);
    });
    expect(await Direkt.ki('abc', 'hi', null, [], client: c), 'ok');
    expect(versucht.last, 'llama-4-70b');
  });

  test('Instagram: holen und lokal speichern, zweimal ohne Doppelte', () async {
    final c = MockClient((r) async {
      final p = r.url.path;
      if (p.endsWith('/me')) return _json({'username': 'studio', 'followers_count': 500});
      if (p.endsWith('/me/media')) {
        return _json({'data': [{'id': '1', 'media_type': 'IMAGE', 'caption': 'Hallo #foto', 'timestamp': '2026-12-01T10:00:00+0000', 'like_count': 7}]});
      }
      if (p.endsWith('/1/insights')) {
        return _json({'data': [{'name': 'reach', 'values': [{'value': 100}]}, {'name': 'likes', 'values': [{'value': 8}]}]});
      }
      if (p.endsWith('/me/insights') && r.url.queryParameters['metric'] == 'reach') {
        return _json({'data': [{'values': [{'end_time': '2026-12-01T08:00:00+0000', 'value': 40}]}]});
      }
      return _json({'error': {'message': 'zu wenige Follower'}}, 400);
    });
    final s = await Direkt.instagram('tok', client: c);
    expect((s.konto, s.follower, s.beitraege.single.reach, s.beitraege.single.likes), ('studio', 500, 100, 8));
    expect(s.beitraege.single.hashtags, ['#foto']);
    expect(s.publikum, isEmpty);

    LocalDb.instance = LocalDb(_Mem());
    await SupabaseService.speichereInstagram(s);
    await SupabaseService.speichereInstagram(s);
    expect((await SupabaseService.getSocialPosts()).length, 1);
    expect((await SupabaseService.getSocialTage()).length, s.tage.length);
    expect((await SupabaseService.getInsights())!.followerCount, 500);
  });
}
