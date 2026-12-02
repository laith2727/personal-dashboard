import 'package:flutter/material.dart';

import '../../config/betrieb.dart';
import '../../models/equipment.dart';
import '../../models/project.dart';
import '../../services/ausruestung.dart';
import '../../services/edge_api.dart';
import '../../services/supabase_service.dart';

/// Ausrüstungsplaner: aus den Eckdaten eines Auftrags eine Packliste, auf Wunsch von der KI ergänzt.
class PlanerView extends StatefulWidget {
  const PlanerView({super.key, this.projekt});

  final Project? projekt;

  @override
  State<PlanerView> createState() => _PlanerViewState();
}

class _PlanerViewState extends State<PlanerView> {
  List<Project> _projekte = [];
  List<Equipment> _eigene = [];
  late Project? _projekt = widget.projekt;

  String _art = 'hochzeit';
  late bool _foto = widget.projekt?.typ != ProjektTyp.video;
  late bool _video = widget.projekt?.typ == ProjektTyp.video ||
      widget.projekt?.typ == ProjektTyp.kombi;
  bool _aussen = false, _wenigLicht = false, _ton = false, _drohne = false;
  double _stunden = 4;
  int _mbit = 100;
  final _besonderes = TextEditingController();

  /// Abgewählte Vorschläge und gewählte KI-Ergänzungen.
  final _ab = <String>{};
  final _kiWahl = <String>{};
  String? _kiText;
  bool _fragt = false;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  @override
  void dispose() {
    _besonderes.dispose();
    super.dispose();
  }

