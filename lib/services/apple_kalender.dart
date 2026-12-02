import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

import 'supabase_service.dart';
import 'zugang.dart';

/// Ein Kalender auf dem CalDAV-Server.
class CalDavKalender {
  const CalDavKalender(this.url, this.name);
  final String url, name;
}

/// Apple-Kalender (iCloud) und jeder andere CalDAV-Kalender, mit Apple-ID und app-spezifischem Passwort.
/// Läuft nur in den Apps: iCloud erlaubt keine Zugriffe aus dem Browser.
class AppleKalender {
  AppleKalender({http.Client? client}) : _c = client ?? http.Client();
  final http.Client _c;

  static const icloud = 'https://caldav.icloud.com';

  static String _auth(String id, String pw) => 'Basic ${base64.encode(utf8.encode('$id:$pw'))}';

  Future<http.Response> _dav(String methode, Uri url, String auth,
      {String body = '', Map<String, String>? kopf}) async {
    var ziel = url;
    for (var i = 0; i < 4; i++) {
      final r = http.Request(methode, ziel)
        ..followRedirects = false
        ..headers.addAll({'Authorization': auth, 'Content-Type': 'application/xml; charset=utf-8', ...?kopf})
        ..bodyBytes = utf8.encode(body);
      final a = await http.Response.fromStream(await _c.send(r));
      final weiter = a.headers['location'];
      if (a.statusCode >= 300 && a.statusCode < 400 && weiter != null) {
        ziel = ziel.resolve(weiter);
        if (ziel.scheme != 'https') throw Exception('Der Server leitet auf eine unsichere Adresse um.');
        continue;
      }
      if (a.statusCode == 401)
        throw Exception('Anmeldung abgelehnt. Prüfen Sie Apple-ID und app-spezifisches Passwort.');
      return a;
    }
    throw Exception('Zu viele Weiterleitungen.');
  }

  static Iterable<XmlElement> _alle(XmlNode n, String name) =>
      n.descendants.whereType<XmlElement>().where((e) => e.name.local == name);
  static String? _text(XmlNode n, String name) => _alle(n, name).firstOrNull?.innerText.trim();
  static String? _href(XmlNode n, String eigenschaft) => _alle(n, eigenschaft).map((e) => _text(e, 'href')).firstOrNull;

  /// Meldet an und listet die Kalender, in denen Termine liegen können.
  Future<List<CalDavKalender>> kalender(String server, String id, String passwort) async {
    final auth = _auth(id, passwort);
    final basis = Uri.parse(server.trim().isEmpty ? icloud : server.trim());
    if (basis.scheme != 'https') throw Exception('Die Server-Adresse muss mit https:// beginnen.');
    Future<XmlDocument> finde(Uri u, String prop, String tiefe) async {
      final r = await _dav('PROPFIND', u, auth,
          kopf: {'Depth': tiefe},
          body:
              '<?xml version="1.0"?><d:propfind xmlns:d="DAV:" xmlns:c="urn:ietf:params:xml:ns:caldav"><d:prop>$prop</d:prop></d:propfind>');
      if (r.statusCode != 207) throw Exception('Der Kalenderserver antwortet mit Fehler ${r.statusCode}.');
      return XmlDocument.parse(utf8.decode(r.bodyBytes));
    }

    final p = _href(await finde(basis, '<d:current-user-principal/>', '0'), 'current-user-principal');
    if (p == null) throw Exception('Am Server wurde kein Kalenderkonto gefunden.');
    final principal = basis.resolve(p);
    final h = _href(await finde(principal, '<c:calendar-home-set/>', '0'), 'calendar-home-set');
    if (h == null) throw Exception('Am Server wurden keine Kalender gefunden.');
    final home = principal.resolve(h);
    final liste = await finde(home, '<d:resourcetype/><d:displayname/><c:supported-calendar-component-set/>', '1');
    return [
      for (final r in _alle(liste, 'response'))
        if (_alle(r, 'calendar').isNotEmpty &&
            (_alle(r, 'comp').isEmpty || _alle(r, 'comp').any((c) => c.getAttribute('name') == 'VEVENT')))
          CalDavKalender(home.resolve(_text(r, 'href')!).toString(), _text(r, 'displayname') ?? 'Kalender'),
    ];
  }

  // ---- iCalendar ----

