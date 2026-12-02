import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/betrieb.dart';
import 'hilfe_inhalt.dart';

/// Anleitung zu jedem Bereich, Schritt für Schritt und durchsuchbar.
class HilfeView extends StatefulWidget {
  const HilfeView({super.key});

  @override
  State<HilfeView> createState() => _HilfeViewState();
}

class _HilfeViewState extends State<HilfeView> {
  String _suche = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final themen = hilfeThemen
        .where((t) => (t.nurLokal == null || t.nurLokal == Betrieb.lokal) && t.passt(_suche.trim()))
        .toList();
    final gruppen = <String>{for (final t in themen) t.gruppe};
    return Scaffold(
      appBar: AppBar(title: const Text('Hilfe und Anleitung')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: SelectionArea(
              child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              TextField(
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'In der Anleitung suchen'),
                onChanged: (v) => setState(() => _suche = v),
              ),
              if (themen.isEmpty)
                const Padding(padding: EdgeInsets.all(24), child: Text('Keine Treffer.', textAlign: TextAlign.center)),
              for (final g in gruppen) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
                  child: Text(g, style: theme.textTheme.titleMedium),
                ),
                for (final t in themen.where((t) => t.gruppe == g))
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    clipBehavior: Clip.antiAlias,
                    child: ExpansionTile(
                      // kein PageStorageKey: Scrollbereiche darunter läsen sonst den Klappzustand als Position
                      key: ValueKey(t.titel),
                      shape: const Border(),
                      title: Text(t.titel),
                      subtitle: Text(t.wozu, style: TextStyle(color: scheme.onSurfaceVariant)),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < t.schritte.length; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              SizedBox(width: 28, child: Text('${i + 1}.', style: TextStyle(color: scheme.primary))),
                              Expanded(child: Text(t.schritte[i])),
                            ]),
                          ),
                        if (t.route != null || t.link != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Wrap(spacing: 8, runSpacing: 8, children: [
                              if (t.route != null)
                                FilledButton.tonal(
                                    onPressed: () => Navigator.pushNamed(context, t.route!),
                                    child: const Text('Bereich öffnen')),
                              if (t.link != null)
                                OutlinedButton.icon(
                                  icon: const Icon(Icons.open_in_new, size: 16),
                                  label: Text(t.link!.$1),
                                  onPressed: () =>
                                      launchUrl(Uri.parse(t.link!.$2), mode: LaunchMode.externalApplication),
                                ),
                            ]),
                          ),
                      ],
                    ),
                  ),
              ],
            ],
          )),
        ),
      ),
    );
  }
}
