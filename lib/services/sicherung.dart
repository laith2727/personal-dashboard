import 'dart:convert';

import 'abgleich.dart';
import 'local_db.dart';
import 'sync_crypto.dart';
import 'zugang.dart';

/// Sicherung der lokalen App zum Wiederherstellen, etwa nach einer Neuinstallation.
/// Mit Passphrase wird alles verschlüsselt, und die Zugänge (Schlüssel, Abgleich) sind enthalten.
/// Ohne Passphrase enthält die Datei nur die Daten: Schlüssel werden nie unverschlüsselt geschrieben.
class Sicherung {
  Sicherung._();

  static Future<String> erstellen(String passphrase, {AbgleichEinstellung? abgleich}) async {
    final daten = jsonDecode(await LocalDb.instance.exportJson()) as Map<String, dynamic>;
    if (passphrase.isEmpty) return const JsonEncoder.withIndent('  ').convert(daten);
    if (passphrase.length < 8) throw const FormatException('Die Passphrase braucht mindestens 8 Zeichen.');
    return SyncCrypto(passphrase).verschluesseln(jsonEncode({
      'pd_sicherung': 1,
      'daten': daten,
      'zugang': (await Zugang.laden()).werte,
      if (abgleich != null) 'abgleich': abgleich.toJson(),
    }));
  }

  static bool verschluesselt(String text) => SyncCrypto.istVerschluesselt(text);

  /// Liest Sicherungen dieser App (mit und ohne Verschlüsselung) und den Export der Online-Version ein.
  /// Gibt die Zahl der Einträge und die enthaltene Abgleich-Einstellung zurück.
  static Future<({int eintraege, AbgleichEinstellung? abgleich})> einlesen(String text, [String passphrase = '']) async {
    if (!verschluesselt(text)) return (eintraege: await LocalDb.instance.importJson(text), abgleich: null);
    final s = jsonDecode(await SyncCrypto(passphrase).entschluesseln(text)) as Map<String, dynamic>;
    if (s['pd_sicherung'] != 1) throw const FormatException('Das ist keine Sicherung dieser App.');
    final zugang = Zugang({for (final e in (s['zugang'] as Map).entries) '${e.key}': '${e.value}'});
    var anzahl = 0;
    try {
      anzahl = await LocalDb.instance.importJson(jsonEncode(s['daten']));
    } on FormatException {
      if (zugang.werte.isEmpty) rethrow; // eine Sicherung nur mit Zugängen ist gültig
    }
    if (zugang.werte.isNotEmpty) await Zugang.speichern((await Zugang.laden()).mit(zugang.werte));
    final a = s['abgleich'] as Map<String, dynamic>?;
    return (eintraege: anzahl, abgleich: a == null ? null : AbgleichEinstellung.fromJson(a));
  }
}
