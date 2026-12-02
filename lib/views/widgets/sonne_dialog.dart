import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/location.dart';
import '../../services/sonne.dart';

Future<void> zeigeSonne(BuildContext context, LocationItem ort) async {
  final k = koordinaten(ort.koordinaten) ?? koordinaten(ort.mapsUrl);
  if (k == null) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Tragen Sie beim Ort die Koordinaten ein. In Karten-Apps erhalten Sie sie durch langes Drücken auf die Stelle.')));
    return;
  }
  var tag = DateUtils.dateOnly(DateTime.now());
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) => AlertDialog(
        title: Text('Licht: ${ort.name}'),
        content: SizedBox(
          width: 360,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.event),
              label: Text(DateFormat('EEE, d. MMMM y', 'de_DE').format(tag)),
              onPressed: () async {
                final d = await showDatePicker(context: ctx, initialDate: tag, firstDate: DateTime(2000), lastDate: DateTime(2100));
                if (d != null) setD(() => tag = d);
              },
            ),
            const SizedBox(height: 12),
            for (final z in sonnenzeilen(sonnentag(tag, k.$1, k.$2)))
              Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text('${z.$1}: ${z.$2}')),
            const SizedBox(height: 8),
            Text('Uhrzeiten in der Zeitzone dieses Geräts, ohne Gelände und Wetter.', style: Theme.of(ctx).textTheme.bodySmall),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Schließen'))],
      ),
    ),
  );
}
