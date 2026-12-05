import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;

import '../config/betrieb.dart';

import 'local_db.dart';
import 'local_persistence_stub.dart'
    if (dart.library.io) 'local_persistence_io.dart' as persist;

/// Eigene Zugänge dieses Geräts (im Browser: dieses Browsers). Der Abgleich nimmt sie mit, siehe `mitZugaengen`.
/// shortcut: unverschlüsselt in der Programmdaten-Datei; für höhere Ansprüche den Schlüsselbund nutzen.
class Zugang {
  Zugang([Map<String, String> werte = const {}])
      : _w = {...werte}..removeWhere((_, v) => v.isEmpty);

  final Map<String, String> _w;

  String get groq => _w['groq'] ?? '';

  /// Gewählter KI-Anbieter (siehe `KiAnbieter`), je Anbieter eigener Schlüssel und eigenes Modell.
  String get kiAnbieter => _w['ki_anbieter'] ?? 'groq';
  String kiSchluessel(String anbieter) =>
      _w[anbieter == 'groq' ? 'groq' : 'ki_schluessel_$anbieter'] ?? '';
  String kiModell(String anbieter) => _w['ki_modell_$anbieter'] ?? '';
  String get kiAdresse => _w['ki_adresse'] ?? '';

  /// Sollen auch Termine, Projekte und Finanzen an die KI gehen?
  bool get kiGeschaeft => _w['ki_geschaeft'] == '1';

  /// Darf die Google-Anmeldung auch in Drive schreiben?
  bool get googleDrive => googleToken.isNotEmpty && _w['google_drive'] == '1';

  /// Eigener, auf die Web-Adresse beschränkter API-Schlüssel; damit bekommen Drive-Galerien eine eigene Seite.
  String get googleApiSchluessel => _w['google_api_key'] ?? '';

  /// Eigene Nextcloud für Galerien (App-Passwort).
  String get cloudAdresse => _w['cloud_adresse'] ?? '';
  String get cloudNutzer => _w['cloud_nutzer'] ?? '';
  String get cloudPasswort => _w['cloud_passwort'] ?? '';

  /// Apple-Kalender oder anderer CalDAV-Kalender (app-spezifisches Passwort).
  String get appleServer => _w['apple_server'] ?? '';
  String get appleId => _w['apple_id'] ?? '';
  String get applePasswort => _w['apple_passwort'] ?? '';
  String get appleKalender => _w['apple_kalender'] ?? '';
  String get appleKalenderName => _w['apple_kalender_name'] ?? '';

  bool get erinnerungen => _w['erinnerungen'] == '1';

  String get instagram => _w['instagram'] ?? '';
  DateTime? get instagramAm => DateTime.tryParse(_w['instagram_am'] ?? '');
  /// Der eigene Google-Zugang, sonst der des Betreibers.
  String get googleId => eigenerGoogle ? _w['google_id']! : betreiberGoogle.id;
  String get googleGeheimnis => eigenerGoogle ? _w['google_geheimnis'] ?? '' : betreiberGoogle.geheimnis;
  bool get eigenerGoogle => (_w['google_id'] ?? '').isNotEmpty;

  /// Aus dem Build; in Tests überschreibbar.
  static ({String id, String geheimnis}) betreiberGoogle = kIsWeb
      ? (id: Betrieb.googleWebId, geheimnis: '')
      : vollstaendig(Betrieb.googleId, Betrieb.googleGeheimnis);

  /// Installierte Apps brauchen ID und Schlüssel; fehlt eines, gibt es keinen Zugang des Betreibers.
  static ({String id, String geheimnis}) vollstaendig(String id, String geheimnis) =>
      id.isEmpty || geheimnis.isEmpty ? (id: '', geheimnis: '') : (id: id, geheimnis: geheimnis);

  /// Im Browser: Client-ID vom Typ „Webanwendung“ und der Zugang der laufenden Anmeldung (gilt etwa eine Stunde).
  String get googleWebId => _w['google_web_id'] ?? '';
  String get googleWebToken => _w['google_web_token'] ?? '';
  DateTime? get googleWebBis => DateTime.tryParse(_w['google_web_bis'] ?? '');

  /// Darf die Google-Anmeldung den App-Bereich in Drive nutzen?
  bool get googleAppDaten => googleToken.isNotEmpty && _w['google_appdata'] == '1';

  /// Dauer-Token der Google-Anmeldung; leer, wenn nicht verbunden.
  String get googleToken => _w['google_token'] ?? '';
  String get googleMail => _w['google_mail'] ?? '';
  String get googleAbgleich => _w['google_abgleich'] ?? '';

  Map<String, String> get werte => {..._w};

  /// Kopie mit geänderten Werten; ein leerer Text entfernt den Wert.
  Zugang mit(Map<String, String> neu) => Zugang({..._w, ...neu});

  /// Online: Kennung des angemeldeten Kontos, damit sich Konten im selben Browser keine Schlüssel teilen.
  static String Function() konto = () => '';

  static LocalPersistence? _ablage;
  static String _fuer = '';
  static LocalPersistence get _speicher {
    final k = konto();
    if (k != _fuer) {
      _fuer = k;
      _ablage = null;
      _cache = null;
    }
    return _ablage ??= persist.createPersistence(k.isEmpty ? 'zugang.json' : 'zugang_$k.json');
  }

  static Zugang? _cache;

  /// Hat der Nutzer für den gewählten KI-Anbieter etwas Eigenes hinterlegt?
  bool get eigeneKi => kiAnbieter == 'eigen' ? kiAdresse.isNotEmpty : kiSchluessel(kiAnbieter).isNotEmpty;

  /// Für Tests: eigener Speicher.
  static set speicher(LocalPersistence p) {
    _ablage = p;
    _cache = null;
  }

  static Future<Zugang> laden() async {
    final ablage = _speicher; // verwirft den Zwischenspeicher bei Kontowechsel
    if (_cache != null) return _cache!;
    final roh = await ablage.load();
    final j = roh == null
        ? const <String, dynamic>{}
        : jsonDecode(roh) as Map<String, dynamic>;
    return _cache = Zugang({for (final e in j.entries) e.key: '${e.value}'});
  }

  static Future<void> speichern(Zugang z) async {
    _cache = z;
    await _speicher.save(jsonEncode(z._w));
  }

  static Future<void> loeschen() async {
    await speichern(Zugang());
    await speichern(Zugang()); // auch die Sicherungskopie leeren
  }
}
