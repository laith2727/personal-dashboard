import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:share_plus/share_plus.dart' show XFile;
import 'package:http/http.dart' as http;

import 'google_direkt.dart';
import 'tiktok.dart';
import 'zugang.dart';

/// Ergebnis je Plattform: Link zum Beitrag und ein Hinweis (etwa „nur privat sichtbar“).
typedef Hochgeladen = ({String? link, String? hinweis});

/// Lädt ein Video mit den eigenen Zugängen des Nutzers direkt auf die Plattformen.
/// shortcut: nie gegen die echten Schnittstellen getestet; Abläufe nach den Anleitungen von Google, Meta und TikTok.
class Hochladen {
  Hochladen({http.Client? client, this.warten = const Duration(seconds: 5)}) : _c = client ?? http.Client();
  final http.Client _c;
  final Duration warten;

  static Map _json(http.Response r, String wer) {
    Map d = const {};
    try {
      d = jsonDecode(utf8.decode(r.bodyBytes)) as Map;
    } catch (_) {}
    final f = d['error'];
    final fehler = f is Map ? (f['message'] ?? f['code']) : f;
    if (r.statusCode >= 300 || (f is Map && f['code'] != null && f['code'] != 'ok')) {
      throw Exception('$wer: ${fehler ?? 'Fehler ${r.statusCode}'}');
    }
    return d;
  }

  // ---- YouTube ----

  Future<Hochgeladen> youtube(XFile datei, String titel, String text, List<String> tags) async {
    final z = await Zugang.laden();
    if (!z.googleYouTube)
      throw Exception('YouTube: Melden Sie sich unter „Zugänge“ neu bei Google an und erlauben Sie das Hochladen.');
    final kopf = await GoogleDirekt.kopf(_c);
    final laenge = await datei.length();
    final start = await _c.post(
        Uri.parse('https://www.googleapis.com/upload/youtube/v3/videos?uploadType=resumable&part=snippet,status'),
        headers: {...kopf, 'X-Upload-Content-Length': '$laenge', 'X-Upload-Content-Type': 'video/*'},
        body: jsonEncode({
          'snippet': {'title': titel, 'description': text, 'tags': tags.map((t) => t.replaceFirst('#', '')).toList()},
          'status': {'privacyStatus': 'public', 'selfDeclaredMadeForKids': false},
        }));
    final ziel = start.headers['location'];
    if (ziel == null) _json(start, 'YouTube');
    final u = Uri.parse(ziel!);
    if (u.scheme != 'https' || !u.host.endsWith('googleapis.com'))
      throw Exception('YouTube: unerwartete Upload-Adresse.');
    final r = http.StreamedRequest('PUT', u)
      ..headers['Content-Type'] = 'video/*'
      ..contentLength = laenge;
    final antwort = _c.send(r);
    await r.sink.addStream(datei.openRead());
    await r.sink.close();
    final d = _json(await http.Response.fromStream(await antwort), 'YouTube');
    final privat = (d['status'] as Map?)?['privacyStatus'] != 'public';
    return (
      link: 'https://youtu.be/${d['id']}',
      hinweis: privat
          ? 'YouTube zeigt das Video nur privat. Ungeprüfte Google-Projekte dürfen nicht öffentlich hochladen; schalten Sie es in YouTube Studio frei.'
          : null,
    );
  }

  // ---- Instagram (Reel, über das eigene Token aus der Meta-App) ----