  static String _esc(String s) =>
      s.replaceAll('\\', '\\\\').replaceAll(';', '\\;').replaceAll(',', '\\,').replaceAll(RegExp(r'\r?\n'), '\\n');
  static String _unesc(String s) =>
      s.replaceAll(RegExp(r'\\[nN]'), '\n').replaceAll(r'\,', ',').replaceAll(r'\;', ';').replaceAll(r'\\', '\\');

  static String _zeit(DateTime d) => '${d.toUtc().toIso8601String().replaceAll(RegExp(r'[-:]'), '').split('.').first}Z';
  static String _datum(DateTime d) => d.toIso8601String().substring(0, 10).replaceAll('-', '');

  /// Zeilen länger als 75 Byte werden umbrochen, wie iCalendar es verlangt.
  static String _falte(String z) {
    final b = utf8.encode(z);
    if (b.length <= 75) return z;
    final teile = <String>[];
    var start = 0;
    while (start < z.length) {
      var ende = start;
      var laenge = 0;
      while (ende < z.length && laenge + utf8.encode(z[ende]).length <= (teile.isEmpty ? 75 : 74)) {
        laenge += utf8.encode(z[ende]).length;
        ende++;
      }
      teile.add(z.substring(start, ende));
      start = ende;
    }
    return teile.join('\r\n ');
  }

  /// Ein Termin der App als iCalendar-Datei. Aufgaben bekommen wie bei Google ein Erledigt-Zeichen.
  static String ics(Map<String, dynamic> r, String uid) {
    final start = DateTime.parse(r['datum_zeit'] as String).toUtc();
    final ende = DateTime.tryParse(r['ende'] as String? ?? '')?.toUtc();
    final ganz = r['ganztaegig'] == true;
    final titel = r['typ'] == 'task' ? '${r['erledigt'] == true ? '✓' : '☐'} ${r['titel']}' : '${r['titel']}';
    final zeilen = [
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:-//Personal Dashboard//DE',
      'BEGIN:VEVENT',
      'UID:$uid',
      'DTSTAMP:${_zeit(DateTime.now())}',
      if (ganz) ...[
        'DTSTART;VALUE=DATE:${_datum(start)}',
        'DTEND;VALUE=DATE:${_datum(DateTime.utc((ende ?? start).year, (ende ?? start).month, (ende ?? start).day + 1))}',
      ] else ...[
        'DTSTART:${_zeit(start)}',
        'DTEND:${_zeit(ende ?? start.add(const Duration(hours: 1)))}',
      ],
      'SUMMARY:${_esc(titel)}',
      if ((r['ort'] as String? ?? '').isNotEmpty) 'LOCATION:${_esc(r['ort'] as String)}',
      if ((r['notizen'] as String? ?? '').isNotEmpty) 'DESCRIPTION:${_esc(r['notizen'] as String)}',
      'END:VEVENT',
      'END:VCALENDAR',
    ];
    return '${zeilen.map(_falte).join('\r\n')}\r\n';
  }

  /// Die Termine einer iCalendar-Datei (bei Serien jede Wiederholung einzeln).
  static List<Map<String, dynamic>> termine(String ics, {required bool istAufgabe}) {
    final zeilen = ics.replaceAll(RegExp(r'\r?\n[ \t]'), '').split(RegExp(r'\r?\n'));
    final aus = <Map<String, dynamic>>[];
    Map<String, (String, String)>? ev;
    for (final z in zeilen) {
      if (z == 'BEGIN:VEVENT') {
        ev = {};
      } else if (z == 'END:VEVENT' && ev != null) {
        final t = _termin(ev, istAufgabe);
        if (t != null) aus.add(t);
        ev = null;
      } else if (ev != null) {
        final i = z.indexOf(':');
        if (i < 0) continue;
        final kopf = z.substring(0, i).split(';');
        ev[kopf.first.toUpperCase()] = (kopf.skip(1).join(';'), z.substring(i + 1));
      }
    }
    return aus;
  }

  static DateTime? _lies(String wert) {
    final m = RegExp(r'^(\d{4})(\d\d)(\d\d)(?:T(\d\d)(\d\d)(\d\d)(Z?))?$').firstMatch(wert.trim());
    if (m == null) return null;
    final t = [for (var i = 1; i <= 6; i++) int.parse(m[i] ?? '0')];
    // shortcut: Zeiten mit Zeitzonenangabe gelten als Ortszeit des Geräts; die Abfrage bittet den Server um UTC
    return m[7] == 'Z' || m[4] == null
        ? DateTime.utc(t[0], t[1], t[2], t[3], t[4], t[5])
        : DateTime(t[0], t[1], t[2], t[3], t[4], t[5]).toUtc();
  }

