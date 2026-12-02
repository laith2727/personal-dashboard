import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:personal_dashboard/models/dokument.dart';
import 'package:personal_dashboard/models/social.dart';
import 'package:personal_dashboard/services/ki.dart';
import 'package:personal_dashboard/services/ki_kontext.dart';
import 'package:personal_dashboard/services/zugang.dart';

http.Response _json(Object o, [int status = 200]) => http.Response.bytes(utf8.encode(jsonEncode(o)), status);

final _antwort = {
  'choices': [
    {
      'message': {'content': 'Grüße'}
    }
  ]
};

void main() {
  setUpAll(() => initializeDateFormatting('de_DE'));

  test('Groq: Schlüssel und Daten gehen mit, Fehlermeldungen der Sitzung nicht', () async {
    final c = MockClient((r) async {
      expect(r.headers['Authorization'], 'Bearer abc');
      final m = jsonDecode(r.body)['messages'] as List;
      expect(m.first['content'], contains('FOLLOWER 12'));
      expect(m.map((x) => x['content']), isNot(contains('Fehler: kaputt')));
      expect(m.last['content'], 'Hallo');
      return _json(_antwort);
    });
    final verlauf = [
      {'role': 'user', 'content': 'vorher'},
      {'role': 'assistant', 'content': 'Fehler: kaputt'},
    ];
    expect(await Ki.frage(Zugang({'groq': 'abc'}), 'Hallo', 'FOLLOWER 12', verlauf, client: c), 'Grüße');
    await expectLater(Ki.frage(Zugang(), 'x', '', [], client: c), throwsException);
    await expectLater(Ki.frage(Zugang({'groq': 'abc'}), 'x', '', [], client: MockClient((_) async => _json({}, 401))), throwsException);
  });

  test('Groq: ist das Modell weg, wird eines aus der Liste genommen', () async {
    final c = MockClient((r) async {
      if (r.url.path.endsWith('/models')) {
        return _json({
          'data': [
            {'id': 'whisper-large'},
            {'id': 'gemma-x'},
            {'id': 'llama-4-70b'}
          ]
        });
      }
      final m = jsonDecode(r.body)['model'] as String;
      return m == 'llama-4-70b' ? _json(_antwort) : _json({'error': {'message': 'The model `$m` does not exist'}}, 404);
    });
    expect(await Ki.frage(Zugang({'groq': 'abc'}), 'hi', '', [], client: c), 'Grüße');
  });

  test('Claude: eigenes Format, Textblöcke, Ablehnung', () async {
    final z = Zugang({'ki_anbieter': 'anthropic', 'ki_schluessel_anthropic': 'sk-x'});
    final c = MockClient((r) async {
      expect(r.url.toString(), 'https://api.anthropic.com/v1/messages');
      expect(r.headers['x-api-key'], 'sk-x');
      expect(r.headers.containsKey('Authorization'), isFalse);
      final b = jsonDecode(r.body) as Map;
      expect((b['model'], b['fallbacks'], b.containsKey('temperature')), ('claude-opus-5-5', 'default', false));
      expect((b['messages'] as List).single['role'], 'user'); // führende Antwort ohne Frage entfällt
      return _json({
        'content': [
          {'type': 'thinking', 'thinking': ''},
          {'type': 'text', 'text': 'Hallo zurück'}
        ],
        'stop_reason': 'end_turn'
      });
    });
    expect(await Ki.frage(z, 'Hallo', '', [{'role': 'assistant', 'content': 'alt'}], client: c), 'Hallo zurück');
    await expectLater(Ki.frage(z, 'x', '', [], client: MockClient((_) async => _json({'content': [], 'stop_reason': 'refusal'}))), throwsException);
  });

  test('OpenAI braucht ein Modell; eigener Server geht ohne Schlüssel, aber ohne https nur im eigenen Netz', () async {
    await expectLater(Ki.frage(Zugang({'ki_anbieter': 'openai', 'ki_schluessel_openai': 'sk'}), 'x', '', []), throwsException);
    final lokal = Zugang({'ki_anbieter': 'eigen', 'ki_adresse': 'http://localhost:11434/v1/', 'ki_modell_eigen': 'llama'});
    final c = MockClient((r) async {
      expect(r.url.toString(), 'http://localhost:11434/v1/chat/completions');
      expect(r.headers.containsKey('Authorization'), isFalse);
      return _json(_antwort);
    });
    expect(await Ki.frage(lokal, 'x', '', [], client: c), 'Grüße');
    expect(Ki.adresseOk('http://192.168.1.20:11434/v1'), isTrue);
    expect(Ki.adresseOk('https://ki.example.com/v1'), isTrue);
    expect(Ki.adresseOk('http://ki.example.com/v1'), isFalse);
    expect(Ki.adresseOk('http://192.168.example.com/v1'), isFalse);
  });

  test('Daten für die KI: Werte je Beitrag, Grenze eingehalten, Rechnungen ohne Kunde', () {
    final posts = [
      for (var i = 1; i <= 200; i++)
        SocialPost(plattform: 'instagram', typ: 'reel', caption: 'Video Nummer $i', veroeffentlichtAm: DateTime(2026, 1, 1).add(Duration(days: i)), views: i * 10, reach: i * 5, likes: i)
    ];
    final text = kiKontext(jetzt: DateTime(2026, 12, 2), maxZeichen: 80000, posts: posts, dokumente: [
      Dokument(typ: 'rechnung', nummer: 'R-2026-001', status: 'gesendet', kundeId: 'k1', datum: DateTime(2026, 11, 1), positionen: [Position(einzelpreis: 250)])
    ]);
    expect(text, contains('BESTE VIDEOS UND REELS NACH AUFRUFEN'));
    expect(text, contains('Aufrufe 2000'));
    expect(text, contains('Video Nummer 1"'));
    expect(text, contains('R-2026-001: 250 EUR'));
    final knapp = kiKontext(jetzt: DateTime(2026, 12, 2), maxZeichen: 12000, posts: posts);
    expect(knapp.length, lessThanOrEqualTo(12000));
    expect(knapp, contains('ältere Beiträge ausgelassen'));
  });
}