  Future<Hochgeladen> instagram(XFile datei, String text) async {
    final token = (await Zugang.laden()).instagram;
    if (token.isEmpty) throw Exception('Instagram: Tragen Sie unter „Zugänge“ Ihr Instagram-Token ein.');
    const g = 'https://graph.instagram.com/v21.0';
    final ich = _json(await _c.get(Uri.parse('$g/me?fields=user_id&access_token=$token')), 'Instagram');
    final konto = ich['user_id'] ?? ich['id'];
    final behaelter = _json(
        await _c.post(Uri.parse('$g/$konto/media'),
            body: {'media_type': 'REELS', 'upload_type': 'resumable', 'caption': text, 'access_token': token}),
        'Instagram');
    final id = '${behaelter['id']}';
    final laenge = await datei.length();
    final r = http.StreamedRequest('POST', Uri.parse('https://rupload.facebook.com/ig-api-upload/v21.0/$id'))
      ..headers.addAll({'Authorization': 'OAuth $token', 'offset': '0', 'file_size': '$laenge'})
      ..contentLength = laenge;
    final antwort = _c.send(r);
    await r.sink.addStream(datei.openRead());
    await r.sink.close();
    _json(await http.Response.fromStream(await antwort), 'Instagram');
    for (var i = 0;; i++) {
      final s = _json(await _c.get(Uri.parse('$g/$id?fields=status_code,status&access_token=$token')), 'Instagram');
      if (s['status_code'] == 'FINISHED') break;
      if (s['status_code'] == 'ERROR' || s['status_code'] == 'EXPIRED') {
        throw Exception('Instagram konnte das Video nicht verarbeiten: ${s['status'] ?? s['status_code']}');
      }
      if (i > 60) throw Exception('Instagram verarbeitet das Video noch. Versuchen Sie es später im Instagram-Konto.');
      await Future<void>.delayed(warten);
    }
    final fertig = _json(
        await _c.post(Uri.parse('$g/$konto/media_publish'), body: {'creation_id': id, 'access_token': token}),
        'Instagram');
    final p = _json(await _c.get(Uri.parse('$g/${fertig['id']}?fields=permalink&access_token=$token')), 'Instagram');
    return (link: p['permalink'] as String?, hinweis: null);
  }

  // ---- TikTok (Direct Post) ----

  /// Stücke für TikTok: 5 bis 64 MB, das letzte nimmt den Rest auf; kleine Videos in einem Stück.
  static (int, int) stuecke(int laenge) {
    const mb = 1024 * 1024;
    if (laenge <= 64 * mb) return (laenge, 1);
    const groesse = 10 * mb;
    return (groesse, laenge ~/ groesse);
  }

  Future<Hochgeladen> tiktok(XFile datei, String text) async {
    final token = await TikTok.zugriff(_c);
    final kopf = {'Authorization': 'Bearer $token', 'Content-Type': 'application/json; charset=UTF-8'};
    const api = 'https://open.tiktokapis.com/v2/post/publish';
    final info = _json(await _c.post(Uri.parse('$api/creator_info/query/'), headers: kopf), 'TikTok')['data'] as Map;
    final stufen = [for (final s in info['privacy_level_options'] as List? ?? const []) '$s'];
    final oeffentlich = stufen.contains('PUBLIC_TO_EVERYONE');
    final laenge = await datei.length();
    final (groesse, anzahl) = stuecke(laenge);
    final start = _json(
        await _c.post(Uri.parse('$api/video/init/'),
            headers: kopf,
            body: jsonEncode({
              'post_info': {
                'title': text.length > 2200 ? text.substring(0, 2200) : text,
                'privacy_level': oeffentlich ? 'PUBLIC_TO_EVERYONE' : 'SELF_ONLY',
              },
              'source_info': {
                'source': 'FILE_UPLOAD',
                'video_size': laenge,
                'chunk_size': groesse,
                'total_chunk_count': anzahl
              },
            })),
        'TikTok')['data'] as Map;
    final ziel = Uri.parse('${start['upload_url']}');
    final alles = await datei.readAsBytes();
    for (var i = 0; i < anzahl; i++) {
      final von = i * groesse, bis = i == anzahl - 1 ? laenge : von + groesse;
      final r = await _c.put(ziel,
          headers: {'Content-Type': 'video/mp4', 'Content-Range': 'bytes $von-${bis - 1}/$laenge'},
          body: Uint8List.sublistView(alles, von, bis));
      if (r.statusCode >= 300) throw Exception('TikTok: Hochladen fehlgeschlagen (Fehler ${r.statusCode}).');
    }
    for (var i = 0;; i++) {
      final s = _json(
          await _c.post(Uri.parse('$api/status/fetch/'),
              headers: kopf, body: jsonEncode({'publish_id': start['publish_id']})),
          'TikTok')['data'] as Map;
      if (s['status'] == 'PUBLISH_COMPLETE') break;
      if (s['status'] == 'FAILED') throw Exception('TikTok: ${s['fail_reason'] ?? 'Veröffentlichen fehlgeschlagen'}');
      if (i > 60) break; // TikTok veröffentlicht weiter im Hintergrund
      await Future<void>.delayed(warten);
    }
    return (
      link: null,
      hinweis: oeffentlich
          ? null
          : 'TikTok zeigt das Video nur Ihnen. Ungeprüfte TikTok-Apps dürfen nur privat posten; stellen Sie es in TikTok auf öffentlich.',
    );
  }
}
