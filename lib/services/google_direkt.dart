import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'google_fenster_stub.dart' if (dart.library.js_interop) 'google_fenster_web.dart' as fenster;
import 'google_rueckweg_stub.dart' if (dart.library.io) 'google_rueckweg_io.dart' as rueckweg;
import 'supabase_service.dart';
import 'zugang.dart';

/// Google-Kalender und Gmail direkt aus der App, mit dem eigenen OAuth-Zugang („Desktop-App“) und PKCE.
class GoogleDirekt {
  GoogleDirekt._();

  static const _token = 'https://oauth2.googleapis.com/token';
  static const _kalender = 'https://www.googleapis.com/calendar/v3/calendars/primary/events';
  static const _bereiche =
      'https://www.googleapis.com/auth/calendar.events https://www.googleapis.com/auth/gmail.send https://www.googleapis.com/auth/drive.file https://www.googleapis.com/auth/drive.appdata openid email';

  static String _zufall(int n) {
    final r = Random.secure();
    return base64Url.encode(List.generate(n, (_) => r.nextInt(256))).replaceAll('=', '');
  }

  static const ohneNetz = 'Keine Verbindung zu Google. Prüfen Sie Internet, VPN und Datensparmodus. '
      'Auf Android erlauben Sie der App unter „Apps“ die Hintergrunddaten und versuchen Sie es erneut.';

  /// Verbindungsfehler verständlich, alles andere unverändert.
  static String fehlertext(Object e) =>
      e is http.ClientException ? ohneNetz : e.toString().replaceFirst(RegExp(r'^(Exception|FormatException): '), '');

  /// Direkt nach der Anmeldung liegt die App noch hinter dem Browser; manche Android-Geräte sperren ihr dann das Netz.
  /// Die Anfrage hat Google dabei nicht erreicht, also erneut versuchen, bis die App wieder vorn ist.
  static Future<T> mitGeduld<T>(Future<T> Function() f,
      {Duration frist = const Duration(minutes: 2), Duration pause = const Duration(seconds: 2)}) async {
    final ende = DateTime.now().add(frist);
    while (true) {
      try {
        return await f();
      } on http.ClientException {
        if (DateTime.now().isAfter(ende)) throw Exception(ohneNetz);
        await Future<void>.delayed(pause);
      }
    }
  }

  static Future<Map<String, dynamic>> _tokenAnfrage(http.Client c, Map<String, String> felder) async {
    final r = await c.post(Uri.parse(_token), body: felder);
    final d = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    if (r.statusCode != 200) {
      if (d['error'] == 'invalid_grant') throw const _Abgelaufen();
      if (d['error'] == 'invalid_client') {
        throw Exception('Google lehnt den Schlüssel des Google-Zugangs ab. Prüfen Sie Client-ID und Clientschlüssel unter „Zugänge“ oder melden Sie den Fehler an den Betreiber.');
      }
      throw Exception(d['error_description'] ?? d['error'] ?? 'Google-Fehler ${r.statusCode}');
    }
    return d;
  }

