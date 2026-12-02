import 'dart:async';
import 'dart:convert';

import 'package:share_plus/share_plus.dart' show XFile;
import 'package:http/http.dart' as http;

import 'zugang.dart';

/// Ergebnis: Link zum Beitrag.
typedef Hochgeladen = ({String? link, String? hinweis});

/// Lädt ein Video mit dem eigenen Instagram-Token des Nutzers direkt als Reel hoch.
/// shortcut: nie gegen die echten Schnittstellen getestet; Abläufe nach der Anleitung von Meta.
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
}