  void _melde(Object e) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', ''))));
  }

  Future<void> _laden() async {
    try {
      final p = await SupabaseService.getProjects();
      final e = await SupabaseService.getEquipment();
      if (!mounted) return;
      setState(() {
        _projekte = p
            .where((x) =>
                x.status != ProjektStatus.erledigt || x.id == _projekt?.id)
            .toList();
        _eigene = e;
        _projekt = _projekte.where((x) => x.id == _projekt?.id).firstOrNull;
      });
    } catch (e) {
      _melde(e);
    }
  }

  Auftrag get _auftrag => Auftrag(
      art: _art,
      foto: _foto,
      video: _video,
      stunden: _stunden,
      aussen: _aussen,
      wenigLicht: _wenigLicht,
      ton: _ton,
      drohne: _drohne,
      mbit: _mbit);

  Future<void> _frageKi(List<Posten> liste) async {
    final a = _auftrag;
    final daten = [
      'AUFTRAG: ${auftragsArten[a.art]}, ${[
        if (a.foto) 'Foto',
        if (a.video) 'Video'
      ].join(' und ')}, ${a.stunden} Stunden, ${a.aussen ? 'draußen' : 'drinnen'}${a.wenigLicht ? ', wenig Licht' : ''}',
      if (_projekt != null)
        'PROJEKT: ${_projekt!.titel}${(_projekt!.notizen ?? '').isEmpty ? '' : '. Notizen: ${_projekt!.notizen}'}',
      if (_projekt != null && _projekt!.shotlist.isNotEmpty)
        'SHOTLIST: ${_projekt!.shotlist.map((s) => '${s.einstellungsGroesse} ${s.kameraBewegung} ${s.beschreibung}').join('; ')}',
      if (_besonderes.text.trim().isNotEmpty)
        'BESONDERHEITEN: ${_besonderes.text.trim()}',
      'EIGENE AUSRÜSTUNG: ${_eigene.where((e) => e.status != 'verkauft').map((e) => '${e.name}${e.status == 'verfuegbar' ? '' : ' (${Equipment.statusLabels[e.status]})'}').join(', ')}',
      'BISHERIGE PACKLISTE: ${liste.map((p) => p.text).join(', ')}',
    ].join('\n');
    setState(() => _fragt = true);
    try {
      final antwort = await EdgeApi.askAssistant(
          'Planen Sie die Ausrüstung für diesen Auftrag. Nennen Sie zuerst kurz, welche meiner eigenen Geräte Sie wofür einsetzen würden, '
          'dann Risiken und was oft vergessen wird. Setzen Sie jeden Gegenstand oder jede Aufgabe, die auf der bisherigen Liste fehlt, '
          'in eine eigene Zeile, die mit "+ " beginnt.',
          null,
          daten: daten.length > 11000 ? daten.substring(0, 11000) : daten);
      if (mounted) {
        setState(() {
          _kiText = antwort;
          _kiWahl
            ..clear()
            ..addAll(kiPosten(antwort));
        });
      }
    } catch (e) {
      _melde(e);
    } finally {
      if (mounted) setState(() => _fragt = false);
    }
  }

  Future<void> _uebernehmen(List<Posten> liste) async {
    final p = _projekt;
    if (p == null)
      return _melde(
          'Wählen Sie oben ein Projekt, dessen Checkliste die Packliste bekommen soll.');
    try {
      // frisch laden, damit inzwischen abgehakte Punkte nicht überschrieben werden
      final aktuell =
          (await SupabaseService.getProjects()).firstWhere((x) => x.id == p.id);
      final da = aktuell.checkliste.map((c) => c.text).toSet();
      final neu = [
        for (final x in liste.where((x) => !_ab.contains(x.name)))
          'Einpacken: ${x.text}',
        for (final x in _kiWahl) 'Einpacken: $x',
      ].where((t) => !da.contains(t)).toList();
      await SupabaseService.saveProject(aktuell.copyWith(checkliste: [
        ...aktuell.checkliste,
        for (final t in neu) ChecklistItem(text: t)
      ]));
      _melde(
          '${neu.length} Punkte in die Checkliste von „${p.titel}“ übernommen.');
    } catch (e) {
      _melde(e);
    }
  }

  Widget _schalter(String name, bool an, ValueChanged<bool> setze) =>
      FilterChip(
          label: Text(name),
          selected: an,
          onSelected: (v) => setState(() => setze(v)));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final leise = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    final a = _auftrag;
    final liste = packvorschlag(a);
    final s = speicherbedarf(a);
    final gruppen = <String>{for (final p in liste) p.gruppe};
    return Scaffold(
      appBar: AppBar(title: const Text('Ausrüstungsplaner')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            DropdownButtonFormField<String?>(
              key: ValueKey('p${_projekte.length}'),
              initialValue: _projekt?.id,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Projekt'),
              items: [
                const DropdownMenuItem(
                    value: null, child: Text('– ohne Projekt –')),
                for (final p in _projekte)
                  DropdownMenuItem(value: p.id, child: Text(p.titel))
              ],
              onChanged: (v) => setState(() =>
                  _projekt = _projekte.where((p) => p.id == v).firstOrNull),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _art,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Art des Auftrags'),
              items: [
                for (final e in auftragsArten.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value))
              ],
              onChanged: (v) => setState(() {
                _art = v ?? _art;
                _ab.clear();
              }),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _schalter('Foto', _foto, (v) => _foto = v),
              _schalter('Video', _video, (v) => _video = v),
              _schalter('Draußen', _aussen, (v) => _aussen = v),
              _schalter('Wenig Licht', _wenigLicht, (v) => _wenigLicht = v),
              _schalter('Sprache aufnehmen', _ton, (v) => _ton = v),
              _schalter('Drohne', _drohne, (v) => _drohne = v),
            ]),
            const SizedBox(height: 12),
            Text('Dauer: ${_stunden.round()} Stunden'),
            Slider(
                value: _stunden,
                min: 1,
                max: 14,
                divisions: 13,
                label: '${_stunden.round()} h',
                onChanged: (v) => setState(() => _stunden = v)),
            if (_video)
              DropdownButtonFormField<int>(
                initialValue: _mbit,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Videoqualität'),
                items: [
                  for (final e in videoRaten.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value))
                ],
                onChanged: (v) => setState(() => _mbit = v ?? _mbit),
              ),
            const SizedBox(height: 12),
            Text(
                'Geschätzt: ${[
                  if (s.fotos > 0) '${s.fotos} Fotos',
                  if (s.videoMinuten > 0) '${s.videoMinuten} Minuten Video'
                ].join(', ')}, rund ${s.gb.ceil()} GB. Faustwerte, bitte an Ihre Arbeitsweise anpassen.',
                style: leise),
            for (final g in gruppen) ...[
              Padding(
                  padding: const EdgeInsets.only(top: 20, bottom: 4),
                  child: Text(g, style: theme.textTheme.titleMedium)),
              for (final p in liste.where((p) => p.gruppe == g))
                _zeile(p, leise),
            ],
            const Divider(height: 40),
            Text('Mit KI verfeinern', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
                'Gesendet werden Auftrag, Projekttitel, Notizen, Shotlist, Ihre Gerätenamen und diese Liste an ${Betrieb.lokal ? 'Ihren gewählten KI-Anbieter' : 'den KI-Dienst'}.',
                style: leise),
            const SizedBox(height: 8),
            TextField(
                controller: _besonderes,
                minLines: 2,
                maxLines: 5,
                decoration: const InputDecoration(
                    labelText: 'Besonderheiten',
                    hintText:
                        'Zum Beispiel: Kirche ohne Blitz, Flug ins Ausland, Kunde will Hochformat')),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _fragt ? null : () => _frageKi(liste),
                icon: _fragt
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.forum_outlined),
                label: const Text('KI fragen'),
              ),
            ),
            if (_kiText != null) ...[
              const SizedBox(height: 12),
              SelectableText(_kiText!),
              for (final x in kiPosten(_kiText!))
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(x),
                  value: _kiWahl.contains(x),
                  onChanged: (v) => setState(
                      () => v == true ? _kiWahl.add(x) : _kiWahl.remove(x)),
                ),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
                onPressed: () => _uebernehmen(liste),
                icon: const Icon(Icons.playlist_add_check),
                label: const Text('In die Projekt-Checkliste übernehmen')),
          ]),
        ),
      ),
    );
  }

  Widget _zeile(Posten p, TextStyle leise) {
    final treffer = passende(p, _eigene);
    final info = [
      if (p.grund.isNotEmpty) p.grund,
      if (treffer.isNotEmpty)
        'Bei Ihnen: ${treffer.take(3).map((e) => e.status == 'verfuegbar' ? e.name : '${e.name} (${Equipment.statusLabels[e.status] ?? e.status})').join(', ')}'
      else if (p.suche.isNotEmpty && _eigene.isNotEmpty)
        'nicht in Ihrem Equipment gefunden',
    ].join('\n');
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      dense: true,
      title: Text(p.text),
      subtitle: info.isEmpty ? null : Text(info, style: leise),
      value: !_ab.contains(p.name),
      onChanged: (v) =>
          setState(() => v == true ? _ab.remove(p.name) : _ab.add(p.name)),
    );
  }
}
