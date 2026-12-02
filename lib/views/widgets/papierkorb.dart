import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/extra.dart';
import '../../services/supabase_service.dart';
import 'confirm.dart';

/// Kürzlich Gelöschtes zurückholen oder endgültig entfernen.
class Papierkorb extends StatefulWidget {
  const Papierkorb({super.key});

  @override
  State<Papierkorb> createState() => _PapierkorbState();
}

class _PapierkorbState extends State<Papierkorb> {
  List<Extra>? _alle;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  void _melde(String t) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _laden() async {
    try {
      final a = await SupabaseService.getPapierkorb();
      if (mounted) setState(() => _alle = a);
    } catch (e) {
      _melde('Papierkorb konnte nicht geladen werden: $e');
    }
  }

  static String name(Extra e) {
    final z = e.daten['zeile'] as Map? ?? const {};
    return '${z['titel'] ?? z['name'] ?? z['nummer'] ?? z['beschreibung'] ?? z['kategorie'] ?? 'Eintrag'}';
  }

  Future<void> _tu(Future<void> Function() f, String meldung) async {
    try {
      await f();
      _melde(meldung);
    } catch (e) {
      _melde('Das hat nicht geklappt: $e');
    }
    await _laden();
  }

  @override
  Widget build(BuildContext context) {
    final a = _alle;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('Gelöschtes bleibt 30 Tage hier. Soll etwas sofort ganz verschwinden, etwa auf Wunsch eines Kunden, löschen Sie es hier endgültig.'),
      const SizedBox(height: 8),
      if (a == null) const LinearProgressIndicator(),
      if (a != null && a.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('Der Papierkorb ist leer.')),
      for (final e in (a ?? const <Extra>[]).take(50))
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(name(e), overflow: TextOverflow.ellipsis),
          subtitle: Text('${SupabaseService.papierkorbTabellen[e.text('tabelle')] ?? ''}'
              '${e.createdAt == null ? '' : ', gelöscht am ${DateFormat('dd.MM.yyyy').format(e.createdAt!.toLocal())}'}'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(tooltip: 'Wiederherstellen', icon: const Icon(Icons.restore), onPressed: () => _tu(() => SupabaseService.wiederherstellen(e), 'Wiederhergestellt')),
            IconButton(
              tooltip: 'Endgültig löschen',
              icon: const Icon(Icons.delete_forever_outlined),
              onPressed: () async {
                if (await confirmDelete(context, 'Endgültig löschen?', hint: '„${name(e)}“ lässt sich danach nicht zurückholen.')) {
                  await _tu(() => SupabaseService.endgueltigLoeschen(e), 'Endgültig gelöscht');
                }
              },
            ),
          ]),
        ),
    ]);
  }
}
