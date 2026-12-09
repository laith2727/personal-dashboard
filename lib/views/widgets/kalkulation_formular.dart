import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../services/kalkulation.dart';

const _gruppen = <(String, String, List<(String, String, String)>)>[
  (
    'Equipment',
    'Ausrüstung hält nicht ewig. Ihr Wert wird über die Nutzungsjahre verteilt.',
    [
      ('anschaffung', 'Neuwert Ihrer Ausrüstung (€)', 'Kameras, Objektive, Licht, Ton, Rechner'),
      ('jahre', 'Nutzungsdauer in Jahren', ''),
    ]
  ),
  (
    'Ihr Leben',
    'Was Ihnen im Monat bleiben soll und was Sie selbst absichern müssen.',
    [
      ('netto', 'Gewünschtes Netto im Monat (€)', 'Miete, Essen, Freizeit'),
      ('krankenversicherung', 'Kranken- und Pflegeversicherung im Monat (€)', ''),
      ('vorsorge', 'Altersvorsorge im Monat (€)', ''),
      ('ruecklage', 'Rücklage im Monat (€)', 'für Ausfälle und Anschaffungen'),
      ('steuer', 'Geschätzter Steuersatz (%)', 'Fragen Sie Ihre Steuerberatung'),
    ]
  ),
  (
    'Ihre Zeit',
    'Nicht jede Arbeitsstunde lässt sich berechnen.',
    [
      ('tage', 'Arbeitstage je Woche', ''),
      ('stunden', 'Stunden je Arbeitstag', ''),
      ('urlaub', 'Urlaubstage im Jahr', ''),
      ('krank', 'Krankheitstage im Jahr', ''),
      ('feiertage', 'Feiertage an Arbeitstagen', ''),
      ('abrechenbar', 'Davon beim Kunden abrechenbar (%)', 'Rest: Akquise, Verwaltung, eigene Inhalte'),
    ]
  ),
  (
    'Angebote',
    'Zuschläge, die der Preisrechner übernimmt.',
    [
      ('wagnis', 'Aufschlag für Gewinn und Risiko (%)', ''),
      ('kmsatz', 'Satz je gefahrenem Kilometer (€)', ''),
      ('nutzung', 'Aufschlag Nutzungsrechte (%)', ''),
    ]
  ),
];

String _text(double v) => v == 0 ? '' : v.toString().replaceFirst(RegExp(r'\.0$'), '').replaceAll('.', ',');

double _zahl(String s) {
  var t = s.trim();
  if (t.contains(',')) t = t.replaceAll('.', '').replaceAll(',', '.');
  return double.tryParse(t) ?? 0;
}

/// Alle Angaben für den nötigen Tages- und Stundensatz. Über einen Schlüssel [speichern] aufrufen.
class KalkulationFormular extends StatefulWidget {
  const KalkulationFormular({super.key});

  @override
  State<KalkulationFormular> createState() => KalkulationFormularState();
}

class KalkulationFormularState extends State<KalkulationFormular> {
  KalkulationDaten? _daten;
  Object? _fehler;

  @override
  void initState() {
    super.initState();
    KalkulationDaten.laden().then((d) {
      if (mounted) setState(() => _daten = d);
    }).catchError((Object e) {
      if (mounted) setState(() => _fehler = e);
    });
  }

  /// Nichts tun, solange nicht geladen ist: sonst würden gespeicherte Angaben überschrieben.
  Future<void> speichern() async => _daten?.speichern();

