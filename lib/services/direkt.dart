import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/insights.dart';
import '../models/social.dart';
import 'social_import.dart';

/// Lokale App: spricht mit eigenen Schlüsseln direkt mit den Anbietern, ohne Server dazwischen.
class Direkt {
  Direkt._();

  static const _groq = 'https://api.groq.com/openai/v1';
  static const _modell = 'llama-3.3-70b-versatile';
  static const _ig = 'https://graph.instagram.com';
  static const _v = 'v21.0';

  static Future<String> ki(String schluessel, String nachricht, InstagramInsights? insights,
      List<Map<String, String>> verlauf, {http.Client? client}) async {
    if (!RegExp(r'^[\x21-\x7E]+$').hasMatch(schluessel)) {
      throw Exception('Tragen Sie unter Einstellungen, „Zugänge“ Ihren Groq-Schlüssel ein.');
    }
    final c = client ?? http.Client();
    final system = 'Du bist ein hilfreicher Social-Media-Coach für Foto- und Videografen. Antworte auf Deutsch, '
        'konkret und knapp und sprich den Nutzer förmlich mit "Sie" an. Schreibe reinen Text ohne Markdown. '
        'Nenne nur die gegebenen Zahlen und rechne keine eigenen Kennzahlen aus.'
        '${insights == null ? '' : ' Aktuelle Instagram-Zahlen des Nutzers: ${jsonEncode(insights.toJson())}'}';
    final letzte = verlauf.length > 12 ? verlauf.sublist(verlauf.length - 12) : verlauf;
    final kopf = {'Authorization': 'Bearer $schluessel', 'Content-Type': 'application/json'};
    Future<(http.Response, Map<String, dynamic>)> frage(String modell) async {
      final r = await c.post(Uri.parse('$_groq/chat/completions'),
          headers: kopf,
          body: jsonEncode({
            'model': modell,
            'temperature': 0.6,
            'messages': [
              {'role': 'system', 'content': system},
              ...letzte,
              {'role': 'user', 'content': nachricht},
            ],
          }));
      return (r, jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>);
    }

    var (r, d) = await frage(_modell);
    // Groq ersetzt Modelle regelmäßig: dann eines aus der aktuellen Liste nehmen
    if (r.statusCode != 200 && RegExp('does not exist|not found|decommission', caseSensitive: false).hasMatch('${d['error']}')) {
      final ersatz = await _ersatzModell(c, kopf);
      if (ersatz != null) (r, d) = await frage(ersatz);
    }
    if (r.statusCode == 401) throw Exception('Der Groq-Schlüssel wurde abgelehnt.');
    if (r.statusCode != 200) throw Exception((d['error'] as Map?)?['message'] ?? 'Fehler ${r.statusCode}');
    return ((d['choices'] as List).first as Map)['message']['content'] as String? ?? '';
  }

  static Future<String?> _ersatzModell(http.Client c, Map<String, String> kopf) async {
    final r = await c.get(Uri.parse('$_groq/models'), headers: kopf);
    if (r.statusCode != 200) return null;
    final ids = [for (final m in jsonDecode(r.body)['data'] as List) '${(m as Map)['id']}']
        .where((i) => i != _modell && !RegExp('whisper|tts|guard|embed|orpheus', caseSensitive: false).hasMatch(i))
        .toList();
    return ids.where((i) => RegExp('llama.*70b', caseSensitive: false).hasMatch(i)).firstOrNull ??
        ids.where((i) => i.toLowerCase().contains('llama')).firstOrNull ??
        ids.firstOrNull;
  }

  static Future<Map<String, dynamic>> _get(http.Client c, Uri u) async {
    final r = await c.get(u);
    final d = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    if (r.statusCode != 200 || d['error'] != null) {
      throw Exception((d['error'] as Map?)?['message'] ?? 'Instagram-Fehler ${r.statusCode}');
    }
    return d;
  }

  static Uri _uri(String pfad, String token, Map<String, String> p) =>
      Uri.parse('$_ig$pfad').replace(queryParameters: {...p, 'access_token': token});

  /// Verlängert ein langlebiges Token (60 Tage gültig) und gibt das neue zurück.
  static Future<String> tokenVerlaengern(String token, {http.Client? client}) async {
    final d = await _get(client ?? http.Client(), _uri('/refresh_access_token', token, {'grant_type': 'ig_refresh_token'}));
    return d['access_token'] as String? ?? token;
  }

  static int? _zahl(Object? v) => v is num ? v.round() : null;

  static String _typ(Map m) => m['media_product_type'] == 'STORY'
      ? 'story'
      : m['media_product_type'] == 'REELS'
          ? 'reel'
          : switch (m['media_type']) { 'CAROUSEL_ALBUM' => 'karussell', 'IMAGE' => 'foto', 'VIDEO' => 'video', _ => 'sonstige' };

