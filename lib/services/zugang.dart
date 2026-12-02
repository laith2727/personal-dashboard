import 'dart:convert';

import 'local_db.dart';
import 'local_persistence_stub.dart'
    if (dart.library.io) 'local_persistence_io.dart' as persist;

/// Eigene Zugänge der lokalen App. Sie bleiben auf diesem Gerät und werden nicht abgeglichen.
/// shortcut: unverschlüsselt in der Programmdaten-Datei; für höhere Ansprüche den Schlüsselbund nutzen.
class Zugang {
  Zugang([Map<String, String> werte = const {}]) : _w = {...werte}..removeWhere((_, v) => v.isEmpty);

  final Map<String, String> _w;

  String get groq => _w['groq'] ?? '';
  String get instagram => _w['instagram'] ?? '';
  DateTime? get instagramAm => DateTime.tryParse(_w['instagram_am'] ?? '');
  String get googleId => _w['google_id'] ?? '';
  String get googleGeheimnis => _w['google_geheimnis'] ?? '';

  /// Dauer-Token der Google-Anmeldung; leer, wenn nicht verbunden.
  String get googleToken => _w['google_token'] ?? '';
  String get googleMail => _w['google_mail'] ?? '';
  String get googleAbgleich => _w['google_abgleich'] ?? '';

  Map<String, String> get werte => {..._w};

  /// Kopie mit geänderten Werten; ein leerer Text entfernt den Wert.
  Zugang mit(Map<String, String> neu) => Zugang({..._w, ...neu});

  static LocalPersistence? _ablage;
  static LocalPersistence get _speicher => _ablage ??= persist.createPersistence('zugang.json');
  static Zugang? _cache;

  /// Für Tests: eigener Speicher.
  static set speicher(LocalPersistence p) {
    _ablage = p;
    _cache = null;
  }

  static Future<Zugang> laden() async {
    if (_cache != null) return _cache!;
    final roh = await _speicher.load();
    final j = roh == null ? const <String, dynamic>{} : jsonDecode(roh) as Map<String, dynamic>;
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
