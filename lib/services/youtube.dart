import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/social.dart';
import 'social_import.dart';
import 'supabase_service.dart';

/// Öffentliche Zahlen eines YouTube-Kanals über die YouTube Data API mit eigenem Schlüssel.
/// Geteilt-Zahlen, Wiedergabezeit und Zielgruppe gibt es nur mit Google-Anmeldung und sind nicht dabei.
class YouTube {
  YouTube._();

  /// Aus „@name“, „UC…“ oder einer Kanal-Adresse wird der passende Suchparameter.
  static Map<String, String>? kanal(String eingabe) {
    final t = eingabe.trim();
    final id = RegExp(r'(UC[A-Za-z0-9_-]{22})').firstMatch(t);
    if (id != null) return {'id': id[1]!};
    final h = RegExp(
            r'^(?:(?:https?://)?(?:www\.)?youtube\.com/)?@?([A-Za-z0-9._-]{3,40})/?$')
        .firstMatch(t);
    return h == null ? null : {'forHandle': '@${h[1]}'};
  }

  /// „PT1H2M3S“ in Sekunden.
  static int? sekunden(String? iso) {
    final m = RegExp(r'^P(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$')
        .firstMatch(iso ?? '');
    if (m == null) return null;
    int n(int i) => int.tryParse(m[i] ?? '') ?? 0;
    return n(1) * 86400 + n(2) * 3600 + n(3) * 60 + n(4);
  }

  static Future<Map> _get(http.Client c, String pfad, String schluessel,
      Map<String, String> p) async {
    // der Schlüssel steht im Kopf, nicht in der Adresse
    final r = await c.get(
        Uri.https('www.googleapis.com', '/youtube/v3/$pfad', p),
        headers: {'X-Goog-Api-Key': schluessel});
    Map d = const {};
    try {
      d = jsonDecode(utf8.decode(r.bodyBytes)) as Map;
    } catch (_) {}
    if (r.statusCode != 200) {
      final m = '${(d['error'] as Map?)?['message'] ?? ''}';
      if (m.contains('API key not valid'))
        throw Exception('Der YouTube-Schlüssel wurde abgelehnt.');
      if (m.contains('has not been used') || m.contains('is disabled'))
        throw Exception(
            'Aktivieren Sie in Ihrem Google-Cloud-Projekt die „YouTube Data API v3“.');
      throw Exception(m.isEmpty
          ? 'YouTube antwortet mit Fehler ${r.statusCode}.'
          : 'YouTube: $m');
    }
    return d;
  }

  static int? _zahl(Object? v) => int.tryParse('$v');

  /// Holt den Kanal und bis zu 200 Videos und speichert beides. Gibt die Zahl der Videos zurück.
  static Future<int> abrufen(String schluessel, String eingabe,
      {http.Client? client, DateTime? jetzt}) async {
    final wer = kanal(eingabe);
    if (schluessel.trim().isEmpty || wer == null)
      throw Exception(
          'Bitte Schlüssel und Kanal (zum Beispiel @name) eintragen.');
    final c = client ?? http.Client();
    final k = (await _get(c, 'channels', schluessel,
        {'part': 'statistics,contentDetails', ...wer}))['items'] as List?;
    if (k == null || k.isEmpty)
      throw Exception('Diesen Kanal findet YouTube nicht.');
    final kanalDaten = k.first as Map;
    final liste = ((kanalDaten['contentDetails'] as Map)['relatedPlaylists']
        as Map)['uploads'] as String;

    final ids = <String>[];
    String? seite;
    do {
      final d = await _get(c, 'playlistItems', schluessel, {
        'part': 'contentDetails',
        'playlistId': liste,
        'maxResults': '50',
        if (seite != null) 'pageToken': seite
      });
      ids.addAll([
        for (final i in d['items'] as List? ?? const [])
          ((i as Map)['contentDetails'] as Map)['videoId'] as String
      ]);
      seite = d['nextPageToken'] as String?;
    } while (seite != null && ids.length < 200);

    final videos = <SocialPost>[];
    for (var i = 0; i < ids.length; i += 50) {
      final d = await _get(c, 'videos', schluessel, {
        'part': 'snippet,statistics,contentDetails',
        'id': ids.skip(i).take(50).join(',')
      });
      for (final v in (d['items'] as List? ?? const []).cast<Map>()) {
        final s = v['snippet'] as Map, z = v['statistics'] as Map? ?? const {};
        final text = [s['title'], s['description']]
            .where((t) => '${t ?? ''}'.isNotEmpty)
            .join('\n');
        final likes = _zahl(z['likeCount']),
            kommentare = _zahl(z['commentCount']);
        videos.add(SocialPost(
          plattform: 'youtube',
          externeId: v['id'] as String,
          url: 'https://www.youtube.com/watch?v=${v['id']}',
          typ: 'video',
          caption: text.length > 500 ? text.substring(0, 500) : text,
          hashtags: SocialImport.hashtags(text),
          veroeffentlichtAm:
              DateTime.tryParse(s['publishedAt'] as String? ?? '')?.toLocal() ??
                  DateTime.now(),
          views: _zahl(z['viewCount']),
          likes: likes,
          kommentare: kommentare,
          interaktionen: likes == null && kommentare == null
              ? null
              : (likes ?? 0) + (kommentare ?? 0),
          dauerSekunden:
              sekunden((v['contentDetails'] as Map?)?['duration'] as String?)
                  ?.toDouble(),
          vorschauUrl: (((s['thumbnails'] as Map?)?['medium']) as Map?)?['url']
              as String?,
          quelle: 'api',
        ));
      }
    }
    await SupabaseService.speichereKanal(
        'youtube',
        videos,
        _zahl((kanalDaten['statistics'] as Map)['subscriberCount']),
        jetzt ?? DateTime.now());
    return videos.length;
  }
}
