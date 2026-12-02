import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/betrieb.dart';
import 'abgleich.dart';
import 'edge_api.dart';
import 'local_db.dart';
import 'local_persistence_stub.dart' if (dart.library.io) 'local_persistence_io.dart' as persist;
import 'zugang.dart';

/// Konto der App mit Gerätespeicher: Anmeldung und Einstellungen über Supabase, die Daten beim Nutzer.
/// Jedes Konto bekommt auf dem Gerät eigene Dateien, damit sich zwei Konten nichts teilen.
class KontoSitzung {
  KontoSitzung._();

  static String _kennung = '';
  static String get kennung => _kennung;

  /// Diese Kennungen sind nicht geheim und helfen beim Einrichten weiterer Geräte.
  static const _mitnehmen = [
    'google_id', 'google_geheimnis', 'google_web_id', 'tiktok_key', 'apple_server', 'apple_id', //
    'apple_kalender', 'apple_kalender_name', 'youtube_kanal', 'ki_anbieter', 'cloud_adresse', 'cloud_nutzer',
  ];

  static User? get nutzer => Betrieb.konto ? Supabase.instance.client.auth.currentUser : null;

  /// Nach der Anmeldung: Dateien dieses Kontos öffnen, Einstellungen holen, beim ersten Mal frühere Kontodaten übernehmen.
  static Future<void> oeffnen() async {
    final u = nutzer;
    if (u == null) return;
    _kennung = u.id;
    LocalDb.instance = LocalDb(persist.createPersistence('personal_dashboard_daten_${u.id}.json'));
    Zugang.konto = () => _kennung;
    await Abgleich.instance.kontoGewechselt('_${u.id}');
    try {
      final r = await Supabase.instance.client.from('konto_daten').select('daten').maybeSingle();
      final d = (r?['daten'] as Map?) ?? const {};
      final z = await Zugang.laden();
      final fehlt = {
        for (final e in ((d['zugang'] as Map?) ?? const {}).entries)
          if ((z.werte['${e.key}'] ?? '').isEmpty) '${e.key}': '${e.value}'
      };
      if (fehlt.isNotEmpty) await Zugang.speichern(z.mit(fehlt));
      final a = d['abgleich'] as Map?;
      if (a != null && Abgleich.instance.einstellung.art == 'aus') {
        await Abgleich.instance.speichern(
            AbgleichEinstellung(art: '${a['art']}', url: '${a['url'] ?? ''}', benutzer: '${a['benutzer'] ?? ''}'),
            insKonto: false);
      }
      // frühere Version mit Daten auf dem Server: einmalig auf das Gerät übernehmen
      if (d['uebernommen'] != true && (await LocalDb.instance.zeilen('profiles')).isEmpty) {
        final alt = await EdgeApi.accountExport();
        if (alt.values.any((v) => v is List && v.isNotEmpty))
          await LocalDb.instance.importJson(jsonEncode({...alt}..removeWhere((_, v) => v is! List)));
        await sichern(uebernommen: true);
      }
    } catch (_) {} // ohne Netz geht es mit dem Stand auf dem Gerät weiter
    await Abgleich.instance.jetzt();
  }

  /// Merkt Speicherort und öffentliche Kennungen im Konto, damit weitere Geräte sie übernehmen.
  static Future<void> sichern({bool uebernommen = false}) async {
    if (nutzer == null) return;
    final z = await Zugang.laden();
    final a = Abgleich.instance.einstellung;
    final alt = await Supabase.instance.client.from('konto_daten').select('daten').maybeSingle();
    await Supabase.instance.client.from('konto_daten').upsert({
      'daten': {
        'abgleich': {'art': a.art, if (a.art == 'webdav') 'url': a.url, if (a.art == 'webdav') 'benutzer': a.benutzer},
        'zugang': {
          for (final k in _mitnehmen)
            if ((z.werte[k] ?? '').isNotEmpty) k: z.werte[k]
        },
        'uebernommen': uebernommen || (alt?['daten'] as Map?)?['uebernommen'] == true,
      },
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  static Future<void> abmelden() async {
    if (!Betrieb.konto) return;
    await Supabase.instance.client.auth.signOut();
    _kennung = '';
  }
}
