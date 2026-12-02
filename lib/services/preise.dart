import '../models/dokument.dart';

double _cent(double v) => (v * 100).roundToDouble() / 100;

/// Angebotspositionen aus Aufwand; der Nutzungsaufschlag rechnet auf Dreh und Bearbeitung, nicht auf Anfahrt.
List<Position> preisPositionen({
  double tage = 0,
  double tagessatz = 0,
  double stunden = 0,
  double stundensatz = 0,
  double km = 0,
  double kmSatz = 0,
  double nutzung = 0,
}) {
  final arbeit = [
    if (tage > 0 && tagessatz > 0)
      Position(
          beschreibung: 'Aufnahmetage', menge: tage, einzelpreis: tagessatz),
    if (stunden > 0 && stundensatz > 0)
      Position(
          beschreibung: 'Bearbeitung (Stunden)',
          menge: stunden,
          einzelpreis: stundensatz),
  ];
  final basis = arbeit.fold<double>(0, (s, p) => s + p.summe);
  return [
    ...arbeit,
    if (nutzung > 0 && basis > 0)
      Position(
          beschreibung: 'Nutzungsrechte',
          menge: 1,
          einzelpreis: _cent(basis * nutzung / 100)),
    if (km > 0 && kmSatz > 0)
      Position(
          beschreibung: 'Anfahrt (Kilometer)', menge: km, einzelpreis: kmSatz),
  ];
}
