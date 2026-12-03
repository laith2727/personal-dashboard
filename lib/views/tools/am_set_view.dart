import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../models/shotlist.dart';
import '../../services/shotlist_plan.dart';

/// Eine Einstellung nach der anderen, groß genug für das Drehen.
class AmSetView extends StatefulWidget {
  const AmSetView({super.key, required this.shots, required this.bilder, required this.beginn, required this.erledige});

  final List<ShotlistScene> Function() shots;
  final Map<String, Uint8List> bilder;
  final int? beginn;
  final Future<void> Function(String id, bool erledigt) erledige;

  @override
  State<AmSetView> createState() => _AmSetViewState();
}

class _AmSetViewState extends State<AmSetView> {
  int _stelle = 0; // innerhalb der offenen Einstellungen
  String? _zuletzt;
  late final Timer _takt = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _takt.isActive; // startet den Takt
  }

  @override
  void dispose() {
    _takt.cancel();
    super.dispose();
  }

  Future<void> _setze(String id, bool erledigt) async {
    await widget.erledige(id, erledigt);
    if (mounted) setState(() => _zuletzt = erledigt ? id : null);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final alle = widget.shots();
    final offen = alle.where((s) => !s.istErledigt).toList();
    final fertig = alle.length - offen.length;
    final s = offen.isEmpty ? null : offen[_stelle % offen.length];
    final plan = zeitplan(alle, widget.beginn);
    String? lage;
    if (s != null && widget.beginn != null) {
      final jetzt = TimeOfDay.now();
      final d = jetzt.hour * 60 + jetzt.minute - minuten(plan[s.id]!)! - s.dauer;
      // nur rund um den Drehtag sinnvoll
      if (d.abs() < 600) lage = d > 0 ? '${dauerText(d)} hinter dem Plan' : 'Im Plan';
    }
    return Scaffold(
      appBar: AppBar(title: Text('Am Set  $fertig von ${alle.length}'), actions: [
        if (_zuletzt != null) TextButton(onPressed: () => _setze(_zuletzt!, false), child: const Text('Rückgängig')),
      ]),
      body: SafeArea(
        child: Column(children: [
          LinearProgressIndicator(value: alle.isEmpty ? 0 : fertig / alle.length),
          Expanded(
            child: s == null
                ? Center(child: Text('Alle Einstellungen sind im Kasten.', style: theme.textTheme.titleLarge, textAlign: TextAlign.center))
                : ListView(padding: const EdgeInsets.all(20), children: [
                    Text(
                        ['Einstellung ${s.szeneNummer}', s.szene, ShotlistScene.prioLabels[s.prio]!]
                            .where((t) => t.isNotEmpty)
                            .join('  ·  '),
                        style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                    const SizedBox(height: 8),
                    Text(s.beschreibung.isEmpty ? 'Ohne Beschreibung' : s.beschreibung, style: theme.textTheme.headlineSmall),
                    if (widget.bilder[s.id] != null) ...[
                      const SizedBox(height: 16),
                      ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(widget.bilder[s.id]!, height: 280, fit: BoxFit.contain)),
                    ],
                    const SizedBox(height: 16),
                    for (final z in [
                      ('Größe', s.einstellungsGroesse),
                      ('Perspektive', s.perspektive),
                      ('Bewegung', s.kameraBewegung),
                      ('Kamera', s.kamera),
                      ('Objektiv', s.objektiv),
                      ('Bildrate', s.bildrate),
                      ('Ort', s.ort),
                      ('Ton', s.audioSfx),
                      ('Notizen', s.notizen),
                      ('Geplant', [if (plan[s.id] != null) '${plan[s.id]} Uhr', if (s.dauer > 0) dauerText(s.dauer)].join(', ')),
                    ])
                      if (z.$2.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            SizedBox(width: 108, child: Text(z.$1, style: TextStyle(color: theme.colorScheme.onSurfaceVariant))),
                            Expanded(child: Text(z.$2, style: theme.textTheme.bodyLarge)),
                          ]),
                        ),
                    if (lage != null)
                      Padding(
                          padding: const EdgeInsets.only(top: 12), child: Text(lage, style: TextStyle(color: theme.colorScheme.primary))),
                  ]),
          ),
          if (s != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                OutlinedButton(onPressed: offen.length < 2 ? null : () => setState(() => _stelle++), child: const Text('Überspringen')),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                    icon: const Icon(Icons.check),
                    label: const Text('Im Kasten'),
                    onPressed: () => _setze(s.id, true),
                  ),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}
