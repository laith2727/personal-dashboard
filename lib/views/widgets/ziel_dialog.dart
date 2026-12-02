import 'package:flutter/material.dart';

import '../../models/extra.dart';
import '../../services/supabase_service.dart';
import '../../services/ziele.dart';

/// Alle Ziele auf einmal; ein leeres Feld entfernt das Ziel.
Future<void> zeigeZiele(BuildContext context, List<Extra> vorhanden) async {
  Extra? zu(String art) =>
      vorhanden.where((z) => z.text('art') == art).firstOrNull;
  final c = {
    for (final art in zielLabels.keys)
      art: TextEditingController(
          text: zu(art) == null ? '' : zielWert(zu(art)!).toStringAsFixed(0)),
  };
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Ziele'),
      content: SizedBox(
        width: 340,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final e in zielLabels.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                  controller: c[e.key],
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: e.value)),
            ),
          const Text('Leeres Feld: kein Ziel.'),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Abbrechen')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Speichern')),
      ],
    ),
  );
  if (ok != true) return;
  for (final art in zielLabels.keys) {
    final wert = double.tryParse(
        c[art]!.text.trim().replaceAll('.', '').replaceAll(',', '.'));
    final alt = zu(art);
    if (wert != null && wert > 0) {
      await SupabaseService.saveExtra('ziel', {'art': art, 'wert': wert},
          id: alt?.id ?? '');
    } else if (alt != null) {
      await SupabaseService.deleteExtra(alt.id);
    }
  }
}