  static Future<Map<String, num?>> _kennzahlen(http.Client c, String token, String id) async {
    for (final metrik in ['reach,saved,shares,likes,comments,views,total_interactions', 'reach,saved,likes,comments']) {
      try {
        final d = await _get(c, _uri('/$_v/$id/insights', token, {'metric': metrik}));
        return {
          for (final m in d['data'] as List)
            (m as Map)['name'] as String: ((m['values'] as List?)?.firstOrNull as Map?)?['value'] as num? ??
                (m['total_value'] as Map?)?['value'] as num?
        };
      } catch (_) {
        // ältere Beiträge kennen nicht alle Kennzahlen: kleinere Liste versuchen
      }
    }
    return {};
  }

  /// Holt Konto, Beiträge mit Kennzahlen, den 30-Tage-Verlauf und die Zielgruppe.
  static Future<InstagramStand> instagram(String token, {http.Client? client}) async {
    final c = client ?? http.Client();
    final ich = await _get(c, _uri('/$_v/me', token, {'fields': 'user_id,username,followers_count,media_count'}));

    final medien = <Map>[];
    Uri? weiter = _uri('/$_v/me/media', token, {
      'fields': 'id,caption,media_type,media_product_type,permalink,timestamp,like_count,comments_count,thumbnail_url',
      'limit': '50',
    });
    for (var seite = 0; seite < 6 && weiter != null; seite++) {
      final d = await _get(c, weiter);
      medien.addAll((d['data'] as List).cast<Map>());
      final n = (d['paging'] as Map?)?['next'] as String?;
      weiter = n == null ? null : Uri.parse(n);
    }
    final beitraege = <SocialPost>[];
    for (var i = 0; i < medien.length; i += 10) {
      beitraege.addAll(await Future.wait(medien.skip(i).take(10).map((m) async {
        final k = await _kennzahlen(c, token, '${m['id']}');
        final caption = m['caption'] as String?;
        return SocialPost(
          plattform: 'instagram',
          externeId: '${m['id']}',
          url: m['permalink'] as String?,
          typ: _typ(m),
          caption: caption,
          hashtags: SocialImport.hashtags(caption),
          veroeffentlichtAm: SocialImport.datum(m['timestamp']) ?? DateTime.now(),
          views: _zahl(k['views']),
          reach: _zahl(k['reach']),
          likes: _zahl(k['likes']) ?? _zahl(m['like_count']),
          kommentare: _zahl(k['comments']) ?? _zahl(m['comments_count']),
          shares: _zahl(k['shares']),
          saves: _zahl(k['saved']),
          interaktionen: _zahl(k['total_interactions']),
          vorschauUrl: m['thumbnail_url'] as String?,
          quelle: 'api',
        );
      })));
    }

    final jetzt = DateTime.now();
    final seit = '${jetzt.subtract(const Duration(days: 29)).millisecondsSinceEpoch ~/ 1000}';
    final bis = '${jetzt.millisecondsSinceEpoch ~/ 1000}';
    final heute = jetzt.toUtc().toIso8601String().substring(0, 10);
    final tage = <String, Map<String, dynamic>>{
      heute: {'tag': heute, 'follower': _zahl(ich['followers_count'])}
    };
    try {
      final d = await _get(c, _uri('/$_v/me/insights', token, {'metric': 'reach', 'period': 'day', 'metric_type': 'time_series', 'since': seit, 'until': bis}));
      for (final v in (((d['data'] as List).firstOrNull as Map?)?['values'] as List? ?? const [])) {
        final t = ((v as Map)['end_time'] as String).substring(0, 10);
        (tage[t] ??= {'tag': t})['reach'] = _zahl(v['value']);
      }
    } catch (_) {}

    final publikum = <Map<String, dynamic>>[];
    for (final (feld, art) in const [('country', 'land'), ('city', 'stadt'), ('age', 'alter'), ('gender', 'geschlecht')]) {
      try {
        final d = await _get(c, _uri('/$_v/me/insights', token, {'metric': 'follower_demographics', 'period': 'lifetime', 'metric_type': 'total_value', 'breakdown': feld}));
        final erg = ((((d['data'] as List).first as Map)['total_value']['breakdowns'] as List).first as Map)['results'] as List;
        for (final r in erg) {
          publikum.add({'art': art, 'schluessel': ((r as Map)['dimension_values'] as List).join(' / '), 'wert': r['value']});
        }
      } catch (_) {} // erst ab 100 Followern verfügbar
    }

    return InstagramStand(
      konto: ich['username'] as String? ?? '',
      follower: _zahl(ich['followers_count']) ?? 0,
      beitraege: beitraege,
      tage: tage.values.toList(),
      publikum: publikum,
    );
  }
}

class InstagramStand {
  InstagramStand({required this.konto, required this.follower, required this.beitraege, required this.tage, required this.publikum});
  final String konto;
  final int follower;
  final List<SocialPost> beitraege;
  final List<Map<String, dynamic>> tage;
  final List<Map<String, dynamic>> publikum;
}
