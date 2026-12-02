import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/betrieb.dart';
import '../models/insights.dart';
import 'direkt.dart';
import 'ki.dart';
import 'google_direkt.dart';
import 'supabase_service.dart';
import 'zugang.dart';

class EdgeApi {
  EdgeApi._();

  static Future<Map<String, dynamic>> _invoke(
      String function, Map<String, dynamic> body) async {
    if (Betrieb.lokal && !Betrieb.konto) {
      throw Exception('Diese Funktion gibt es nur mit Konto.');
    }
    try {
      final res = await Supabase.instance.client.functions
          .invoke(function, method: HttpMethod.post, body: body);
      final data = res.data;
      return data is Map ? Map<String, dynamic>.from(data) : {'result': data};
    } on FunctionException catch (e) {
      final d = e.details;
      throw Exception(d is Map ? (d['error'] ?? d.toString()) : 'Fehler ${e.status}');
    }
  }

  static Future<Map<String, dynamic>> _call(Map<String, dynamic> body) =>
      _invoke('api', body);

  static Future<void> startMetaOAuth() async {
    final data = await _call({'action': 'meta_oauth_start'});
    final url = data['url'] as String?;
    if (url == null || url.isEmpty) {
      throw Exception('Keine OAuth-URL erhalten');
    }
    final ok = await launchUrl(Uri.parse(url),
        mode: LaunchMode.platformDefault, webOnlyWindowName: '_self');
    if (!ok) throw Exception('Link konnte nicht geöffnet werden');
  }


  // Konto & Daten
  static Future<Map<String, dynamic>> accountExport() =>
      _invoke('account', {'action': 'export'});

  static Future<void> accountDelete() async {
    await _invoke('account', {'action': 'delete', 'confirm': 'LÖSCHEN'});
  }

  // Gmail
  static Future<void>? _laeuft;

  /// Lokale App: holt Instagram neu, wenn der Stand älter als sechs Stunden ist. Fehler bleiben still.
  static Future<void> instagramAktuell() => !Betrieb.lokal
      ? Future.value()
      : _laeuft ??= () async {
          try {
            if ((await Zugang.laden()).instagram.isEmpty) return;
            final stand = (await SupabaseService.getInsights())?.updatedAt;
            if (stand != null && DateTime.now().difference(stand).inHours < 6) return;
            await instagramSync();
          } catch (_) {
            // der Abruf auf der Instagram-Seite zeigt die Ursache an
          } finally {
            _laeuft = null;
          }
        }();

  static Future<Map<String, dynamic>> instagramSync() async {
    if (!Betrieb.lokal) return _invoke('social', {'action': 'instagram_sync'});
    var z = await Zugang.laden();
    if (z.instagram.isEmpty) throw Exception('Tragen Sie unter Einstellungen, „Zugänge“ Ihr Instagram-Token ein.');
    if (z.instagramAm == null || DateTime.now().difference(z.instagramAm!).inDays >= 7) {
      try {
        z = z.mit({'instagram': await Direkt.tokenVerlaengern(z.instagram), 'instagram_am': DateTime.now().toIso8601String()});
        await Zugang.speichern(z);
      } catch (_) {} // frisch erzeugte Token lassen sich erst nach 24 Stunden verlängern
    }
    final s = await Direkt.instagram(z.instagram);
    await SupabaseService.speichereInstagram(s);
    return {'konto': s.konto, 'follower': s.follower, 'beitraege': s.beitraege.length, 'tage': s.tage.length, 'publikum': s.publikum.length};
  }

  /// Online: eigenes Meta-Token prüfen und im Konto hinterlegen.
  static Future<Map<String, dynamic>> instagramToken(String token) =>
      _invoke('social', {'action': 'instagram_token', 'token': token});

  static Future<Map<String, dynamic>> instagramPublish(String planId) =>
      _invoke('social', {'action': 'instagram_publish', 'id': planId});

  static Future<Map<String, dynamic>> gmailStatus() async {
    if (!Betrieb.lokal) return _invoke('gmail', {'action': 'status'});
    final z = await Zugang.laden();
    return z.googleToken.isEmpty
        ? {'connected': false, 'message': 'Google ist nicht verbunden.'}
        : {'connected': true, 'email': z.googleMail};
  }

  static Future<void> gmailSend({
    required String to,
    required String subject,
    required String text,
    String? attachmentName,
    String? attachmentBase64,
  }) async {
    if (Betrieb.lokal) {
      return GoogleDirekt.senden(to, subject, text, dateiname: attachmentName, anhangBase64: attachmentBase64);
    }
    await _invoke('gmail', {
      'action': 'send',
      'to': to,
      'subject': subject,
      'text': text,
      if (attachmentBase64 != null)
        'attachment': {'filename': attachmentName ?? 'Anhang.pdf', 'base64': attachmentBase64},
    });
  }

  static Future<void> startGoogleOAuth() async {
    if (Betrieb.lokal) return GoogleDirekt.anmelden();
    final data = await _call({'action': 'google_oauth_start'});
    final url = data['url'] as String?;
    if (url == null || url.isEmpty) throw Exception('Keine Google-URL erhalten');
    final ok = await launchUrl(Uri.parse(url),
        mode: LaunchMode.platformDefault, webOnlyWindowName: '_self');
    if (!ok) throw Exception('Link konnte nicht geöffnet werden');
  }

  static Future<Map<String, dynamic>> googleSync() async =>
      Betrieb.lokal ? await GoogleDirekt.abgleichen() : await _call({'action': 'google_sync'});

  static Future<void> googleDeleteEvent(String eventId) async {
    if (Betrieb.lokal) return GoogleDirekt.terminLoeschen(eventId);
    await _call({'action': 'google_delete_event', 'event_id': eventId});
  }

  static Future<void> googleDisconnect() async {
    if (Betrieb.lokal) return GoogleDirekt.trennen();
    await _call({'action': 'google_disconnect'});
  }

  /// [daten] ist die Zusammenfassung aus `ladeKiKontext`.
  static Future<String> askAssistant(
    String message,
    InstagramInsights? insights, {
    String daten = '',
    List<Map<String, String>> history = const [],
  }) async {
    final z = await Zugang.laden();
    // mit eigenem Schlüssel direkt zum Anbieter, sonst über den Server
    if (Betrieb.lokal || z.eigeneKi) return Ki.frage(z, message, daten, history);
    final data = await _call({
      'action': 'ai_chat',
      'message': message,
      'history': history,
      // der Server hängt den Kontext als Text an seine Anweisung an
      'context': {...?insights?.toJson(), 'daten': daten},
    });
    return (data['reply'] ?? data['result'] ?? '').toString();
  }
}
