import 'dart:convert';

import 'package:http/http.dart' as http;

import 'speicherziel.dart';

/// Eigene Nextcloud (oder ownCloud): Dateien hochladen und einen öffentlichen Link anlegen.
/// Anmeldung mit einem App-Passwort, nur über https.
class Nextcloud implements Speicherziel {
  Nextcloud(String adresse, this.nutzer, this.passwort, {http.Client? client})
      : basis = pruefe(adresse),
        _c = client ?? http.Client();

  final String basis, nutzer, passwort;
  final http.Client _c;

  static const wurzel = 'Galerien';

  /// Basisadresse ohne Schrägstrich am Ende; auch eine kopierte WebDAV-Adresse wird gekürzt.
  static String pruefe(String adresse) {
    var t = adresse.trim();
    if (t.isNotEmpty && !t.contains('://')) t = 'https://$t';
    final u = Uri.tryParse(t);
    if (u == null || u.scheme != 'https' || u.host.isEmpty) {
      throw Exception('Bitte die Adresse Ihrer Cloud mit https angeben.');
    }
    return t
        .replaceFirst(RegExp(r'/(remote\.php|index\.php|apps/).*$'), '')
        .replaceAll(RegExp(r'/+$'), '');
  }

  /// Datei- oder Ordnername ohne Pfadzeichen.
  static String name(String s) {
    final t = s
        .replaceAll(RegExp(r'[\\/:*?"<>|#%\x00-\x1F]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .replaceFirst(RegExp(r'^\.+'), '');
    return t.isEmpty ? 'Datei' : t;
  }

  Map<String, String> get _kopf => {
        'Authorization':
            'Basic ${base64Encode(utf8.encode('$nutzer:$passwort'))}'
      };

  Uri _dav(List<String> teile) {
    final b = Uri.parse(basis);
    return b.replace(pathSegments: [
      ...b.pathSegments.where((s) => s.isNotEmpty),
      'remote.php',
      'dav',
      'files',
      nutzer,
      ...teile
    ]);
  }

  Uri _shares([String? id]) => Uri.parse(
      '$basis/ocs/v2.php/apps/files_sharing/api/v1/shares${id == null ? '' : '/$id'}?format=json');

  Never _fehler(int status) => throw Exception(status == 401
      ? 'Die Cloud hat Benutzername oder App-Passwort abgelehnt.'
      : status == 507
          ? 'In der Cloud ist kein Platz mehr.'
          : 'Die Cloud antwortet mit Fehler $status.');

  Future<void> _ordner(List<String> teile) async {
    final r = http.Request('MKCOL', _dav(teile))..headers.addAll(_kopf);
    final status = (await _c.send(r)).statusCode;
    if (status != 201 && status != 405) _fehler(status); // 405: gibt es schon
  }

  /// Prüft Adresse und Zugang.
  Future<void> teste() => _ordner([wurzel]);

  /// Legt den Ordner einer Galerie an und gibt seinen Namen zurück.
  @override
  Future<String> galerieOrdner(String titel, DateTime jetzt) async {
    await _ordner([wurzel]);
    final ordner = '${name(titel)} ${jetzt.millisecondsSinceEpoch ~/ 1000}';
    await _ordner([wurzel, ordner]);
    return ordner;
  }

  @override
  Future<void> lade(
      String ordner, String datei, Stream<List<int>> inhalt, int laenge) async {
    final r = http.StreamedRequest('PUT', _dav([wurzel, ordner, name(datei)]))
      ..headers.addAll(_kopf)
      ..contentLength = laenge;
    final antwort = _c.send(r);
    await r.sink.addStream(inhalt);
    await r.sink.close();
    final status = (await antwort).statusCode;
    if (status != 201 && status != 204) _fehler(status);
  }

  /// Öffentlicher Nur-Lese-Link auf den Galerie-Ordner. Gibt (Link, Kennung der Freigabe) zurück.
  @override
  Future<(String, String)> teile(String ordner,
      {String passwort = '', DateTime? ablauf}) async {
    final r = await _c.post(_shares(), headers: {
      ..._kopf,
      'OCS-APIRequest': 'true'
    }, body: {
      'path': '/$wurzel/$ordner',
      'shareType': '3',
      'permissions': '1',
      if (passwort.isNotEmpty) 'password': passwort,
      if (ablauf != null)
        'expireDate': ablauf.toIso8601String().substring(0, 10),
    });
    Map? ocs;
    try {
      ocs = (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['ocs'] as Map?;
    } catch (_) {}
    final daten = ocs?['data'];
    if (daten is Map && daten['url'] != null)
      return ('${daten['url']}', '${daten['id']}');
    final meldung = '${(ocs?['meta'] as Map?)?['message'] ?? ''}';
    if (meldung.isNotEmpty && r.statusCode != 401)
      throw Exception('Die Cloud lehnt die Freigabe ab: $meldung');
    _fehler(r.statusCode);
  }

  /// Zieht den Link zurück. Die Dateien bleiben in der Cloud.
  @override
  Future<void> sperre(String freigabe) async {
    final r = await _c.delete(_shares(freigabe),
        headers: {..._kopf, 'OCS-APIRequest': 'true'});
    if (r.statusCode != 200 && r.statusCode != 404) _fehler(r.statusCode);
  }
}
