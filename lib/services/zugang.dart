import 'dart:convert';

import 'local_db.dart';
import 'local_persistence_stub.dart'
    if (dart.library.io) 'local_persistence_io.dart' as persist;

/// Eigene Zugangsschlüssel der lokalen App. Sie bleiben auf diesem Gerät und werden nicht abgeglichen.
/// shortcut: unverschlüsselt in der Programmdaten-Datei; für höhere Ansprüche den Schlüsselbund nutzen.
class Zugang {
  Zugang({this.groq = '', this.instagram = '', this.instagramAm});

  final String groq;
  final String instagram;

  /// Wann das Instagram-Token zuletzt verlängert wurde.
  final DateTime? instagramAm;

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
    return _cache = Zugang(
      groq: j['groq'] as String? ?? '',
      instagram: j['instagram'] as String? ?? '',
      instagramAm: DateTime.tryParse(j['instagram_am'] as String? ?? ''),
    );
  }

  static Future<void> speichern(Zugang z) async {
    _cache = z;
    await _speicher.save(jsonEncode({
      if (z.groq.isNotEmpty) 'groq': z.groq,
      if (z.instagram.isNotEmpty) 'instagram': z.instagram,
      if (z.instagramAm != null) 'instagram_am': z.instagramAm!.toIso8601String(),
    }));
  }

  static Future<void> loeschen() async {
    await speichern(Zugang());
    await speichern(Zugang()); // auch die Sicherungskopie leeren
  }
}
