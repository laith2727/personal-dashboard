import 'package:flutter_test/flutter_test.dart';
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
}
