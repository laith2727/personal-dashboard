import 'package:flutter/material.dart';

import '../../models/shotlist.dart';
import '../../services/shotlist_plan.dart';
import '../widgets/anhang_dialog.dart';

/// Ergebnis des Formulars; [weiter] öffnet gleich die nächste Einstellung.
typedef ShotErgebnis = ({ShotlistScene shot, bool weiter});

class ShotFormular extends StatefulWidget {
  const ShotFormular({super.key, required this.shot, required this.neu, this.kameras = const [], this.objektive = const []});

  final ShotlistScene shot;
  final bool neu;

  /// Vorschläge aus dem eigenen Equipment und den bisherigen Einstellungen.
  final List<String> kameras, objektive;

  @override
  State<ShotFormular> createState() => _ShotFormularState();
}

class _ShotFormularState extends State<ShotFormular> {
  late final Map<String, dynamic> _w = widget.shot.toJson();
  late final _c = {
    for (final k in ['szene', 'beschreibung', 'objektiv', 'kamera', 'ort', 'audio_sfx', 'notizen'])
      k: TextEditingController(text: _w[k] as String),
    'dauer': TextEditingController(text: widget.shot.dauer == 0 ? '' : '${widget.shot.dauer}'),
  };

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _fertig(bool weiter) {
    final shot = ShotlistScene.fromJson({
      ..._w,
      for (final e in _c.entries)
        if (e.key != 'dauer') e.key: e.value.text.trim(),
      'dauer': (int.tryParse(_c['dauer']!.text.trim()) ?? 0).clamp(0, 1440),
    });
    Navigator.pop<ShotErgebnis>(context, (shot: shot, weiter: weiter));
  }

  Widget _wahl(String schluessel, String name, List<String> werte) {
    final jetzt = _w[schluessel] as String;
    return DropdownButtonFormField<String>(
      initialValue: jetzt,
      isExpanded: true,
      decoration: InputDecoration(labelText: name),
      items: [
        for (final v in {'', ...werte, jetzt})
          DropdownMenuItem(value: v, child: Text(v.isEmpty ? '–' : v, overflow: TextOverflow.ellipsis)),
      ],
      onChanged: (v) => _w[schluessel] = v ?? '',
    );
  }

  Widget _feld(String schluessel, String name, {int zeilen = 1, List<String> vorschlaege = const [], TextInputType? art}) => TextField(
        controller: _c[schluessel],
        minLines: zeilen,
        maxLines: zeilen == 1 ? 1 : zeilen + 3,
        keyboardType: art,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: name,
          suffixIcon: vorschlaege.isEmpty
              ? null
              : PopupMenuButton<String>(
                  tooltip: 'Vorschläge',
                  icon: const Icon(Icons.arrow_drop_down),
                  onSelected: (v) => _c[schluessel]!.text = v,
                  itemBuilder: (_) => [for (final v in vorschlaege) PopupMenuItem(value: v, child: Text(v))],
                ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    // zwei Spalten, wenn Platz ist
    Widget paar(Widget a, Widget b) => LayoutBuilder(
        builder: (_, c) => c.maxWidth < 520
            ? Column(children: [a, const SizedBox(height: 12), b])
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)]));
    const luecke = SizedBox(height: 12);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.neu ? 'Neue Einstellung' : 'Einstellung ${widget.shot.szeneNummer}', style: Theme.of(context).textTheme.titleMedium),
          luecke,
          _feld('beschreibung', 'Beschreibung', zeilen: 2),
          luecke,
          paar(_feld('szene', 'Szene oder Abschnitt'), _feld('ort', 'Ort')),
          luecke,
          paar(_wahl('einstellungs_groesse', 'Einstellungsgröße', groessen), _wahl('perspektive', 'Perspektive', perspektiven)),
          luecke,
          paar(_wahl('kamera_bewegung', 'Kamerabewegung', bewegungen), _wahl('bildrate', 'Bildrate', bildraten)),
          luecke,
          paar(_feld('kamera', 'Kamera oder Gerät', vorschlaege: widget.kameras),
              _feld('objektiv', 'Objektiv', vorschlaege: widget.objektive)),
          luecke,
          paar(
            _feld('dauer', 'Dauer in Minuten', art: TextInputType.number),
            DropdownButtonFormField<String>(
              initialValue: _w['prio'] as String,
              decoration: const InputDecoration(labelText: 'Priorität'),
              items: [for (final e in ShotlistScene.prioLabels.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
              onChanged: (v) => _w['prio'] = v ?? 'soll',
            ),
          ),
          luecke,
          _feld('audio_sfx', 'Ton'),
          luecke,
          _feld('notizen', 'Notizen', zeilen: 2),
          luecke,
          AnhangListe(art: 'shotbild', bezug: widget.shot.id, knopf: 'Storyboard-Bild hinzufügen', nurBild: true),
          const SizedBox(height: 16),
          Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: [
            if (widget.neu) OutlinedButton(onPressed: () => _fertig(true), child: const Text('Speichern und nächste')),
            FilledButton(onPressed: () => _fertig(false), child: const Text('Speichern')),
          ]),
        ]),
      ),
    );
  }
}
