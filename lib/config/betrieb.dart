/// Lokaler Modus: ohne Supabase-Adresse im Build läuft die App ohne Server.
/// Alle Daten liegen dann in einer Datei auf dem eigenen Rechner (Desktop-Version).
class Betrieb {
  Betrieb._();

  static const lokal = String.fromEnvironment('SUPABASE_URL') == '';
}