  static Map<String, dynamic>? _termin(Map<String, (String, String)> ev, bool istAufgabe) {
    final s = ev['DTSTART'];
    final start = s == null ? null : _lies(s.$2);
    if (start == null || ev['STATUS']?.$2.toUpperCase() == 'CANCELLED') return null;
    final ganz =
        s!.$1.toUpperCase().contains('VALUE=DATE') && !s.$1.toUpperCase().contains('DATE-TIME') || !s.$2.contains('T');
    var ende = ev['DTEND'] == null ? null : _lies(ev['DTEND']!.$2);
    if (ganz && ende != null) ende = DateTime.utc(ende.year, ende.month, ende.day - 1);
    var titel = _unesc(ev['SUMMARY']?.$2 ?? '(ohne Titel)');
    bool? erledigt;
    final m = RegExp(r'^([✓☐])\s*(.*)$', dotAll: true).firstMatch(titel);
    if (istAufgabe && m != null) {
      erledigt = m[1] == '✓';
      titel = m[2]!;
    }
    final ort = ev['LOCATION']?.$2, text = ev['DESCRIPTION']?.$2;
    return {
      'uid': ev['UID']?.$2 ?? '',
      'serie': ev.containsKey('RECURRENCE-ID') || ev.containsKey('RRULE'),
      'wiederholung': ev['RECURRENCE-ID']?.$2 ?? '',
      'titel': titel,
      'datum_zeit': start.toIso8601String(),
      'ende': ende?.toIso8601String(),
      'ganztaegig': ganz,
      'ort': ort == null ? null : _unesc(ort),
      'notizen': text == null ? null : _unesc(text),
      if (erledigt != null) 'erledigt': erledigt,
    };
  }

  // ---- Abgleich ----

  static String _neueUid() {
    final r = Random.secure();
    return '${List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}@personal-dashboard';
  }

