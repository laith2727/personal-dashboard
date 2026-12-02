import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:personal_dashboard/services/hochladen.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/zugang.dart';
import 'package:share_plus/share_plus.dart' show XFile;

class _Speicher implements LocalPersistence {
  String? inhalt;
  @override
  Future<String?> load() async => inhalt;
  @override
  Future<void> save(String json) async => inhalt = json;
}

void main() {
  test('TikTok-Stücke: klein in einem, groß in 10-MB-Stücken mit Rest im letzten', () {
    const mb = 1024 * 1024;
    expect(Hochladen.stuecke(3 * mb), (3 * mb, 1));
    expect(Hochladen.stuecke(105 * mb), (10 * mb, 10));
  });

  test('Instagram: Reel anlegen, hochladen, warten, veröffentlichen', () async {
    Zugang.speicher = _Speicher();
    await Zugang.speichern(Zugang({'instagram': 'tok'}));
    final schritte = <String>[];
    var abfragen = 0;
    final c = MockClient((r) async {
      schritte.add('${r.method} ${r.url.host}${r.url.path}');
      if (r.url.host == 'rupload.facebook.com') {
        expect((r.headers['file_size'], r.body), ('5', 'video'));
        return http.Response('{"success":true}', 200);
      }
      if (r.url.path.endsWith('/me')) return http.Response('{"user_id":"42"}', 200);
      if (r.url.path.endsWith('/42/media')) return http.Response('{"id":"c1"}', 200);
      if (r.url.path.endsWith('/c1')) {
        return http.Response(jsonEncode({'status_code': ++abfragen < 2 ? 'IN_PROGRESS' : 'FINISHED'}), 200);
      }
      if (r.url.path.endsWith('/media_publish')) return http.Response('{"id":"m1"}', 200);
      return http.Response('{"permalink":"https://instagram.com/reel/x"}', 200);
    });
    final r = await Hochladen(client: c, warten: Duration.zero)
        .instagram(XFile.fromData(utf8.encode('video'), name: 'a.mp4'), 'Hallo');
    expect(r.link, 'https://instagram.com/reel/x');
    expect(schritte.where((s) => s.contains('graph.instagram.com') && s.endsWith('/c1')).length, 2);
  });
}