  /// Im Browser gibt es keinen Clientschlüssel: Google gibt einen Zugang für etwa eine Stunde, danach neu anmelden.
  static Future<void> _anmeldenWeb() async {
    final z = await Zugang.laden();
    // google_web_id stammt aus früheren Fassungen mit getrenntem Zugang für den Browser
    final kennung = z.googleWebId.isNotEmpty ? z.googleWebId : z.googleId;
    if (kennung.isEmpty) throw Exception('Richten Sie zuerst Ihren Google-Zugang unter Einstellungen, „Zugänge“ ein.');
    final zustand = _zufall(16);
    final antwort = await fenster.googleFenster(Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
      'client_id': kennung,
      'redirect_uri': weiterleitungWeb,
      'response_type': 'token',
      'scope': _bereiche.replaceAll(' openid email', ' email'),
      'include_granted_scopes': 'true',
      'state': zustand,
      if (z.googleMail.isNotEmpty) 'login_hint': z.googleMail,
    }));
    if (antwort['error'] != null) {
      throw Exception(antwort['error'] == 'access_denied' ? 'Die Google-Anmeldung wurde abgelehnt.' : 'Google: ${antwort['error']}');
    }
    final token = antwort['access_token'];
    if (antwort['state'] != zustand || token == null) throw Exception('Die Google-Anmeldung wurde abgebrochen.');
    var mail = z.googleMail;
    try {
      final r = await http.get(Uri.parse('https://www.googleapis.com/oauth2/v3/userinfo'), headers: {'Authorization': 'Bearer $token'});
      mail = '${(jsonDecode(r.body) as Map)['email'] ?? mail}';
    } catch (_) {}
    final rechte = antwort['scope'] ?? '';
    final bis = DateTime.now().add(Duration(seconds: (int.tryParse(antwort['expires_in'] ?? '') ?? 3600) - 120));
    await Zugang.speichern((await Zugang.laden()).mit({
      'google_token': 'browser',
      'google_web_token': token,
      'google_web_bis': bis.toIso8601String(),
      'google_mail': mail,
      'google_drive': rechte.contains('/auth/drive.file') ? '1' : '',
      'google_appdata': rechte.contains('/auth/drive.appdata') ? '1' : '',
    }));
  }

  /// Weiterleitung für die installierten Apps (Mac, Windows, Android).
  static const weiterleitungApp = 'http://127.0.0.1:53682';

  /// Liest die Datei, die Google beim Anlegen eines Zugangs zum Herunterladen anbietet.
  /// [hinweise] nennt, was für einzelne Geräte noch fehlt; eingelesen wird der Zugang trotzdem.
  static ({String id, String geheimnis, List<String> hinweise}) liesDatei(String inhalt, String webAdresse) {
    const falsch = FormatException('Das ist nicht die Datei von Google. Wählen Sie die beim Anlegen des Clients heruntergeladene JSON-Datei.');
    Object? d;
    try {
      d = jsonDecode(inhalt);
    } catch (_) {
      throw falsch;
    }
    if (d is! Map) throw falsch;
    final web = d['web'] is Map;
    final c = d[web ? 'web' : 'installed'];
    if (c is! Map) throw falsch;
    final id = '${c['client_id'] ?? ''}', geheimnis = '${c['client_secret'] ?? ''}';
    if (!id.endsWith('.apps.googleusercontent.com') || geheimnis.isEmpty) throw falsch;
    List<String> liste(String k) => [for (final x in c[k] as List? ?? const []) '$x'.replaceFirst(RegExp(r'/$'), '')];
    return (
      id: id,
      geheimnis: geheimnis,
      hinweise: [
        if (!web) 'Dieser Zugang ist vom Typ „Desktop-App“. Er geht auf Mac, Windows und Android, aber nicht auf iPhone und im Browser.',
        if (web && !liste('redirect_uris').contains(weiterleitungApp)) 'Für Mac, Windows und Android fehlt die Weiterleitung $weiterleitungApp.',
        if (web && !liste('redirect_uris').contains('$webAdresse/oauth/token.html'))
          'Für iPhone und Browser fehlt die Weiterleitung $webAdresse/oauth/token.html.',
        if (web && !liste('javascript_origins').contains(webAdresse)) 'Für iPhone und Browser fehlt der JavaScript-Ursprung $webAdresse.',
      ],
    );
  }

  /// Übernimmt einen Zugang; eine Anmeldung mit dem bisherigen gilt dann nicht mehr.
  static Future<void> setzeZugang(String id, String geheimnis) async {
    final z = await Zugang.laden();
    if (z.googleToken.isNotEmpty && z.googleId != id) await trennen();
    await Zugang.speichern((await Zugang.laden()).mit({'google_id': id, 'google_geheimnis': geheimnis, 'google_web_id': ''}));
  }

  /// Diese Adresse tragen Nutzer in ihrem Google-Zugang als Weiterleitung ein (und ihren Ursprung als JavaScript-Quelle).
  static String get weiterleitungWeb => '${Uri.base.origin}/oauth/token.html';

  static Future<void> anmelden() async {
    if (kIsWeb) return _anmeldenWeb();
    await _merke(await _holeTokens(await Zugang.laden()));
  }

  /// Anmeldung bei Google im Browser; gibt die Antwort mit Dauerzugriff und Ausweis (`id_token`) zurück.
  static Future<Map<String, dynamic>> _holeTokens(Zugang z) async {
    if (z.googleId.isEmpty || z.googleGeheimnis.isEmpty) {
      throw Exception('Richten Sie zuerst Ihren Google-Zugang unter Einstellungen, „Zugänge“ ein.');
    }
    final pruefwert = _zufall(48);
    final hash = await Sha256().hash(ascii.encode(pruefwert));
    final zustand = _zufall(16);
    late final String redirect;
    final antwort = await rueckweg.warteAufRueckweg((r) async {
      redirect = r;
      final url = Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
        'client_id': z.googleId,
        'redirect_uri': r,
        'response_type': 'code',
        'scope': _bereiche,
        'access_type': 'offline',
        'prompt': 'consent',
        'state': zustand,
        'code_challenge': base64Url.encode(hash.bytes).replaceAll('=', ''),
        'code_challenge_method': 'S256',
      });
      // Android friert die App hinter einem eigenständigen Browser ein, dann lädt die Rückkehrseite endlos;
      // ein Browserfenster in der App hält sie wach
      final art = defaultTargetPlatform == TargetPlatform.android ? LaunchMode.inAppBrowserView : LaunchMode.externalApplication;
      await _anmeldeDienst('warte');
      if (!await launchUrl(url, mode: art)) {
        throw Exception('Der Browser ließ sich nicht öffnen.');
      }
    }).whenComplete(() => _anmeldeDienst('fertig'));
    final q = antwort.queryParameters;
    if (q['state'] != zustand || q['code'] == null) throw Exception('Die Google-Anmeldung wurde abgebrochen.');
    final t = await mitGeduld(() => _tokenAnfrage(http.Client(), {
      'code': q['code']!,
      'client_id': z.googleId,
      'client_secret': z.googleGeheimnis,
      'redirect_uri': redirect,
      'grant_type': 'authorization_code',
      'code_verifier': pruefwert,
    }));
    if (t['refresh_token'] == null) throw Exception('Google hat keinen Dauerzugriff erteilt.');
    return t;
  }

  /// Android: die App während der Anmeldung wach halten und danach vor den Browser holen.
  static Future<void> _anmeldeDienst(String was) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await const MethodChannel('pd/anmeldung').invokeMethod<void>(was);
    } catch (_) {} // ohne den Dienst klappt die Anmeldung wie bisher beim Zurückwechseln
  }

  static Future<void> _merke(Map<String, dynamic> t) async {
    await Zugang.speichern((await Zugang.laden()).mit({'google_token': t['refresh_token'] as String, 'google_mail': _mail(t['id_token']), 'google_abgleich': '',
      // Google lässt einzelne Rechte abwählen
      'google_drive': '${t['scope']}'.contains('/auth/drive.file') ? '1' : '',
      'google_appdata': '${t['scope']}'.contains('/auth/drive.appdata') ? '1' : ''}));
  }

  /// „Mit Google anmelden“ in den installierten Apps: eine Anmeldung für das App-Konto, Drive, Kalender und Gmail.
  /// [ausweis] meldet mit dem Google-Ausweis beim App-Konto an und öffnet dessen Daten.
  static Future<void> anmeldenMitKonto(Future<void> Function(String idToken, String? zugriff) ausweis) async {
    final t = await _holeTokens(Zugang({'google_id': Zugang.betreiberGoogle.id, 'google_geheimnis': Zugang.betreiberGoogle.geheimnis}));
    await ausweis(t['id_token'] as String, t['access_token'] as String?);
    // erst jetzt gehören die Schlüssel zum Konto; ein früher eingetragener eigener Zugang passt nicht zu dieser Anmeldung
    await Zugang.speichern((await Zugang.laden()).mit({'google_id': '', 'google_geheimnis': '', 'google_web_id': ''}));
    await _merke(t);
  }

  static String _mail(Object? idToken) {
    try {
      final teil = (idToken as String).split('.')[1];
      return (jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(teil)))) as Map)['email'] as String? ?? '';
    } catch (_) {
      return '';
    }
  }

  static Future<void> trennen() async {
    final z = await Zugang.laden();
    final widerruf = kIsWeb ? z.googleWebToken : z.googleToken;
    if (widerruf.isNotEmpty) {
      try {
        await http.post(Uri.parse('https://oauth2.googleapis.com/revoke'), body: {'token': widerruf});
      } catch (_) {}
    }
    await Zugang.speichern(z.mit({'google_token': '', 'google_mail': '', 'google_abgleich': '', 'google_drive': '', 'google_appdata': '', 'google_web_token': '', 'google_web_bis': ''}));
  }

  /// Anmelde-Kopfzeilen für weitere Google-Dienste.
  static Future<Map<String, String>> kopf(http.Client c) => _kopf(c);

  static Future<Map<String, String>> _kopf(http.Client c) async {
    final z = await Zugang.laden();
    if (z.googleToken.isEmpty) throw Exception('Google ist nicht verbunden.');
    if (kIsWeb) {
      final bis = z.googleWebBis;
      if (z.googleWebToken.isEmpty || bis == null || DateTime.now().isAfter(bis)) {
        throw Exception('Die Google-Anmeldung im Browser gilt etwa eine Stunde. Bitte melden Sie sich neu an.');
      }
      return {'Authorization': 'Bearer ${z.googleWebToken}', 'Content-Type': 'application/json'};
    }
    try {
      final t = await _tokenAnfrage(c, {
        'client_id': z.googleId,
        'client_secret': z.googleGeheimnis,
        'refresh_token': z.googleToken,
        'grant_type': 'refresh_token',
      });
      return {'Authorization': 'Bearer ${t['access_token']}', 'Content-Type': 'application/json'};
    } on _Abgelaufen {
      await Zugang.speichern(z.mit({'google_token': '', 'google_mail': '', 'google_drive': ''}));
      throw Exception('Die Google-Verbindung ist abgelaufen. Bitte verbinden Sie neu.');
    }
  }

  static Map<String, dynamic> _antwort(http.Response r) {
    final d = r.bodyBytes.isEmpty ? <String, dynamic>{} : jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    if (r.statusCode >= 300) {
      final m = '${(d['error'] as Map?)?['message'] ?? 'Google-Fehler ${r.statusCode}'}';
      throw Exception(klartext(m));
    }
    return d;
  }

  /// Übersetzt die häufigsten Google-Fehler in das, was zu tun ist.
  static String klartext(String m) {
    final k = m.toLowerCase();
    if (k.contains('precondition')) return 'Dieses Google-Konto hat kein Gmail-Postfach.';
    if (k.contains('signed up for google calendar')) {
      return 'Dieses Google-Konto hat noch keinen Google Kalender. Öffnen Sie calendar.google.com einmal mit genau diesem Konto, '
          'oder verbinden Sie ein anderes Konto. Bei Firmenadressen muss der Kalender in Google Workspace eingeschaltet sein.';
    }
    if (k.contains('has not been used') || k.contains('it is disabled')) {
      return 'In Ihrem Google-Projekt ist die Schnittstelle noch nicht aktiviert. Aktivieren Sie dort „Google Calendar API“ und versuchen Sie es nach einigen Minuten erneut.';
    }
    return m;
  }

  static String _tag(DateTime d) => d.toIso8601String().substring(0, 10);

  /// Ein Kalender-Eintrag in der Form, die Google erwartet. Aufgaben bekommen ein Erledigt-Zeichen vor den Titel.
  static Map<String, dynamic> termin(Map<String, dynamic> r) {
    final start = DateTime.parse(r['datum_zeit'] as String).toUtc();
    final ende = DateTime.tryParse(r['ende'] as String? ?? '')?.toUtc();
    final ganz = r['ganztaegig'] == true;
    return {
      'summary': r['typ'] == 'task' ? '${r['erledigt'] == true ? '✓' : '☐'} ${r['titel']}' : r['titel'],
      'location': r['ort'] ?? '',
      'description': r['notizen'] ?? '',
      'start': ganz ? {'date': _tag(start), 'dateTime': null} : {'dateTime': start.toIso8601String(), 'date': null},
      'end': ganz
          ? {'date': _tag(DateTime.utc((ende ?? start).year, (ende ?? start).month, (ende ?? start).day + 1)), 'dateTime': null}
          : {'dateTime': (ende ?? start.add(const Duration(hours: 1))).toIso8601String(), 'date': null},
    };
  }

  /// Übernimmt einen Google-Termin in die Felder eines Kalender-Eintrags.
  static Map<String, dynamic>? ausGoogle(Map ev, {required bool istAufgabe}) {
    final s = ev['start'] as Map?;
    final startRoh = s?['dateTime'] ?? (s?['date'] != null ? '${s!['date']}T00:00:00Z' : null);
    if (startRoh == null) return null;
    final ganz = s?['date'] != null;
    final e = ev['end'] as Map?;
    DateTime? ende;
    if (ganz && e?['date'] != null) {
      final d = DateTime.parse('${e!['date']}T00:00:00Z');
      ende = DateTime.utc(d.year, d.month, d.day - 1);
    } else if (e?['dateTime'] != null) {
      ende = DateTime.parse(e!['dateTime'] as String).toUtc();
    }
    var titel = ev['summary'] as String? ?? '(ohne Titel)';
    bool? erledigt;
    final m = RegExp(r'^([✓☐])\s*(.*)$', dotAll: true).firstMatch(titel);
    if (istAufgabe && m != null) {
      erledigt = m[1] == '✓';
      titel = m[2]!;
    }
    return {
      'titel': titel,
      'datum_zeit': DateTime.parse(startRoh as String).toUtc().toIso8601String(),
      'ende': ende?.toIso8601String(),
      'ganztaegig': ganz,
      'ort': ev['location'],
      'notizen': ev['description'],
      if (erledigt != null) 'erledigt': erledigt,
    };
  }

  static String _bild(Map<String, dynamic> r) => jsonEncode(termin(r));

  /// Gleicht beide Richtungen ab. Ob sich lokal etwas geändert hat, zeigt der Vergleich mit dem zuletzt
  /// abgeglichenen Inhalt (`google_bild`); das hängt nicht von der Uhr des Geräts ab.
  static Future<Map<String, int>> abgleichen({http.Client? client}) async {
    final c = client ?? http.Client();
    final kopf = await _kopf(c);
    final beginn = DateTime.now().toUtc();
    var gesendet = 0, geholt = 0, geloescht = 0;
    final lokal = await SupabaseService.kalenderRoh();

    for (final r in lokal.toList()) {
      final bild = _bild(r);
      final id = r['google_event_id'] as String?;
      if (id == null) {
        final ev = _antwort(await c.post(Uri.parse(_kalender), headers: kopf, body: bild));
        r.addAll({'google_event_id': ev['id'], 'google_updated': ev['updated'], 'google_bild': bild});
        await SupabaseService.kalenderAendern(r['id'] as String, {'google_event_id': ev['id'], 'google_updated': ev['updated'], 'google_bild': bild});
        gesendet++;
      } else if (r['google_bild'] != null && r['google_bild'] != bild) {
        final antwort = await c.patch(Uri.parse('$_kalender/${Uri.encodeComponent(id)}'), headers: kopf, body: bild);
        if (antwort.statusCode == 404 || antwort.statusCode == 410) {
          await SupabaseService.deleteCalendarItem(r['id'] as String);
          lokal.remove(r);
          geloescht++;
          continue;
        }
        final ev = _antwort(antwort);
        r.addAll({'google_updated': ev['updated'], 'google_bild': bild});
        await SupabaseService.kalenderAendern(r['id'] as String, {'google_updated': ev['updated'], 'google_bild': bild});
        gesendet++;
      }
    }

    final nachId = {for (final r in lokal) if (r['google_event_id'] != null) r['google_event_id']: r};
    final z = await Zugang.laden();
    String? seite;
    do {
      final d = _antwort(await c.get(
          Uri.parse(_kalender).replace(queryParameters: {
            'singleEvents': 'true',
            'showDeleted': 'true',
            'maxResults': '250',
            'timeMin': beginn.subtract(const Duration(days: 60)).toIso8601String(),
            'timeMax': beginn.add(const Duration(days: 365)).toIso8601String(),
            if (z.googleAbgleich.isNotEmpty) 'updatedMin': z.googleAbgleich,
            if (seite != null) 'pageToken': seite,
          }),
          headers: kopf));
      for (final ev in (d['items'] as List? ?? const []).cast<Map>()) {
        final da = nachId[ev['id']];
        if (ev['status'] == 'cancelled') {
          if (da != null) {
            await SupabaseService.deleteCalendarItem(da['id'] as String);
            geloescht++;
          }
          continue;
        }
        if (da != null && da['google_updated'] == ev['updated']) continue;
        final felder = ausGoogle(ev, istAufgabe: da?['typ'] == 'task');
        if (felder == null) continue;
        final neu = {...?da, 'typ': da?['typ'] ?? 'event', 'erledigt': da?['erledigt'] ?? false, ...felder};
        final werte = {...felder, 'google_event_id': ev['id'], 'google_updated': ev['updated'], 'google_bild': _bild(neu)};
        if (da == null) {
          await SupabaseService.kalenderAnlegen({'typ': 'event', 'erledigt': false, ...werte});
        } else {
          await SupabaseService.kalenderAendern(da['id'] as String, werte);
        }
        geholt++;
      }
      seite = d['nextPageToken'] as String?;
    } while (seite != null);

    await Zugang.speichern((await Zugang.laden()).mit({'google_abgleich': beginn.subtract(const Duration(minutes: 1)).toIso8601String()}));
    return {'pushed': gesendet, 'pulled': geholt, 'deleted': geloescht};
  }

  static Future<void> terminLoeschen(String eventId, {http.Client? client}) async {
    final c = client ?? http.Client();
    final r = await c.delete(Uri.parse('$_kalender/${Uri.encodeComponent(eventId)}'), headers: await _kopf(c));
    if (r.statusCode >= 300 && r.statusCode != 404 && r.statusCode != 410) throw Exception('Löschen bei Google fehlgeschlagen.');
  }

  static String _zeile(String s) => s.replaceAll(RegExp(r'[\r\n]+'), ' ').trim();
  static String _b64(String s) => base64.encode(utf8.encode(s)).replaceAllMapped(RegExp('.{76}'), (m) => '${m[0]}\r\n');

  /// Baut die E-Mail; Zeilenumbrüche in Empfänger, Betreff und Dateiname werden entfernt.
  static String mail(String an, String betreff, String text, {String? dateiname, String? anhangBase64}) {
    final kopf = [
      'To: ${_zeile(an)}',
      'Subject: =?UTF-8?B?${base64.encode(utf8.encode(_zeile(betreff)))}?=',
      'MIME-Version: 1.0',
    ];
    final textteil = ['Content-Type: text/plain; charset="UTF-8"', 'Content-Transfer-Encoding: base64', '', _b64(text)];
    if (anhangBase64 == null) return [...kopf, ...textteil].join('\r\n');
    final grenze = 'pd_${_zufall(12)}';
    final name = _zeile(dateiname ?? 'Anhang.pdf').replaceAll('"', '');
    return [
      ...kopf,
      'Content-Type: multipart/mixed; boundary="$grenze"',
      '',
      '--$grenze',
      ...textteil,
      '--$grenze',
      'Content-Type: application/pdf; name="$name"',
      'Content-Disposition: attachment; filename="$name"',
      'Content-Transfer-Encoding: base64',
      '',
      anhangBase64.replaceAllMapped(RegExp('.{76}'), (m) => '${m[0]}\r\n'),
      '--$grenze--',
      '',
    ].join('\r\n');
  }

  static Future<void> senden(String an, String betreff, String text, {String? dateiname, String? anhangBase64, http.Client? client}) async {
    if (!RegExp(r'^[^\s@,;<>]+@[^\s@,;<>]+\.[^\s@,;<>]+$').hasMatch(an.trim())) throw Exception('Ungültige Empfänger-Adresse.');
    final c = client ?? http.Client();
    final roh = base64Url.encode(utf8.encode(mail(an, betreff, text, dateiname: dateiname, anhangBase64: anhangBase64))).replaceAll('=', '');
    _antwort(await c.post(Uri.parse('https://gmail.googleapis.com/gmail/v1/users/me/messages/send'),
        headers: await _kopf(c), body: jsonEncode({'raw': roh})));
  }
}

class _Abgelaufen implements Exception {
  const _Abgelaufen();
}
