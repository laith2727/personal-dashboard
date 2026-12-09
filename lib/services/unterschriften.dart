import 'dart:convert';
import 'dart:typed_data';

import '../models/dokument.dart';
import '../models/extra.dart';
import 'supabase_service.dart';

/// Unterschriften auf Angeboten und Rechnungen; liegen als Extras bei den Daten und wandern mit dem Abgleich mit.
class Unterschriften {
  const Unterschriften({this.ich, this.kunde, this.am});

  final Uint8List? ich, kunde;
  final DateTime? am;

  /// Der unterschriebene Inhalt. Ändert er sich, gilt die Unterschrift des Kunden nicht mehr.
  static String stand(Dokument d) {
    final j = d.toJson();
    return jsonEncode([
      for (final k in const ['typ', 'nummer', 'kunde_id', 'datum', 'faellig_am', 'positionen', 'ust_satz', 'notizen']) j[k]
    ]);
  }

  static bool gueltig(Extra e, Dokument d) => e.text('stand') == stand(d);

  static Future<String?> meine() async => (await SupabaseService.getExtras('unterschrift')).lastOrNull?.text('daten');

  /// null entfernt sie.
  static Future<void> speichereMeine(String? b64) async {
    for (final e in await SupabaseService.getExtras('unterschrift')) {
      await SupabaseService.deleteExtra(e.id);
    }
    if (b64 != null) await SupabaseService.saveExtra('unterschrift', {'daten': b64});
  }

  /// [inhalt] und [am] kommen mit, wenn der Kunde über einen Link unterschrieben hat: dort zählt, was er gesehen hat.
  static Future<void> speichereKunde(Dokument d, String? b64, {String? inhalt, DateTime? am}) async {
    for (final e in await SupabaseService.getExtras('doksignatur', bezug: d.id)) {
      await SupabaseService.deleteExtra(e.id);
    }
    if (b64 != null) {
      await SupabaseService.saveExtra(
          'doksignatur', {'daten': b64, 'stand': inhalt ?? stand(d), 'am': (am ?? DateTime.now()).toIso8601String()}, bezug: d.id);
    }
  }

  static Future<Unterschriften> fuer(Dokument d) async {
    final ich = await meine();
    final e = d.id.isEmpty ? null : (await SupabaseService.getExtras('doksignatur', bezug: d.id)).lastOrNull;
    final kunde = e != null && gueltig(e, d) ? e : null;
    return Unterschriften(
      ich: ich == null ? null : base64Decode(ich),
      kunde: kunde == null ? null : base64Decode(kunde.text('daten')),
      am: kunde == null ? null : DateTime.tryParse(kunde.text('am')),
    );
  }
}
