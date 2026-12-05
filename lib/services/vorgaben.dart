import 'supabase_service.dart';

/// Eigene Vorgaben, die mit den Daten auf andere Geräte wandern.
class Vorgaben {
  const Vorgaben({this.zahlungsziel = 14, this.angebotGueltig = 30, this.ustSatz = 19, this.startseiteAus = const {}, this.schritteErledigt = false});

  final int zahlungsziel, angebotGueltig;
  final double ustSatz;

  /// Die ersten Schritte waren einmal vollständig; seitdem entscheidet nur noch die Auswahl unter „Startseite anpassen“.
  final bool schritteErledigt;

  /// Abschnitte der Startseite, die nicht erscheinen sollen.
  final Set<String> startseiteAus;

  static const startseite = [
    'Heute', 'Erste Schritte', 'Nächste sieben Tage', 'Reichweite', 'Ziele', //
    'Zu erledigen', 'Zahlen des Monats', 'Laufende Projekte', 'Verknüpfungen',
  ];

  static Vorgaben aktuell = const Vorgaben();
  static String _id = '';

  static Future<Vorgaben> laden() async {
    try {
      final e = (await SupabaseService.getExtras('vorgaben')).lastOrNull;
      if (e == null) return aktuell;
      _id = e.id;
      final d = e.daten;
      aktuell = Vorgaben(
        zahlungsziel: (d['zahlungsziel'] as num?)?.toInt() ?? 14,
        angebotGueltig: (d['angebot_gueltig'] as num?)?.toInt() ?? 30,
        ustSatz: (d['ust_satz'] as num?)?.toDouble() ?? 19,
        startseiteAus: {for (final s in d['startseite_aus'] as List? ?? const []) '$s'},
        schritteErledigt: d['schritte_erledigt'] == true,
      );
    } catch (_) {} // ohne gespeicherte Vorgaben gelten die üblichen Werte
    return aktuell;
  }

  static Future<void> speichern(Vorgaben v) async {
    aktuell = v;
    await SupabaseService.saveExtra(
        'vorgaben',
        {
          'zahlungsziel': v.zahlungsziel,
          'angebot_gueltig': v.angebotGueltig,
          'ust_satz': v.ustSatz,
          'startseite_aus': v.startseiteAus.toList(),
          'schritte_erledigt': v.schritteErledigt,
        },
        id: _id);
    await laden();
  }

  Vorgaben mit({int? zahlungsziel, int? angebotGueltig, double? ustSatz, Set<String>? startseiteAus, bool? schritteErledigt}) => Vorgaben(
      zahlungsziel: zahlungsziel ?? this.zahlungsziel,
      angebotGueltig: angebotGueltig ?? this.angebotGueltig,
      ustSatz: ustSatz ?? this.ustSatz,
      startseiteAus: startseiteAus ?? this.startseiteAus,
      schritteErledigt: schritteErledigt ?? this.schritteErledigt);
}
