import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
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
  test('Browser-Anmeldung zählt als verbunden; ihre Zugänge wandern nicht mit', () async {
    Zugang.speicher = _Speicher();
    final z = Zugang({'google_token': 'browser', 'google_web_token': 't', 'google_web_bis': '2026-12-02T18:00:00.000', 'google_appdata': '1'});
    expect((z.googleAppDaten, z.googleWebBis?.hour), (true, 18));
  });

  test('Google-Datei: Zugang wird gelesen, fehlende Adressen werden genannt', () {
    const web = 'https://x.example';
    String datei(String art, Map<String, Object> mehr) => jsonEncode({
          art: {'client_id': '1-a.apps.googleusercontent.com', 'client_secret': 's', ...mehr}
        });
    final ganz = GoogleDirekt.liesDatei(
        datei('web', {
          'redirect_uris': [GoogleDirekt.weiterleitungApp, '$web/oauth/token.html'],
          'javascript_origins': [web]
        }),
        web);
    expect((ganz.id.startsWith('1-a'), ganz.geheimnis), (true, 's'));
    expect(ganz.hinweise, isEmpty);
    expect(GoogleDirekt.liesDatei(datei('web', {}), web).hinweise, hasLength(3));
    expect(GoogleDirekt.liesDatei(datei('installed', {}), web).hinweise.single, contains('Desktop-App'));
    for (final falsch in ['kein json', '[]', '{"web":{"client_id":"x"}}']) {
      expect(() => GoogleDirekt.liesDatei(falsch, web), throwsFormatException);
    }
  });

  test('neuer Zugang ersetzt den alten samt früherem Browser-Zugang', () async {
    Zugang.speicher = _Speicher();
    await Zugang.speichern(Zugang({'google_id': 'alt', 'google_web_id': 'w'}));
    await GoogleDirekt.setzeZugang('neu', 'g');
    final z = await Zugang.laden();
    expect((z.googleId, z.googleGeheimnis, z.googleWebId), ('neu', 'g', ''));
  });

  test('Netzfehler nach der Anmeldung: erneut versuchen, am Ende verständlich melden', () async {
    var n = 0;
    Future<String> wackelig() async => ++n < 3 ? throw http.ClientException('Failed host lookup') : 'ok';
    expect(await GoogleDirekt.mitGeduld(wackelig, pause: Duration.zero), 'ok');
    await expectLater(
        GoogleDirekt.mitGeduld<void>(() async => throw http.ClientException('x'), frist: Duration.zero, pause: Duration.zero),
        throwsA(predicate((e) => '$e'.contains('Keine Verbindung zu Google'))));
    expect(GoogleDirekt.fehlertext(Exception('anderes')), 'anderes');
  });
}
