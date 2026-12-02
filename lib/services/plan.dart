import '../config/betrieb.dart';
import '../models/profil.dart';

/// Die App ist kostenlos. Die Grenzen dienen nur dem Missbrauchsschutz und
/// werden verbindlich per Trigger in der Datenbank (Tabelle plan_limits)
/// durchgesetzt. Hier stehen nur die Texte für die Fehlermeldungen.
class Plan {
  Plan._();

  static const bool enforceLimits = true;

  static const freeLimits = <String, int>{
    'kunden': 2000,
    'projekte': 2000,
    'dokumente_pro_monat': 500,
    'ki_nachrichten_pro_tag': 30,
  };

  static const _namen = <String, String>{
    'kunden': 'Kunden',
    'projekte': 'Projekte',
    'dokumente_pro_monat': 'Angebote und Rechnungen pro Monat',
    'ki_nachrichten_pro_tag': 'KI-Nachrichten pro Tag',
  };

  static bool erlaubt(Profil p, String feature, int aktuell) {
    if (!enforceLimits || Betrieb.lokal) return true;
    final limit = freeLimits[feature];
    return limit == null || aktuell < limit;
  }

  static String hinweis(String feature) =>
      'Zum Schutz vor Missbrauch ist die Grenze erreicht: '
      '${freeLimits[feature] ?? ''} ${_namen[feature] ?? feature}. '
      'Bitte versuchen Sie es später erneut.';

  /// Wandelt die Datenbank-Meldung „LIMIT:feature“ in einen lesbaren Text.
  static String? ausFehler(Object e) {
    final m = RegExp(r'LIMIT:([a-z_]+)').firstMatch(e.toString());
    return m == null ? null : hinweis(m.group(1)!);
  }
}
