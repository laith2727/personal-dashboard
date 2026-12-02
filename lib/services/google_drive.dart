import 'dart:convert';

import 'package:http/http.dart' as http;

import 'google_direkt.dart';
import 'nextcloud.dart';
import 'speicherziel.dart';

/// Google Drive mit dem eigenen Google-Zugang. Mit dem Recht `drive.file` sieht die App
/// nur Dateien, die sie selbst angelegt hat. Passwort und Ablaufdatum bietet Drive für solche Links nicht.
class GoogleDrive implements Speicherziel {
  GoogleDrive(
      {http.Client? client,
      Future<Map<String, String>> Function(http.Client)? anmeldung})
      : _c = client ?? http.Client(),
        _anmeldung = anmeldung ?? GoogleDirekt.kopf;

  static const _api = 'https://www.googleapis.com/drive/v3/files';
  static const _ordnerTyp = 'application/vnd.google-apps.folder';
  static const wurzel = 'Galerien (Personal Dashboard)';

  /// Vorsatz der Freigabe-Kennung, damit die App beim Löschen die richtige Cloud fragt.
  static const kennung = 'drive:';

  final http.Client _c;
  final Future<Map<String, String>> Function(http.Client) _anmeldung;
  Map<String, String>? _kopfAlt;
  DateTime _bis = DateTime(0);

  /// Der Zugriffsschlüssel gilt eine Stunde; bei vielen Dateien nicht jedes Mal neu holen.
  Future<Map<String, String>> _kopf() async {
    if (_kopfAlt == null || DateTime.now().isAfter(_bis)) {
      _kopfAlt = await _anmeldung(_c);
      _bis = DateTime.now().add(const Duration(minutes: 45));
    }
    return _kopfAlt!;
  }

  static Never _fehler(int status, String antwort) {
    var m = '';
    try {
      m = '${((jsonDecode(antwort) as Map)['error'] as Map?)?['message'] ?? ''}';
    } catch (_) {}
    final t = m.toLowerCase();
    if (t.contains('insufficient'))
      throw Exception(
          'Die App darf noch nicht in Google Drive schreiben. Verbinden Sie Google Drive neu und setzen Sie dabei den Haken für Drive.');
    if (t.contains('has not been used') || t.contains('is disabled'))
      throw Exception(
          'Aktivieren Sie in Ihrem Google-Cloud-Projekt die „Google Drive API“ und warten Sie einige Minuten.');
    if (t.contains('quota'))
      throw Exception(
          'In Google Drive ist kein Platz mehr oder die Mengengrenze ist erreicht.');
    throw Exception(m.isEmpty
        ? 'Google Drive antwortet mit Fehler $status.'
        : 'Google Drive: $m');
  }

  Map _lies(http.Response r) {
    if (r.statusCode >= 300) _fehler(r.statusCode, r.body);
    return r.bodyBytes.isEmpty
        ? const {}
        : jsonDecode(utf8.decode(r.bodyBytes)) as Map;
  }

  Future<String> _neuerOrdner(String name, [String? in_]) async =>
      _lies(await _c.post(Uri.parse(_api),
          headers: await _kopf(),
          body: jsonEncode({
            'name': name,
            'mimeType': _ordnerTyp,
            if (in_ != null) 'parents': [in_]
          })))['id'] as String;

  @override
  Future<String> galerieOrdner(String titel, DateTime jetzt) async {
    final suche = _lies(await _c.get(
        Uri.parse(_api).replace(queryParameters: {
          'q':
              "name = '$wurzel' and mimeType = '$_ordnerTyp' and trashed = false",
          'fields': 'files(id)'
        }),
        headers: await _kopf()));
    final oben =
        ((suche['files'] as List?)?.firstOrNull as Map?)?['id'] as String? ??
            await _neuerOrdner(wurzel);
    return _neuerOrdner(
        '${Nextcloud.name(titel)} ${jetzt.day}.${jetzt.month}.${jetzt.year}',
        oben);
  }

  static String dateityp(String name) =>
      switch (name.toLowerCase().split('.').last) {
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        'heic' => 'image/heic',
        'tif' || 'tiff' => 'image/tiff',
        'mp4' => 'video/mp4',
        'mov' => 'video/quicktime',
        'pdf' => 'application/pdf',
        'zip' => 'application/zip',
        _ => 'application/octet-stream',
      };

  @override
  Future<void> lade(
      String ordner, String datei, Stream<List<int>> inhalt, int laenge) async {
    // erst die Beschreibung anmelden, dann den Inhalt als Strom senden (auch für große Videos)
    final start = await _c.post(
        Uri.parse(
            'https://www.googleapis.com/upload/drive/v3/files?uploadType=resumable'),
        headers: {
          ...await _kopf(),
          'X-Upload-Content-Type': dateityp(datei),
          'X-Upload-Content-Length': '$laenge'
        },
        body: jsonEncode({
          'name': Nextcloud.name(datei),
          'parents': [ordner]
        }));
    final ziel = start.headers['location'];
    if (start.statusCode != 200 || ziel == null)
      _fehler(start.statusCode, start.body);
    final u = Uri.parse(ziel);
    if (u.scheme != 'https' || !u.host.endsWith('.googleapis.com'))
      throw Exception('Unerwartete Upload-Adresse von Google.');
    final r = http.StreamedRequest('PUT', u)
      ..headers['Content-Type'] = dateityp(datei)
      ..contentLength = laenge;
    final antwort = _c.send(r);
    await r.sink.addStream(inhalt);
    await r.sink.close();
    final fertig = await antwort;
    if (fertig.statusCode != 200 && fertig.statusCode != 201)
      _fehler(fertig.statusCode, await fertig.stream.bytesToString());
  }

  @override
  Future<(String, String)> teile(String ordner,
      {String passwort = '', DateTime? ablauf}) async {
    if (passwort.isNotEmpty || ablauf != null)
      throw Exception(
          'Google Drive bietet für Links kein Passwort und kein Ablaufdatum.');
    _lies(await _c.post(Uri.parse('$_api/$ordner/permissions'),
        headers: await _kopf(),
        body: jsonEncode({'role': 'reader', 'type': 'anyone'})));
    final d = _lies(await _c.get(Uri.parse('$_api/$ordner?fields=webViewLink'),
        headers: await _kopf()));
    return (
      d['webViewLink'] as String? ??
          'https://drive.google.com/drive/folders/$ordner',
      '$kennung$ordner'
    );
  }

  @override
  Future<void> sperre(String freigabe) async {
    final id = Uri.encodeComponent(freigabe.replaceFirst(kennung, ''));
    final r = await _c.delete(Uri.parse('$_api/$id/permissions/anyoneWithLink'),
        headers: await _kopf());
    if (r.statusCode >= 300 && r.statusCode != 404)
      _fehler(r.statusCode, r.body);
  }
}
