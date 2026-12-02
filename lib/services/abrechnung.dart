import '../models/dokument.dart';
import '../models/zeit.dart';

/// Beendete, noch nicht berechnete Zeiten mit Stundensatz.
List<Zeit> abrechenbar(List<Zeit> zeiten) => zeiten
    .where((z) =>
        !z.laeuft && (z.abgerechnet ?? '').isEmpty && (z.stundensatz ?? 0) > 0)
    .toList();

/// Eine Rechnungsposition je Tätigkeit und Stundensatz, Stunden auf Hundertstel gerundet.
List<Position> positionenAusZeiten(List<Zeit> zeiten) {
  final sekunden = <(String, double), int>{};
  for (final z in abrechenbar(zeiten)) {
    final text = (z.beschreibung ?? '').trim();
    final k = (text.isEmpty ? 'Arbeitszeit' : text, z.stundensatz!);
    sekunden[k] = (sekunden[k] ?? 0) + z.dauer.inSeconds;
  }
  return [
    for (final e in sekunden.entries)
      if ((e.value / 36).round() > 0)
        Position(
            beschreibung: '${e.key.$1} (Stunden)',
            menge: (e.value / 36).round() / 100,
            einzelpreis: e.key.$2)
  ];
}
