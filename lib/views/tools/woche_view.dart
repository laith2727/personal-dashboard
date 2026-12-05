import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/calendar.dart';
import '../../models/dokument.dart';
import '../../models/finanz.dart';
import '../../models/social.dart';
import '../../models/zeit.dart';
import '../../services/supabase_service.dart';
import '../../services/wochenrueckblick.dart';

class WocheView extends StatefulWidget {
  const WocheView({super.key});

  @override
  State<WocheView> createState() => _WocheViewState();
}

class _WocheViewState extends State<WocheView> {
  late Future<Wochenrueckblick> _w = _laden();

  Future<Wochenrueckblick> _laden() async {
    final r = await Future.wait([
      SupabaseService.getSocialPosts(),
      SupabaseService.getCalendarItems(),
      SupabaseService.getFinanzen(),
      SupabaseService.getZeiten(),
      SupabaseService.getDokumente(),
    ]);
    return Wochenrueckblick.berechnen(
        DateTime.now(),
        r[0] as List<SocialPost>,
        r[1] as List<CalendarItem>,
        r[2] as List<FinanzEintrag>,
        r[3] as List<Zeit>,
        r[4] as List<Dokument>);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final zahl = NumberFormat.decimalPattern('de_DE');
    final geld = NumberFormat.currency(locale: 'de_DE', symbol: '€');
    Widget zeile(String name, String wert) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Expanded(
                child: Text(name,
                    style:
                        TextStyle(color: theme.colorScheme.onSurfaceVariant))),
            const SizedBox(width: 12),
            Flexible(child: Text(wert, textAlign: TextAlign.end)),
          ]),
        );
    String vergleich(int jetzt, int davor) =>
        '${zahl.format(jetzt)} (Vorwoche ${zahl.format(davor)})';
    Widget block(String titel, List<Widget> kinder) => Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(titel, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  ...kinder,
                ]),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Wochenrückblick'), actions: [
        IconButton(
            tooltip: 'Aktualisieren',
            icon: const Icon(Icons.refresh),
            onPressed: () => setState(() {
                  _w = _laden();
                })),
      ]),
      body: FutureBuilder<Wochenrueckblick>(
        future: _w,
        builder: (context, s) {
          if (s.hasError)
            return Center(child: Text('Laden fehlgeschlagen: ${s.error}'));
          final w = s.data;
          if (w == null)
            return const Center(child: CircularProgressIndicator());
          final b = w.besterBeitrag;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(padding: const EdgeInsets.all(16), children: [
                block('Reichweite, letzte sieben Tage', [
                  zeile('Beiträge',
                      vergleich(w.jetztWoche.beitraege, w.vorWoche.beitraege)),
                  zeile('Aufrufe',
                      vergleich(w.jetztWoche.views, w.vorWoche.views)),
                  zeile('Reichweite',
                      vergleich(w.jetztWoche.reach, w.vorWoche.reach)),
                  zeile(
                      'Interaktionen',
                      vergleich(w.jetztWoche.interaktionen,
                          w.vorWoche.interaktionen)),
                  if (b != null)
                    zeile('Stärkster Beitrag',
                        '${DateFormat('E d.M.', 'de_DE').format(b.veroeffentlichtAm)}, ${zahl.format(b.inter)} Interaktionen'),
                ]),
                block('Arbeit und Geld', [
                  zeile('Erledigte Einträge', '${w.erledigt}'),
                  zeile('Erfasste Stunden',
                      w.stunden.toStringAsFixed(1).replaceAll('.', ',')),
                  zeile('Einnahmen', geld.format(w.einnahmen)),
                  zeile('Ausgaben', geld.format(w.ausgaben)),
                  zeile('Offene Rechnungen', geld.format(w.offen)),
                  if (w.ueberfaellig > 0)
                    zeile('davon überfällig', geld.format(w.ueberfaellig)),
                ]),
                block('Als Nächstes', [
                  if (w.kommend.isEmpty)
                    const Text('In den nächsten sieben Tagen steht nichts an.'),
                  for (final k in w.kommend.take(12))
                    zeile(DateFormat('E d.M.', 'de_DE').format(k.datumZeit),
                        k.titel),
                ]),
              ]),
            ),
          );
        },
      ),
    );
  }
}
