import 'dart:convert';

import 'package:http/http.dart' as http;

import 'zugang.dart';

/// Ein KI-Anbieter, bei dem der Nutzer seinen eigenen Schlüssel hinterlegt.
class KiAnbieter {
  const KiAnbieter(this.id, this.name, this.basis, this.standardModell,
      this.schluesselSeite, this.hinweis, this.kontextZeichen);

  final String id;
  final String name;
  final String basis;

  /// Leer: der Nutzer wählt ein Modell aus der Liste des Anbieters.
  final String standardModell;
  final String schluesselSeite;
  final String hinweis;

  /// So viel Text über das Konto geht höchstens mit jeder Frage mit.
  final int kontextZeichen;

  static const groq = KiAnbieter(
      'groq',
      'Groq',
      'https://api.groq.com/openai/v1',
      'llama-3.3-70b-versatile',
      'https://console.groq.com/keys',
      'Kostenlos mit Mengenbegrenzung. Wegen dieser Grenze bekommt Groq nur die wichtigsten Daten.',
      12000);
  static const claude = KiAnbieter(
      'anthropic',
      'Claude (Anthropic)',
      'https://api.anthropic.com/v1',
      'claude-opus-5-5',
      'https://platform.claude.com/settings/keys',
      'Abrechnung nach Verbrauch. Ein Claude-Pro-Abo enthält keinen API-Zugang.',
      80000);
  static const openai = KiAnbieter(
      'openai',
      'ChatGPT (OpenAI)',
      'https://api.openai.com/v1',
      '',
      'https://platform.openai.com/api-keys',
      'Abrechnung nach Verbrauch. Ein ChatGPT-Plus-Abo enthält keinen API-Zugang.',
      80000);
  static const gemini = KiAnbieter(
      'gemini',
      'Gemini (Google)',
      'https://generativelanguage.googleapis.com/v1beta/openai',
      '',
      'https://aistudio.google.com/apikey',
      'Mit kostenlosem Kontingent, darüber Abrechnung nach Verbrauch.',
      80000);
  static const eigen = KiAnbieter(
      'eigen',
      'Eigener Server (z. B. Ollama)',
      '',
      '',
      'https://ollama.com',
      'Jede Adresse, die wie die OpenAI-Schnittstelle antwortet. Läuft das Modell auf Ihrem Rechner, verlässt nichts das Gerät.',
      12000);

  static const alle = [groq, claude, openai, gemini, eigen];

  static KiAnbieter von(String id) =>
      alle.firstWhere((a) => a.id == id, orElse: () => groq);
}

class Ki {
  Ki._();

  /// Modelle, bei denen Anthropic eine abgelehnte Anfrage selbst an ein Ersatzmodell geben kann.
  static const _mitErsatz = {
    'claude-opus-5-5',
    'claude-sonnet-5-5',
    'claude-opus-5',
    'claude-fable-5-1',
    'claude-fable-5-2'
  };

  static const _wo = 'unter Einstellungen, „Zugänge“';

  /// Prüft die Adresse eines eigenen Servers: unverschlüsselt nur im eigenen Netz.
  static bool adresseOk(String url) {
    final u = Uri.tryParse(url.trim());
    if (u == null || u.host.isEmpty) return false;
    if (u.scheme == 'https') return true;
    final h = u.host;
    return u.scheme == 'http' &&
        (h == 'localhost' ||
            h == '::1' ||
            h.endsWith('.local') ||
            RegExp(r'^(127(\.\d{1,3}){3}|10(\.\d{1,3}){3}|192\.168(\.\d{1,3}){2}|172\.(1[6-9]|2\d|3[01])(\.\d{1,3}){2})$')
                .hasMatch(h));
  }

  static (String, Map<String, String>) _ziel(KiAnbieter a, Zugang z) {
    final key = z.kiSchluessel(a.id);
    if (a.id == 'eigen') {
      if (!adresseOk(z.kiAdresse)) {
        throw Exception(
            'Tragen Sie $_wo die Adresse Ihres Servers ein. Ohne https geht nur eine Adresse im eigenen Netz.');
      }
    } else if (key.isEmpty) {
      throw Exception('Tragen Sie $_wo Ihren Schlüssel für ${a.name} ein.');
    }
    if (key.isNotEmpty && !RegExp(r'^[\x21-\x7E]+$').hasMatch(key)) {
      throw Exception(
          'Der Schlüssel für ${a.name} enthält ungültige Zeichen. Bitte neu einfügen.');
    }
    final basis = a.id == 'eigen'
        ? z.kiAdresse.trim().replaceAll(RegExp(r'/+$'), '')
        : a.basis;
    return (
      basis,
      {
        'Content-Type': 'application/json',
        if (a.id == 'anthropic') ...{
          'x-api-key': key,
          'anthropic-version': '2023-06-01',
          'anthropic-dangerous-direct-browser-access':
              'true', // nötig für die Web-Version
        } else if (key.isNotEmpty)
          'Authorization': 'Bearer $key',
      }
    );
  }

  static Object? _lies(http.Response r) {
    try {
      return jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      return null;
    }
  }

  static String _fehlertext(Object? d) {
    final m = d is List ? d.firstOrNull : d;
    final e = m is Map ? m['error'] : null;
    return e is Map ? '${e['message'] ?? ''}' : '${e ?? ''}';
  }

  static Exception _fehler(KiAnbieter a, int status, Object? d) {
    if (status == 401 || status == 403)
      return Exception('${a.name} hat den Schlüssel abgelehnt.');
    final t = _fehlertext(d);
    if (status == 429)
      return Exception(
          '${a.name}: Grenze erreicht. Warten Sie kurz oder prüfen Sie Ihr Guthaben. $t'
              .trim());
    return Exception('${a.name}: ${t.isEmpty ? 'Fehler $status' : t}');
  }

