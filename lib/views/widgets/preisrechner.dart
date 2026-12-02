import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/dokument.dart';
import '../../services/preise.dart';
import 'kalkulation_formular.dart';
import '../../services/supabase_service.dart';

const _felder = {
  'tage': 'Drehtage',
  'tagessatz': 'Tagessatz (€)',
  'stunden': 'Stunden Bearbeitung',
  'stundensatz': 'Stundensatz (€)',
  'km': 'Gefahrene Kilometer',
  'kmsatz': 'Satz je Kilometer (€)',
  'nutzung': 'Aufschlag Nutzungsrechte (%)',
};

/// Fragt die Eckdaten ab und gibt die Angebotspositionen zurück; die Sätze merkt er sich.
Future<List<Position>?> preisrechner(BuildContext context) async {
  final alt = await SupabaseService.getExtras('preise')
      .then((l) => l.firstOrNull)
      .catchError((_) => null);
  if (!context.mounted) return null;
  final c = {for (final k in _felder.keys) k: TextEditingController()};
  for (final k in const ['tagessatz', 'stundensatz', 'kmsatz', 'nutzung']) {
    final v = alt?.daten[k] as num?;
    if (v != null)
      c[k]!.text = '$v'.replaceAll('.', ',').replaceAll(RegExp(r',0$'), '');
  }
  if (c['kmsatz']!.text.isEmpty) c['kmsatz']!.text = '0,30';
  double wert(String k) =>
      double.tryParse(c[k]!.text.trim().replaceAll(',', '.')) ?? 0;
  List<Position> positionen() => preisPositionen(
      tage: wert('tage'),
      tagessatz: wert('tagessatz'),
      stunden: wert('stunden'),
      stundensatz: wert('stundensatz'),
      km: wert('km'),
      kmSatz: wert('kmsatz'),
      nutzung: wert('nutzung'));
  final geld = NumberFormat.currency(locale: 'de_DE', symbol: '€');
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) => AlertDialog(
        title: const Text('Preisrechner'),
        content: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final f in _felder.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(
                      controller: c[f.key],
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setD(() {}),
                      decoration: InputDecoration(labelText: f.value)),
                ),
              Text(
                  'Netto ${geld.format(positionen().fold<double>(0, (s, p) => s + p.summe))}',
                  style: Theme.of(ctx).textTheme.titleMedium),
            ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () async {
                await Navigator.push(ctx, MaterialPageRoute<void>(builder: (_) => const KalkulationView()));
                if (ctx.mounted) Navigator.pop(ctx, false);
              },
              child: const Text('Sätze berechnen')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          FilledButton(
              onPressed:
                  positionen().isEmpty ? null : () => Navigator.pop(ctx, true),
              child: const Text('Angebot erstellen')),
        ],
      ),
    ),
  );
  if (ok != true) return null;
  try {
    await SupabaseService.saveExtra(
        'preise',
        {
          for (final k in const [
            'tagessatz',
            'stundensatz',
            'kmsatz',
            'nutzung'
          ])
            k: wert(k)
        },
        id: alt?.id ?? '');
  } catch (_) {} // die Sätze zu merken ist nur Komfort
  return positionen();
}
