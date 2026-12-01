import 'dart:convert';

import 'package:http/http.dart' as http;

import 'sync_folder_stub.dart' if (dart.library.io) 'sync_folder_io.dart' as folder;

/// Ort, an dem der abgeglichene Stand liegt. Gibt Text zurück, der Abgleich kümmert sich um Zusammenführen und Verschlüsseln.
abstract class SyncTransport {
  /// Aktueller Inhalt oder null, wenn noch nichts liegt.
  Future<String?> download();

  /// Schreibt den Inhalt. Gibt false zurück, wenn zwischenzeitlich jemand anderes geschrieben hat (dann neu abgleichen).
  Future<bool> upload(String inhalt);
}

SyncTransport ordnerTransport(String pfad) => folder.create(pfad);

/// WebDAV (Nextcloud, ownCloud, viele NAS). [url] ist der Ordner, die Datei heißt immer gleich.
class WebDavTransport implements SyncTransport {
  WebDavTransport(this.url, this.benutzer, this.passwort, {http.Client? client})
      : _client = client ?? http.Client();

  final String url;
  final String benutzer;
  final String passwort;
  final http.Client _client;
  String? _etag;

  static const dateiname = 'personal_dashboard_sync.json';

  Uri get _uri => Uri.parse('${url.endsWith('/') ? url : '$url/'}$dateiname');

  Map<String, String> get _auth => {
        'Authorization': 'Basic ${base64.encode(utf8.encode('$benutzer:$passwort'))}',
      };

  @override
  Future<String?> download() async {
    final r = await _client.get(_uri, headers: _auth);
    if (r.statusCode == 404) {
      _etag = null;
      return null;
    }
    if (r.statusCode == 401 || r.statusCode == 403) {
      throw Exception('Anmeldung am Server abgelehnt. Prüfen Sie Benutzer und Passwort.');
    }
    if (r.statusCode != 200) throw Exception('Server antwortet mit Fehler ${r.statusCode}.');
    _etag = r.headers['etag'];
    return utf8.decode(r.bodyBytes);
  }

  @override
  Future<bool> upload(String inhalt) async {
    final headers = {
      ..._auth,
      'Content-Type': 'application/json; charset=utf-8',
      // Nur schreiben, wenn sich die Datei seit dem Lesen nicht geändert hat
      if (_etag != null) 'If-Match': _etag! else 'If-None-Match': '*',
    };
    final r = await _client.put(_uri, headers: headers, body: utf8.encode(inhalt));
    if (r.statusCode == 412) return false;
    if (r.statusCode == 401 || r.statusCode == 403) {
      throw Exception('Anmeldung am Server abgelehnt. Prüfen Sie Benutzer und Passwort.');
    }
    if (r.statusCode < 200 || r.statusCode >= 300) {
      throw Exception('Hochladen fehlgeschlagen (Fehler ${r.statusCode}).');
    }
    _etag = r.headers['etag'];
    return true;
  }
}