  /// Gleicht in beide Richtungen ab. Wiederkehrende Termine kommen als einzelne Einträge herein und
  /// werden nicht zurückgeschrieben. shortcut: Serien bearbeiten Sie im Apple-Kalender selbst.
  Future<Map<String, int>> abgleichen() async {
    final z = await Zugang.laden();
    if (z.appleKalender.isEmpty) throw Exception('Der Apple-Kalender ist nicht verbunden.');
    final auth = _auth(z.appleId, z.applePasswort);
    final ordner = Uri.parse(z.appleKalender);
    var gesendet = 0, geholt = 0, geloescht = 0;
    final lokal = await SupabaseService.kalenderRoh();

    for (final r in lokal) {
      if (r['apple_serie'] == true) continue;
      final href = r['apple_href'] as String?;
      final uid = r['apple_uid'] as String? ?? _neueUid();
      final inhalt = ics(r, uid);
      final bild = _bild(inhalt);
      if (href != null && r['apple_bild'] == bild) continue;
      final ziel = href == null ? ordner.resolve('${uid.split('@').first}.ics') : ordner.resolve(href);
      final a = await _dav('PUT', ziel, auth, body: inhalt, kopf: {
        'Content-Type': 'text/calendar; charset=utf-8',
        if (href == null) 'If-None-Match': '*' else if (r['apple_etag'] != null) 'If-Match': r['apple_etag'] as String,
      });
      if (a.statusCode == 412) continue; // im Kalender geändert: die Fassung dort kommt gleich herein
      if (a.statusCode == 404 && href != null) {
        await SupabaseService.deleteCalendarItem(r['id'] as String);
        geloescht++;
        continue;
      }
      if (a.statusCode >= 300) throw Exception('Termin konnte nicht gespeichert werden (Fehler ${a.statusCode}).');
      final werte = {'apple_href': ziel.path, 'apple_uid': uid, 'apple_etag': a.headers['etag'], 'apple_bild': bild};
      r.addAll(werte);
      await SupabaseService.kalenderAendern(r['id'] as String, werte);
      gesendet++;
    }

    final jetzt = DateTime.now().toUtc();
    final von = jetzt.subtract(const Duration(days: 60)), bis = jetzt.add(const Duration(days: 365));
    final antwort = await _dav('REPORT', ordner, auth,
        kopf: {'Depth': '1'},
        body: '<?xml version="1.0"?><c:calendar-query xmlns:d="DAV:" xmlns:c="urn:ietf:params:xml:ns:caldav">'
            '<d:prop><d:getetag/><c:calendar-data><c:expand start="${_zeit(von)}" end="${_zeit(bis)}"/></c:calendar-data></d:prop>'
            '<c:filter><c:comp-filter name="VCALENDAR"><c:comp-filter name="VEVENT">'
            '<c:time-range start="${_zeit(von)}" end="${_zeit(bis)}"/></c:comp-filter></c:comp-filter></c:filter>'
            '</c:calendar-query>');
    if (antwort.statusCode != 207) throw Exception('Der Kalender antwortet mit Fehler ${antwort.statusCode}.');
    final schluessel = {
      for (final r in lokal)
        if (r['apple_href'] != null) '${r['apple_href']}#${r['apple_wiederholung'] ?? ''}': r
    };
    final gesehen = <String>{};
    for (final res in _alle(XmlDocument.parse(utf8.decode(antwort.bodyBytes)), 'response')) {
      final href = ordner.resolve(_text(res, 'href') ?? '').path;
      final etag = _text(res, 'getetag');
      final daten = _text(res, 'calendar-data');
      if (daten == null) continue;
      for (final t in termine(daten, istAufgabe: schluessel['$href#']?['typ'] == 'task')) {
        final key = '$href#${t['wiederholung']}';
        gesehen.add(key);
        final da = schluessel[key];
        if (da != null && da['apple_etag'] != null && da['apple_etag'] == etag) continue;
        final felder = {
          for (final f in ['titel', 'datum_zeit', 'ende', 'ganztaegig', 'ort', 'notizen', 'erledigt'])
            if (t.containsKey(f)) f: t[f]
        };
        final neu = {...?da, 'typ': da?['typ'] ?? 'event', 'erledigt': da?['erledigt'] ?? false, ...felder};
        final werte = {
          ...felder,
          'apple_href': href,
          'apple_uid': t['uid'],
          'apple_etag': etag,
          'apple_serie': t['serie'],
          'apple_wiederholung': t['wiederholung'],
          'apple_bild': _bild(ics(neu, t['uid'] as String)),
        };
        if (da == null) {
          await SupabaseService.kalenderAnlegen({'typ': 'event', 'erledigt': false, ...werte});
        } else {
          final gleich = felder.entries.every((e) => '${da[e.key]}' == '${e.value}');
          await SupabaseService.kalenderAendern(da['id'] as String, werte);
          if (gleich) continue;
        }
        geholt++;
      }
    }
    // im Apple-Kalender gelöscht: nur Einträge im abgefragten Zeitraum, sonst fehlen sie nur in der Antwort
    for (final e in schluessel.entries) {
      final d = DateTime.tryParse(e.value['datum_zeit'] as String? ?? '');
      if (gesehen.contains(e.key) || d == null || d.isBefore(von) || d.isAfter(bis)) continue;
      await SupabaseService.deleteCalendarItem(e.value['id'] as String);
      geloescht++;
    }
    return {'pushed': gesendet, 'pulled': geholt, 'deleted': geloescht};
  }

  /// Ohne DTSTAMP, damit sich das Bild nur bei echten Änderungen unterscheidet.
  static String _bild(String ics) => ics.replaceAll(RegExp(r'DTSTAMP:[^\r\n]*\r\n'), '');

  /// Löscht den Termin auch im Apple-Kalender, falls er dort liegt.
  Future<void> loesche(String kalenderId) async {
    final z = await Zugang.laden();
    if (z.appleKalender.isEmpty) return;
    final r = (await SupabaseService.kalenderRoh()).where((r) => r['id'] == kalenderId).firstOrNull;
    final href = r?['apple_href'] as String?;
    if (href == null || r!['apple_serie'] == true) return;
    final a = await _dav('DELETE', Uri.parse(z.appleKalender).resolve(href), _auth(z.appleId, z.applePasswort));
    if (a.statusCode >= 300 && a.statusCode != 404) throw Exception('Löschen im Apple-Kalender fehlgeschlagen.');
  }
}
