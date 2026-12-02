import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:personal_dashboard/services/direkt.dart';
import 'package:personal_dashboard/models/social.dart';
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
      if (p.endsWith('/me/insights') && r.url.queryParameters['metric'] == 'views') {
        return _json({'data': [{'name': 'views', 'total_value': {'value': 900}}]});
      }
      if (p.endsWith('/me/stories')) {
        return _json({'data': [{'id': '2', 'media_type': 'IMAGE', 'timestamp': '2026-12-02T10:00:00+0000'}]});
      }
      return _json({'error': {'message': 'zu wenige Follower'}}, 400);
    });
    final s = await Direkt.instagram('tok', client: c);
    expect((s.konto, s.follower, s.beitraege.first.reach, s.beitraege.first.likes), ('studio', 500, 100, 8));
    expect(s.beitraege.last.typ, 'story');
    expect(s.monat, {'views': 900});
    expect(s.beitraege.first.hashtags, ['#foto']);
    expect(s.publikum, isEmpty);

    LocalDb.instance = LocalDb(_Mem());
    await SupabaseService.speichereInstagram(s);
    await SupabaseService.speichereInstagram(s);
    expect((await SupabaseService.getSocialPosts()).length, 2);
    expect((await SupabaseService.getSocialTage()).length, s.tage.length);
    final i = (await SupabaseService.getInsights())!;
    expect((i.followerCount, (i.reachImpressions['monat'] as Map)['views']), (500, 900));
  });

  test('Instagram: fehlt beim nächsten Abruf eine Kennzahl, bleibt der alte Wert', () async {
    LocalDb.instance = LocalDb(_Mem());
    InstagramStand stand(int? reach) => InstagramStand(konto: 'a', follower: 1, tage: [], publikum: [], beitraege: [
          SocialPost(plattform: 'instagram', externeId: '1', veroeffentlichtAm: DateTime(2026), reach: reach, likes: 3)
        ]);
    await SupabaseService.speichereInstagram(stand(100));
    await SupabaseService.speichereInstagram(stand(null));
    expect((await SupabaseService.getSocialPosts()).single.reach, 100);
  });
}
