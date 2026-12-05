import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:personal_dashboard/services/kurzlink.dart';

void main() {
  test('Kürzen schickt den ganzen Link samt Anhang und nimmt nur Adressen des Dienstes an', () async {
    const lang = 'https://s.de/galerie.html#o=abc&k=key&t=A+%26+B';
    final c = MockClient((r) async {
      expect(r.url.queryParameters['url'], lang);
      return http.Response('https://tinyurl.com/abc123\n', 200);
    });
    expect(await kuerzeLink(lang, client: c), 'https://tinyurl.com/abc123');
    for (final antwort in [http.Response('Error', 200), http.Response('https://boese.example/x', 200), http.Response('https://tinyurl.com/x', 500)]) {
      await expectLater(kuerzeLink(lang, client: MockClient((_) async => antwort)), throwsException);
    }
  });
}
