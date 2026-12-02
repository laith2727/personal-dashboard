import 'dart:convert';

import 'package:http/http.dart' as http;

import 'google_direkt.dart';
import 'sync_transport.dart';

/// Abgleich-Datei im versteckten App-Bereich von Google Drive (`drive.appdata`):
/// die App sieht nichts anderes im Drive, und der Nutzer kann die Datei nicht versehentlich verschieben.
class GoogleDriveAbgleich implements SyncTransport {
  GoogleDriveAbgleich({http.Client? client, Future<Map<String, String>> Function(http.Client)? anmeldung})
      : _c = client ?? http.Client(),
        _anmeldung = anmeldung ?? GoogleDirekt.kopf;

  final http.Client _c;
  final Future<Map<String, String>> Function(http.Client) _anmeldung;
  Map<String, String> _kopf = const {};
  String? _id, _version;

  static const _api = 'https://www.googleapis.com/drive/v3/files';
  static const _hoch = 'https://www.googleapis.com/upload/drive/v3/files';

  Never _fehler(http.Response r) {
    var m = '';
    try {
      m = '${((jsonDecode(r.body) as Map)['error'] as Map?)?['message'] ?? ''}';
    } catch (_) {}
    if (m.toLowerCase().contains('insufficient')) {
      throw Exception('Die App darf Google Drive noch nicht nutzen. Melden Sie sich neu an und setzen Sie den Haken für Drive.');
    }
    throw Exception(m.isEmpty ? 'Google Drive antwortet mit Fehler ${r.statusCode}.' : 'Google Drive: $m');
  }

  /// Die älteste Datei gilt: legen zwei Geräte gleichzeitig eine an, finden beide später dieselbe.
  Future<Map?> _suche() async {
    final r = await _c.get(
        Uri.parse(_api).replace(queryParameters: {
          'spaces': 'appDataFolder',
          'q': "name = '${WebDavTransport.dateiname}' and trashed = false",
          'orderBy': 'createdTime',
          'fields': 'files(id,version)',
        }),
        headers: _kopf);
    if (r.statusCode != 200) _fehler(r);
    return ((jsonDecode(r.body) as Map)['files'] as List?)?.firstOrNull as Map?;
  }

  @override
  Future<String?> download() async {
    _kopf = await _anmeldung(_c);
    final f = await _suche();
    _id = f?['id'] as String?;
    _version = f?['version']?.toString();
    if (_id == null) return null;
    final r = await _c.get(Uri.parse('$_api/$_id?alt=media'), headers: _kopf);
    if (r.statusCode != 200) _fehler(r);
    return utf8.decode(r.bodyBytes);
  }

  /// shortcut: Drive kennt kein „nur wenn unverändert“; zwischen Prüfen und Schreiben bleibt ein kleines Fenster.
  /// Verlorenes bringt der nächste Abgleich des anderen Geräts zurück, weil er wieder zusammenführt.
  @override
  Future<bool> upload(String inhalt) async {
    final f = await _suche();
    if (f?['id'] != _id || f?['version']?.toString() != _version) return false;
    final http.Response r;
    if (_id == null) {
      const g = 'pd-abgleich';
      r = await _c.post(Uri.parse('$_hoch?uploadType=multipart'),
          headers: {..._kopf, 'Content-Type': 'multipart/related; boundary=$g'},
          body: utf8.encode('--$g\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n'
              '${jsonEncode({'name': WebDavTransport.dateiname, 'parents': ['appDataFolder']})}\r\n'
              '--$g\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n$inhalt\r\n--$g--'));
    } else {
      r = await _c.patch(Uri.parse('$_hoch/$_id?uploadType=media'),
          headers: {..._kopf, 'Content-Type': 'application/json; charset=UTF-8'}, body: utf8.encode(inhalt));
    }
    if (r.statusCode >= 300) _fehler(r);
    return true;
  }
}
