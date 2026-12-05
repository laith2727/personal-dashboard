import 'dart:convert';

import '../config/betrieb.dart';
import 'edge_api.dart';
import 'local_db.dart';
import 'supabase_service.dart';
import 'sync_crypto.dart';
import 'zugang.dart';

/// Gilt nur für dieses Gerät und wandert nie mit.
const _nurHier = {'google_token', 'google_mail', 'google_abgleich', 'google_drive', 'google_appdata', 'google_web_token', 'google_web_bis', 'erinnerungen', 'instagram_am'};

/// Legt die Schlüssel verschlüsselt zu den Daten; so kommen sie über jeden Abgleich auf andere Geräte.
Future<void> zugaengeAblegen(String passphrase) async {
  if (passphrase.length < 8) throw Exception('Die Passphrase braucht mindestens 8 Zeichen.');
  final werte = (await Zugang.laden()).werte..removeWhere((k, _) => _nurHier.contains(k));
  if (werte.isEmpty) throw Exception('Es sind keine Schlüssel eingetragen.');
  final blob = await SyncCrypto(passphrase).verschluesseln(jsonEncode(werte));
  final alt = (await SupabaseService.getExtras('zugaenge')).lastOrNull;
  await SupabaseService.saveExtra('zugaenge', {'blob': blob, 'am': DateTime.now().toUtc().toIso8601String()},
      id: alt?.id ?? '');
}

/// Holt die abgelegten Schlüssel; vorhandene Eingaben werden von den geholten ersetzt.
Future<void> zugaengeHolen(String passphrase) async {
  final alle = await SupabaseService.getExtras('zugaenge')
    ..sort((a, b) => a.text('am').compareTo(b.text('am')));
  if (alle.isEmpty) {
    throw Exception('Es sind noch keine Schlüssel abgelegt. Wählen Sie auf dem anderen Gerät „Verschlüsselt ablegen“.');
  }
  final klar = await SyncCrypto(passphrase).entschluesseln(alle.last.text('blob'));
  final werte = {for (final e in (jsonDecode(klar) as Map).entries) '${e.key}': '${e.value}'}
    ..removeWhere((k, _) => _nurHier.contains(k));
  // im Web gehört das Instagram-Token auf den Server, nicht in den Browser
  final token = Betrieb.lokal ? null : werte.remove('instagram');
  await Zugang.speichern((await Zugang.laden()).mit(werte));
  if (token != null && token.isNotEmpty) await EdgeApi.instagramToken(token);
}

/// Gehört beim laufenden Abgleich nicht mit: die Anmeldung des Geräts und der Google-Zugang, mit dem sie erteilt wurde
/// (den übernimmt das Konto auf neue Geräte; ein fremder würde die Anmeldung ungültig machen).
final _nichtAbgleichen = {..._nurHier, 'google_id', 'google_geheimnis', 'google_web_id'}..remove('instagram_am')..remove('erinnerungen');

/// Gleicht [lauf] ab und nimmt dabei die Schlüssel mit. Ohne [erlaubt] (unverschlüsselter Ordner oder Server)
/// verlassen sie das Gerät nicht.
Future<void> mitZugaengen(LocalDb db, Future<void> Function() lauf, {required bool erlaubt}) async {
  if (!erlaubt) {
    await db.vergissSchluessel();
    return lauf();
  }
  Map<String, String> eigene(Zugang z) => z.werte..removeWhere((k, _) => _nichtAbgleichen.contains(k));
  final vorher = eigene(await Zugang.laden());
  await db.merkeSchluessel(vorher);
  await lauf();
  final jetzt = await Zugang.laden();
  final neu = (await db.schluessel())
    // während des Abgleichs Geändertes bleibt; der nächste Lauf nimmt es mit
    ..removeWhere((k, v) => _nichtAbgleichen.contains(k) || (jetzt.werte[k] ?? '') != (vorher[k] ?? '') || (jetzt.werte[k] ?? '') == v);
  if (neu.isNotEmpty) await Zugang.speichern(jetzt.mit(neu));
}