  /// Die Modelle, die der Anbieter mit diesem Schlüssel anbietet.
  static Future<List<String>> modelle(Zugang z, {http.Client? client}) async {
    final a = KiAnbieter.von(z.kiAnbieter);
    final (basis, kopf) = _ziel(a, z);
    final r = await (client ?? http.Client())
        .get(
            Uri.parse(
                '$basis/models${a.id == 'anthropic' ? '?limit=100' : ''}'),
            headers: kopf)
        .timeout(const Duration(seconds: 30));
    final d = _lies(r);
    if (r.statusCode != 200 || d is! Map) throw _fehler(a, r.statusCode, d);
    return [
      for (final m in (d['data'] as List? ?? const []))
        '${(m as Map)['id']}'.replaceFirst('models/', '')
    ]
        .where((i) => !RegExp(
                'whisper|tts|guard|embed|orpheus|dall-e|image|audio|realtime|moderation|transcribe|veo|imagen',
                caseSensitive: false)
            .hasMatch(i))
        .toList()
      ..sort();
  }

  static Future<String> frage(Zugang z, String nachricht, String daten,
      List<Map<String, String>> verlauf,
      {http.Client? client}) async {
    final a = KiAnbieter.von(z.kiAnbieter);
    final (basis, kopf) = _ziel(a, z);
    var modell = z.kiModell(a.id);
    if (modell.isEmpty) modell = a.standardModell;
    if (modell.isEmpty)
      throw Exception('Wählen Sie $_wo ein Modell für ${a.name}.');

    final system =
        'Du bist der tägliche Begleiter eines Foto- oder Videografen für Social Media und Arbeitsalltag. '
        'Antworte auf Deutsch, konkret und knapp und sprich den Nutzer förmlich mit "Sie" an. Schreibe reinen Text ohne Markdown. '
        'Stütze sich auf die folgenden Daten aus der App. Ranglisten und Durchschnitte sind dort bereits berechnet. '
        'Nennen Sie beim Verweis auf einen Beitrag Datum und Anfang des Textes. Erfinden Sie keine Zahlen; '
        'fehlt etwas in den Daten, sagen Sie das offen.'
        '${daten.isEmpty ? ' Es liegen noch keine Daten vor.' : '\n\nDATEN AUS DER APP\n$daten'}';

    var letzte = [
      for (final m in verlauf)
        if ((m['content'] ?? '').isNotEmpty &&
            !(m['role'] == 'assistant' && m['content']!.startsWith('Fehler: ')))
          m
    ];
    if (letzte.length > 12) letzte = letzte.sublist(letzte.length - 12);
    while (letzte.isNotEmpty && letzte.first['role'] != 'user') {
      letzte = letzte.sublist(1);
    }
    final nachrichten = [
      ...letzte,
      {'role': 'user', 'content': nachricht}
    ];

    final c = client ?? http.Client();
    final claude = a.id == 'anthropic';
    final ersatzModell = claude && _mitErsatz.contains(modell);
    Future<(int, Object?)> sende(String m) async {
      final r = await c
          .post(
            Uri.parse('$basis/${claude ? 'messages' : 'chat/completions'}'),
            headers: {
              ...kopf,
              if (ersatzModell)
                'anthropic-beta': 'server-side-fallback-2026-07-01'
            },
            body: jsonEncode(claude
                ? {
                    'model': m,
                    'max_tokens': 16000,
                    'system': system,
                    'messages': nachrichten,
                    if (ersatzModell) 'fallbacks': 'default',
                  }
                : {
                    'model': m,
                    if (a.id == 'groq') 'temperature': 0.6,
                    'messages': [
                      {'role': 'system', 'content': system},
                      ...nachrichten,
                    ],
                  }),
          )
          .timeout(const Duration(minutes: 5));
      return (r.statusCode, _lies(r));
    }

    var (status, d) = await sende(modell);
    // Groq ersetzt Modelle regelmäßig: dann eines aus der aktuellen Liste nehmen
    if (a.id == 'groq' &&
        status != 200 &&
        RegExp('does not exist|not found|decommission', caseSensitive: false)
            .hasMatch(_fehlertext(d))) {
      final alle =
          (await modelle(z, client: c)).where((i) => i != modell).toList();
      final neu = alle
              .where(
                  (i) => RegExp('llama.*70b', caseSensitive: false).hasMatch(i))
              .firstOrNull ??
          alle.where((i) => i.toLowerCase().contains('llama')).firstOrNull ??
          alle.firstOrNull;
      if (neu != null) (status, d) = await sende(neu);
    }
    if (status != 200 || d is! Map) throw _fehler(a, status, d);

    if (claude) {
      if (d['stop_reason'] == 'refusal')
        throw Exception(
            'Claude hat diese Anfrage abgelehnt. Formulieren Sie die Frage anders.');
      final text = [
        for (final b in (d['content'] as List? ?? const []))
          if ((b as Map)['type'] == 'text') '${b['text']}'
      ].join().trim();
      if (text.isEmpty) throw Exception('Claude hat keine Antwort geliefert.');
      return text;
    }
    final text = (((d['choices'] as List?)?.firstOrNull as Map?)?['message']
            as Map?)?['content'] as String? ??
        '';
    if (text.trim().isEmpty)
      throw Exception('${a.name} hat keine Antwort geliefert.');
    return text.trim();
  }
}
