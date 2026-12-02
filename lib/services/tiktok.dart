import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../models/social.dart';
import 'google_rueckweg_stub.dart' if (dart.library.io) 'google_rueckweg_io.dart' as rueckweg;
import 'social_import.dart';
import 'supabase_service.dart';
import 'zugang.dart';

/// TikTok über die Display API mit der eigenen Entwickler-App des Nutzers (Login Kit für Desktop).
/// shortcut: nie mit einer echten TikTok-App getestet; Weiterleitung und PKCE folgen der Anleitung für Desktop-Apps.
class TikTok {
  TikTok._();

  static const port = 8723;
  static const weiterleitung = 'http://localhost:$port/callback/';
  static const _api = 'https://open.tiktokapis.com/v2';

  static Future<Map> _token(http.Client c, Map<String, String> felder) async {
    final r = await c.post(Uri.parse('$_api/oauth/token/'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'}, body: felder);
    final d = jsonDecode(utf8.decode(r.bodyBytes)) as Map;
    if (r.statusCode != 200 || d['access_token'] == null) {
      throw Exception('TikTok: ${d['error_description'] ?? d['error'] ?? 'Fehler ${r.statusCode}'}');
    }
    return d;
  }

  /// Meldet bei TikTok an und merkt sich das Erneuerungs-Token (gilt ein Jahr).
  static Future<void> verbinden() async {
    final z = await Zugang.laden();
    if (z.tiktokKey.isEmpty || z.tiktokGeheimnis.isEmpty) {
      throw Exception('Tragen Sie zuerst Client Key und Client Secret Ihrer TikTok-App ein.');
    }
    final r = Random.secure();
    final pruefwert = List.generate(64, (_) => 'abcdefghijklmnopqrstuvwxyz0123456789'[r.nextInt(36)]).join();
    final hash =
        (await Sha256().hash(ascii.encode(pruefwert))).bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    final zustand = base64Url.encode(List.generate(12, (_) => r.nextInt(256)));
    final antwort = await rueckweg.warteAufRueckweg((_) async {
      final url = Uri.https('www.tiktok.com', '/v2/auth/authorize/', {
        'client_key': z.tiktokKey,
        'scope': 'user.info.basic,user.info.stats,video.list,video.publish',
        'response_type': 'code',
        'redirect_uri': weiterleitung,
        'state': zustand,
        'code_challenge': hash,
        'code_challenge_method': 'S256',
      });
      if (!await launchUrl(url, mode: LaunchMode.externalApplication))
        throw Exception('Der Browser ließ sich nicht öffnen.');
    }, port: port);
    final q = antwort.queryParameters;
    if (q['state'] != zustand || q['code'] == null) throw Exception('Die TikTok-Anmeldung wurde abgebrochen.');
    final t = await _token(http.Client(), {
      'client_key': z.tiktokKey,
      'client_secret': z.tiktokGeheimnis,
      'code': q['code']!,
      'grant_type': 'authorization_code',
      'redirect_uri': weiterleitung,
      'code_verifier': pruefwert,
    });
    await Zugang.speichern((await Zugang.laden()).mit({'tiktok_refresh': '${t['refresh_token']}'}));
  }

  /// Frischer Zugriffsschlüssel (gilt 24 Stunden); das neue Erneuerungs-Token wird gleich gespeichert.
  static Future<String> zugriff(http.Client c) async {
    final z = await Zugang.laden();
    if (z.tiktokRefresh.isEmpty) throw Exception('TikTok ist nicht verbunden.');
    final t = await _token(c, {
      'client_key': z.tiktokKey,
      'client_secret': z.tiktokGeheimnis,
      'grant_type': 'refresh_token',
      'refresh_token': z.tiktokRefresh,
    });
    await Zugang.speichern(z.mit({'tiktok_refresh': '${t['refresh_token'] ?? z.tiktokRefresh}'}));
    return '${t['access_token']}';
  }

  static Future<void> trennen() async =>
      Zugang.speichern((await Zugang.laden()).mit({'tiktok_refresh': '', 'tiktok_name': ''}));

  static int? _zahl(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');

  /// Ein Video aus der Antwort der Display API.
  static SocialPost post(Map v) {
    final text = [v['title'], v['video_description']].where((t) => '${t ?? ''}'.isNotEmpty).toSet().join('\n');
    final likes = _zahl(v['like_count']), kommentare = _zahl(v['comment_count']), geteilt = _zahl(v['share_count']);
    return SocialPost(
      plattform: 'tiktok',
      externeId: '${v['id']}',
      url: v['share_url'] as String?,
      typ: 'video',
      caption: text.length > 500 ? text.substring(0, 500) : text,
      hashtags: SocialImport.hashtags(text),
      veroeffentlichtAm: DateTime.fromMillisecondsSinceEpoch((_zahl(v['create_time']) ?? 0) * 1000),
      views: _zahl(v['view_count']),
      likes: likes,
      kommentare: kommentare,
      shares: geteilt,
      interaktionen: [likes, kommentare, geteilt].every((x) => x == null)
          ? null
          : (likes ?? 0) + (kommentare ?? 0) + (geteilt ?? 0),
      dauerSekunden: _zahl(v['duration'])?.toDouble(),
      vorschauUrl: v['cover_image_url'] as String?,
      quelle: 'api',
    );
  }

  /// Holt Follower und bis zu 200 Videos und speichert sie. Gibt die Zahl der Videos zurück.
  static Future<int> abrufen({http.Client? client, DateTime? jetzt}) async {
    final c = client ?? http.Client();
    var z = await Zugang.laden();
    if (z.tiktokRefresh.isEmpty) throw Exception('TikTok ist nicht verbunden.');
    final kopf = {'Authorization': 'Bearer ${await zugriff(c)}', 'Content-Type': 'application/json'};
    z = await Zugang.laden();
    Map lies(http.Response r) {
      final d = jsonDecode(utf8.decode(r.bodyBytes)) as Map;
      final f = d['error'] as Map?;
      if (r.statusCode != 200 || (f != null && f['code'] != 'ok'))
        throw Exception('TikTok: ${f?['message'] ?? 'Fehler ${r.statusCode}'}');
      return d['data'] as Map? ?? const {};
    }

    final ich =
        (lies(await c.get(Uri.parse('$_api/user/info/?fields=open_id,display_name,follower_count'), headers: kopf))[
                'user'] as Map?) ??
            const {};
    final videos = <SocialPost>[];
    Object? cursor;
    do {
      final d = lies(await c.post(
          Uri.parse('$_api/video/list/?fields=id,title,video_description,create_time,share_url,duration,'
              'cover_image_url,view_count,like_count,comment_count,share_count'),
          headers: kopf,
          body: jsonEncode({'max_count': 20, if (cursor != null) 'cursor': cursor})));
      videos.addAll([for (final v in (d['videos'] as List? ?? const []).cast<Map>()) post(v)]);
      cursor = d['has_more'] == true ? d['cursor'] : null;
    } while (cursor != null && videos.length < 200);
    await SupabaseService.speichereKanal('tiktok', videos, _zahl(ich['follower_count']), jetzt ?? DateTime.now());
    await Zugang.speichern(z.mit({'tiktok_name': '${ich['display_name'] ?? ''}'}));
    return videos.length;
  }
}
