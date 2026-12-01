/// Angaben zum Betreiber der Instanz (Impressum, Datenschutz).
///
/// Sie werden beim Bauen übergeben, damit sie nicht im Quellcode stehen:
///   flutter build web \
///     --dart-define=BETREIBER_NAME="Vor- und Nachname" \
///     --dart-define=BETREIBER_ANSCHRIFT="Straße Nr., PLZ Ort" \
///     --dart-define=BETREIBER_EMAIL="kontakt@example.org"
/// Ohne Angaben zeigen die Rechtsseiten einen Warnhinweis.
class Betreiber {
  Betreiber._();

  static const name =
      String.fromEnvironment('BETREIBER_NAME', defaultValue: '[Vor- und Nachname bzw. Firma]');
  static const anschrift = String.fromEnvironment('BETREIBER_ANSCHRIFT',
      defaultValue: '[Straße und Hausnummer, PLZ Ort]');
  static const email =
      String.fromEnvironment('BETREIBER_EMAIL', defaultValue: '[Kontakt-E-Mail]');
  static const telefon = String.fromEnvironment('BETREIBER_TELEFON');
  static const ustId = String.fromEnvironment('BETREIBER_USTID');
  static const stand = 'Dezember 2026';

  static bool get unvollstaendig =>
      name.startsWith('[') || anschrift.startsWith('[') || email.startsWith('[');
}
