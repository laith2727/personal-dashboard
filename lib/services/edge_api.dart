import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/betrieb.dart';
import '../models/insights.dart';

class EdgeApi {
  EdgeApi._();

  static Future<Map<String, dynamic>> _invoke(
      String function, Map<String, dynamic> body) async {
    if (Betrieb.lokal) {
      throw Exception('Diese Funktion gibt es nur in der Online-Version.');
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
  static Future<Map<String, dynamic>> instagramSync() =>
      _invoke('social', {'action': 'instagram_sync'});

  static Future<Map<String, dynamic>> instagramPublish(String planId) =>
      _invoke('social', {'action': 'instagram_publish', 'id': planId});

  static Future<Map<String, dynamic>> gmailStatus() =>
      _invoke('gmail', {'action': 'status'});

  static Future<void> gmailSend({
    required String to,
    required String subject,
    required String text,
    String? attachmentName,
    String? attachmentBase64,
  }) async {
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
    final data = await _call({'action': 'google_oauth_start'});
    final url = data['url'] as String?;
    if (url == null || url.isEmpty) throw Exception('Keine Google-URL erhalten');
    final ok = await launchUrl(Uri.parse(url),
        mode: LaunchMode.platformDefault, webOnlyWindowName: '_self');
    if (!ok) throw Exception('Link konnte nicht geöffnet werden');
  }

  static Future<Map<String, dynamic>> googleSync() =>
      _call({'action': 'google_sync'});

  static Future<void> googleDeleteEvent(String eventId) async {
    await _call({'action': 'google_delete_event', 'event_id': eventId});
  }

  static Future<void> googleDisconnect() async {
    await _call({'action': 'google_disconnect'});
  }

  static Future<String> askAssistant(
    String message,
    InstagramInsights? insights, {
    List<Map<String, String>> history = const [],
  }) async {
    final data = await _call({
      'action': 'ai_chat',
      'model': 'llama-3.1-70b-versatile',
      'message': message,
      'history': history,
      'context': insights?.toJson(),
    });
    return (data['reply'] ?? data['result'] ?? '').toString();
  }
}