  Widget _feld(String initial, String label, ValueChanged<double> setze, {String hilfe = '', Widget? rechts}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          initialValue: initial,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label, helperText: hilfe.isEmpty ? null : hilfe, suffixIcon: rechts),
          onChanged: (t) => setState(() => setze(_zahl(t))),
        ),
      );

  Future<void> _eigenePosition() async {
    final name = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eigene Ausgabe'),
        content:
            TextField(controller: name, autofocus: true, decoration: const InputDecoration(labelText: 'Bezeichnung')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hinzufügen')),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty && mounted)
      setState(() => _daten!.ausgaben.add(Ausgabe(name.text.trim())));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final leise = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    final d = _daten;
    if (_fehler != null) return Text('Die Kalkulation konnte nicht geladen werden: $_fehler');
    if (d == null) return const LinearProgressIndicator();
    final r = kalkuliere(d.werte, d.ausgaben);
    final fertig = (d.werte['netto'] ?? 0) > 0;
    final geld = NumberFormat.currency(locale: 'de_DE', symbol: '€', decimalDigits: 0);
    Widget titel(String t, String u) => Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(u, style: leise)
          ]),
        );
    Widget zeile(String a, String b, {bool gross = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Expanded(child: Text(a, style: gross ? null : leise)),
            const SizedBox(width: 12),
            Text(b, style: gross ? theme.textTheme.headlineSmall?.copyWith(color: theme.colorScheme.primary) : null),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            zeile('Betriebsausgaben im Jahr', geld.format(r.betrieb)),
            zeile('Ausrüstung je Jahr', geld.format(r.abschreibung)),
            zeile('Nötiger Gewinn vor Steuern', geld.format(r.gewinn)),
            zeile('Nötiger Umsatz im Jahr', geld.format(r.umsatz)),
            zeile('Abrechenbare Tage', '${r.abrechenbareTage.round()} von ${r.arbeitstage.round()}'),
            const Divider(),
            zeile('Tagessatz netto', fertig ? geld.format(r.tagessatz) : '–', gross: true),
            zeile('Stundensatz netto', fertig ? geld.format(r.stundensatz) : '–', gross: true),
            const SizedBox(height: 8),
            Text(
                fertig
                    ? 'Ihr Ergebnis, live berechnet aus den Angaben darunter. Eine Orientierung ohne Umsatzsteuer, keine Steuerberatung; die Sätze übernimmt der Preisrechner.'
                    : 'Tragen Sie unten ein, was Sie netto im Monat zum Leben brauchen, dann erscheinen Ihre Sätze.',
                style: leise),
          ]),
        ),
      ),
      const SizedBox(height: 8),
      titel('Betriebsausgaben',
          'Tippen Sie eine Gruppe an und tragen Sie ein, was anfällt, je Monat oder je Jahr. Leere Felder zählen nicht.'),
      for (final gruppe in {for (final a in d.ausgaben) a.gruppe})
        ExpansionTile(
          key: ValueKey('gruppe $gruppe'),
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 8),
          shape: const Border(),
          collapsedShape: const Border(),
          title: Text(gruppe),
          trailing: Text(
              '${geld.format(d.ausgaben.where((a) => a.gruppe == gruppe).fold<double>(0, (s, a) => s + a.imJahr))} im Jahr',
              style: leise),
          children: [
            for (final a in d.ausgaben.where((a) => a.gruppe == gruppe))
              // Name über dem Feld: auf dem Handy bliebe er im Feld abgeschnitten
              Column(key: ObjectKey(a), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(a.name, style: leise)),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: _feld(_text(a.betrag), 'Betrag (€)', (v) => a.betrag = v)),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: ActionChip(
                        label: Text(a.jaehrlich ? 'je Jahr' : 'je Monat'),
                        onPressed: () => setState(() => a.jaehrlich = !a.jaehrlich)),
                  ),
                  IconButton(
                      tooltip: '${a.name} entfernen',
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => setState(() => d.ausgaben.remove(a))),
                ]),
              ]),
          ],
        ),
      Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
              onPressed: _eigenePosition, icon: const Icon(Icons.add), label: const Text('Eigene Ausgabe'))),
      for (final g in _gruppen) ...[
        titel(g.$1, g.$2),
        for (final f in g.$3) _feld(_text(d.werte[f.$1]!), f.$2, (v) => d.werte[f.$1] = v, hilfe: f.$3),
      ],
    ]);
  }
}

class KalkulationView extends StatefulWidget {
  const KalkulationView({super.key});

  @override
  State<KalkulationView> createState() => _KalkulationViewState();
}

class _KalkulationViewState extends State<KalkulationView> {
  final _formular = GlobalKey<KalkulationFormularState>();

  Future<void> _speichern() async {
    final bote = ScaffoldMessenger.of(context);
    try {
      await _formular.currentState?.speichern();
      bote.showSnackBar(const SnackBar(content: Text('Kalkulation gespeichert')));
      if (mounted && Navigator.canPop(context)) Navigator.pop(context);
    } catch (e) {
      bote.showSnackBar(SnackBar(content: Text('Speichern fehlgeschlagen: $e')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Tages- und Stundensatz'), actions: [
          Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton(onPressed: _speichern, child: const Text('Speichern'))),
        ]),
        // ganze Spalte statt ListView: eingetippte Werte außerhalb des Bildes bleiben erhalten
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640), child: KalkulationFormular(key: _formular)),
          ),
        ),
      );
}
