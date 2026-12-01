/// Angaben zum Betreiber. VOR DEM ÖFFENTLICHEN START AUSFÜLLEN.
/// Solange ein Wert mit „[“ beginnt, zeigen die Rechtsseiten einen Warnhinweis.
class Betreiber {
  Betreiber._();

  static const name = '[Vor- und Nachname bzw. Firma]';
  static const anschrift = '[Straße und Hausnummer, PLZ Ort]';
  static const email = '[Kontakt-E-Mail]';
  static const telefon = '';
  static const ustId = '';
  static const stand = 'Dezember 2026';

  static bool get unvollstaendig =>
      name.startsWith('[') || anschrift.startsWith('[') || email.startsWith('[');
}
