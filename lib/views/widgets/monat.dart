import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/calendar.dart';

/// 42 Tage (6 Wochen), beginnend am Montag vor dem Monatsersten.
List<DateTime> monatsRaster(DateTime monat) {
  final erster = DateTime(monat.year, monat.month);
  return [for (var i = 0; i < 42; i++) DateTime(erster.year, erster.month, 1 - (erster.weekday - 1) + i)];
}

/// Liegt der Eintrag (auch mehrtägig) an diesem Tag?
bool amTag(CalendarItem i, DateTime tag) {
  final von = DateTime(i.datumZeit.year, i.datumZeit.month, i.datumZeit.day);
  final e = i.ende ?? i.datumZeit;
  final bis = DateTime(e.year, e.month, e.day);
  return !tag.isBefore(von) && !tag.isAfter(bis);
}

class MonatsAnsicht extends StatelessWidget {
  const MonatsAnsicht({
    super.key,
    required this.monat,
    required this.eintraege,
    required this.gewaehlt,
    required this.onTag,
    required this.onMonat,
  });

  final DateTime monat;
  final List<CalendarItem> eintraege;
  final DateTime? gewaehlt;
  final ValueChanged<DateTime?> onTag;
  final ValueChanged<DateTime> onMonat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final jetzt = DateTime.now();
    final heute = DateTime(jetzt.year, jetzt.month, jetzt.day);
    final tage = monatsRaster(monat);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Expanded(
          child: Text(DateFormat('MMMM yyyy', 'de_DE').format(monat),
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w500)),
        ),
        TextButton(
          onPressed: () {
            onMonat(DateTime(heute.year, heute.month));
            onTag(heute);
          },
          child: const Text('Heute'),
        ),
        IconButton(
            tooltip: 'Vorheriger Monat',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => onMonat(DateTime(monat.year, monat.month - 1))),
        IconButton(
            tooltip: 'Nächster Monat',
            icon: const Icon(Icons.chevron_right),
            onPressed: () => onMonat(DateTime(monat.year, monat.month + 1))),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        for (final w in const ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'])
          Expanded(child: Center(child: Text(w, style: theme.textTheme.labelMedium?.copyWith(color: scheme.outline)))),
      ]),
      const SizedBox(height: 4),
      for (var woche = 0; woche < 6 && (woche < 4 || tage[woche * 7].month == monat.month); woche++)
        Row(children: [
          for (final t in tage.skip(woche * 7).take(7))
            Expanded(child: _tag(context, t, heute)),
        ]),
    ]);
  }

  Widget _tag(BuildContext context, DateTime t, DateTime heute) {
    final scheme = Theme.of(context).colorScheme;
    final an = gewaehlt == t;
    final imMonat = t.month == monat.month;
    final anzahl = eintraege.where((e) => amTag(e, t)).length;
    return Semantics(
      button: true,
      selected: an,
      label: '${DateFormat('d. MMMM', 'de_DE').format(t)}, $anzahl Einträge',
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => onTag(an ? null : t),
        child: Container(
          height: 48,
          margin: const EdgeInsets.all(1),
          decoration: BoxDecoration(
            color: an ? scheme.surfaceContainerHigh : null,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: t == heute ? scheme.primary : Colors.transparent),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('${t.day}', style: TextStyle(color: imMonat ? scheme.onSurface : scheme.outline)),
            const SizedBox(height: 3),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < anzahl.clamp(0, 3); i++)
                Container(
                  width: 5,
                  height: 5,
                  margin: const EdgeInsets.symmetric(horizontal: 1),
                  decoration: BoxDecoration(color: scheme.primary, shape: BoxShape.circle),
                ),
              if (anzahl == 0) const SizedBox(height: 5),
            ]),
          ]),
        ),
      ),
    );
  }
}
