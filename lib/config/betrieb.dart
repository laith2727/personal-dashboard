/// Lokaler Modus: ohne Supabase-Adresse im Build läuft die App ohne Server.
/// Alle Daten liegen dann in einer Datei auf dem eigenen Rechner (Desktop-Version).
class Betrieb {
  Betrieb._();

  static const lokal = String.fromEnvironment('SUPABASE_URL') == '';

  /// Daten auf dem Gerät, aber Anmeldung mit Konto (Supabase) für Einstellungen und weitere Geräte.
  static const kontoUrl = String.fromEnvironment('KONTO_URL');
  static const kontoKey = String.fromEnvironment('KONTO_KEY');
  static const konto = lokal && kontoUrl != '' && kontoKey != '';

  /// Adresse der Web-Version dieser Instanz; sie gehört in den Google-Zugang, damit iPhone und Browser sich anmelden können.
  static const webAdresse = String.fromEnvironment('WEB_ADRESSE', defaultValue: 'https://personaldashboard.duckdns.org');
}
