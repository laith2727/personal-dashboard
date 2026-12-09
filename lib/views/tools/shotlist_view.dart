import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/project.dart';
import '../../models/shotlist.dart';
import '../../services/shotlist_pdf.dart';
import '../../services/shotlist_plan.dart';
import '../../services/supabase_service.dart';
import '../widgets/confirm.dart';
import '../widgets/leer.dart';
import '../widgets/teilen_dialog.dart';
import 'am_set_view.dart';
import 'shot_formular.dart';
import '../widgets/wischbar.dart';

class ShotlistView extends StatefulWidget {
  final Project project;
  const ShotlistView({super.key, required this.project});

  @override
  State<ShotlistView> createState() => _ShotlistViewState();
}

class _ShotlistViewState extends State<ShotlistView> {
  List<ShotlistScene> _shots = [];
  Map<String, Uint8List> _bilder = {};
  List<String> _geraete = [];
  String _planId = '';
  int? _beginn;
  bool _laedt = true, _speichert = false, _ungespeichert = false, _storyboard = false;
  String _filter = 'alle'; // alle | offen | muss
  /// Kennungen der markierten Einstellungen; nicht leer heißt: Auswahlmodus.
  final Set<String> _wahl = {};

  @override
  void initState() {
    super.initState();
    // im Browser soll der Rechtsklick das Menü der App öffnen
    if (kIsWeb) BrowserContextMenu.disableContextMenu();
    _laden();
  }

  @override
  void dispose() {
    if (kIsWeb) BrowserContextMenu.enableContextMenu();
    super.dispose();
  }

  void _markiere(String id) => setState(() => _wahl.contains(id) ? _wahl.remove(id) : _wahl.add(id));

  Future<void> _rechtsklick(ShotlistScene s, Offset wo) async {
    final flaeche = Overlay.of(context).context.findRenderObject()! as RenderBox;
    final v = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(wo & Size.zero, Offset.zero & flaeche.size),
      items: [
        PopupMenuItem(value: 'wahl', child: Text(_wahl.contains(s.id) ? 'Auswahl aufheben' : 'Auswählen')),
        const PopupMenuItem(value: 'edit', child: Text('Bearbeiten')),
        const PopupMenuItem(value: 'del', child: Text('Löschen')),
      ],
    );
    if (v == 'wahl') _markiere(s.id);
    if (v == 'edit') await _bearbeite(shot: s);
    if (v == 'del') await _loesche(s);
  }

  Future<void> _loescheAuswahl() async {
    final ids = Set.of(_wahl);
    if (!await confirmDelete(context, ids.length == 1 ? '1 Einstellung löschen?' : '${ids.length} Einstellungen löschen?')) return;
    _wahl.clear();
    await _aendere(() => _shots.removeWhere((x) => ids.contains(x.id)));
    for (final id in ids) {
      await _loescheBilder(id);
    }
  }

  void _melde(Object e) {
    if (mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '').replaceFirst('FormatException: ', ''))));
  }

  Future<void> _laden() async {
    try {
      // den aktuellen Stand holen, die übergebene Fassung kann älter sein
      final p = (await SupabaseService.getProjects()).where((x) => x.id == widget.project.id).firstOrNull ?? widget.project;
      final plan = (await SupabaseService.getExtras('shotplan', bezug: p.id)).lastOrNull;
      final geraete = await SupabaseService.getEquipment();
      _shots = List.of(p.shotlist);
      _planId = plan?.id ?? '';
      _beginn = minuten(plan?.text('beginn') ?? '');
      _geraete = [
        for (final g in geraete)
          if (g.status != 'verkauft') g.name
      ]..sort();
      await _ladeBilder();
      // ältere Einträge ohne Kennung bekommen jetzt eine dauerhafte
      if (_shots.isNotEmpty) await _speichere();
    } catch (e) {
      _melde(e);
    } finally {
      if (mounted) setState(() => _laedt = false);
    }
  }

  Future<void> _ladeBilder() async {
    final bilder = <String, Uint8List>{};
    for (final e in await SupabaseService.getExtras('shotbild')) {
      if (e.bezug != null) bilder[e.bezug!] = base64Decode(e.text('daten'));
    }
    if (mounted) setState(() => _bilder = bilder);
  }

  Future<void> _speichere() async {
    _shots = nummeriert(_shots);
    if (mounted) setState(() => _speichert = true);
    try {
      await SupabaseService.saveShotlist(widget.project.copyWith(shotlist: _shots));
      _ungespeichert = false;
    } catch (e) {
      _ungespeichert = true;
      _melde('Speichern fehlgeschlagen: $e');
    } finally {
      if (mounted) setState(() => _speichert = false);
    }
  }

  Future<void> _aendere(VoidCallback fn) {
    setState(fn);
    return _speichere();
  }

  int _wo(String id) => _shots.indexWhere((s) => s.id == id);

  Future<void> _erledige(String id, bool erledigt) => _aendere(() {
        final i = _wo(id);
        if (i >= 0) _shots[i] = _shots[i].copyWith(istErledigt: erledigt);
      });

  List<String> _bisher(String Function(ShotlistScene) wert, [List<String> dazu = const []]) =>
      {for (final s in _shots) wert(s), ...dazu}.where((t) => t.isNotEmpty).toList();

  /// Öffnet das Formular; [stelle] ist der Platz einer neuen Einstellung.
  Future<void> _bearbeite({ShotlistScene? shot, int? stelle}) async {
    final neu = shot == null;
    var platz = stelle ?? _shots.length;
    final vorher = platz > 0 ? _shots[platz - 1] : null;
    final entwurf = shot ??
        ShotlistScene(szene: vorher?.szene ?? '', ort: vorher?.ort ?? '', kamera: vorher?.kamera ?? '', objektiv: vorher?.objektiv ?? '');
    final r = await showModalBottomSheet<ShotErgebnis>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 720),
      builder: (_) => ShotFormular(
          shot: entwurf, neu: neu, kameras: _bisher((s) => s.kamera, _geraete), objektive: _bisher((s) => s.objektiv, _geraete)),
    );
    if (r == null) {
      if (neu) await _loescheBilder(entwurf.id); // Bild eines verworfenen Entwurfs
      await _ladeBilder();
      return;
    }
    await _aendere(() {
      if (neu) {
        _shots.insert(platz.clamp(0, _shots.length), r.shot);
      } else {
        final i = _wo(r.shot.id);
        if (i >= 0) _shots[i] = r.shot;
      }
    });
    await _ladeBilder();
    if (r.weiter && mounted) await _bearbeite(stelle: platz + 1);
  }

  Future<void> _loescheBilder(String id) async {
    for (final e in await SupabaseService.getExtras('shotbild', bezug: id)) {
      await SupabaseService.deleteExtra(e.id);
    }
  }

  Future<void> _loesche(ShotlistScene s) async {
    if (!await confirmDelete(context, 'Einstellung ${s.szeneNummer} löschen?')) return;
    await _aendere(() => _shots.removeWhere((x) => x.id == s.id));
    await _loescheBilder(s.id);
  }

  Future<void> _verdopple(ShotlistScene s) async {
    final kopie = s.copyWith(neueKennung: true, istErledigt: false);
    await _aendere(() => _shots.insert(_wo(s.id) + 1, kopie));
  }

  Future<void> _setzeBeginn() async {
    final t = await showTimePicker(
      context: context,
      helpText: 'Drehbeginn',
      initialTime: TimeOfDay(hour: (_beginn ?? 540) ~/ 60, minute: (_beginn ?? 540) % 60),
    );
    if (t == null) return;
    final min = t.hour * 60 + t.minute;
    try {
      await SupabaseService.saveExtra('shotplan', {'beginn': uhrzeit(min)}, id: _planId, bezug: widget.project.id);
      _planId = (await SupabaseService.getExtras('shotplan', bezug: widget.project.id)).lastOrNull?.id ?? '';
      if (mounted) setState(() => _beginn = min);
    } catch (e) {
      _melde(e);
    }
  }

  Future<void> _vorlage(String name) => _aendere(() => _shots.addAll(vorlage(name)));

  Future<void> _importiere() async {
    try {
      final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['csv'], withData: true);
      final bytes = r?.files.single.bytes;
      if (bytes == null) return;
      final neu = ausCsv(utf8.decode(bytes, allowMalformed: true));
      await _aendere(() => _shots.addAll(neu));
      _melde('${neu.length} Einstellungen übernommen');
    } catch (e) {
      _melde(e);
    }
  }

  Future<void> _pdf() async {
    var storyboard = _storyboard, nurOffene = false, mitBildern = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Shotlist als PDF'),
          content: SizedBox(
            width: 360,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Tabelle')),
                  ButtonSegment(value: true, label: Text('Storyboard'))
                ],
                selected: {storyboard},
                onSelectionChanged: (v) => setD(() => storyboard = v.first),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Nur offene Einstellungen'),
                  value: nurOffene,
                  onChanged: (v) => setD(() => nurOffene = v)),
              if (!storyboard)
                SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Mit Bildern'),
                    value: mitBildern,
                    onChanged: (v) => setD(() => mitBildern = v)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Erstellen')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      final bytes = await shotlistPdf(widget.project.titel, _shots,
          beginn: _beginn, bilder: storyboard || mitBildern ? _bilder : const {}, storyboard: storyboard, nurOffene: nurOffene);
      await teile(bytes, 'Shotlist-${dateiname(widget.project.titel)}.pdf', betreff: 'Shotlist ${widget.project.titel}');
    } catch (e) {
      _melde('PDF fehlgeschlagen: $e');
    }
  }

  Future<void> _menue(String v) async {
    if (v == 'beginn') return _setzeBeginn();
    if (v == 'import') return _importiere();
    if (v == 'export') return teile(utf8.encode('﻿${alsCsv(_shots)}'), 'Shotlist-${dateiname(widget.project.titel)}.csv');
    if (v.startsWith('v:')) return _vorlage(v.substring(2));
  }

  Future<void> _amSet() async {
    await Navigator.push(context,
        MaterialPageRoute<void>(builder: (_) => AmSetView(shots: () => _shots, bilder: _bilder, beginn: _beginn, erledige: _erledige)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fertig = _shots.where((s) => s.istErledigt).length;
    final sichtbar = _shots.where((s) => _filter == 'alle' || (_filter == 'offen' ? !s.istErledigt : s.prio == 'muss')).toList();
    final plan = zeitplan(_shots, _beginn);
    final dauer = gesamtdauer(_shots);
    final seite = Scaffold(
      appBar: _wahl.isNotEmpty
          ? AppBar(
              leading: IconButton(tooltip: 'Auswahl beenden', icon: const Icon(Icons.close), onPressed: () => setState(_wahl.clear)),
              title: Text('${_wahl.length} ausgewählt'),
              actions: [
                IconButton(
                    tooltip: 'Alle sichtbaren auswählen',
                    icon: const Icon(Icons.select_all),
                    onPressed: () => setState(() => _wahl.addAll(sichtbar.map((s) => s.id)))),
                IconButton(tooltip: 'Ausgewählte löschen', icon: const Icon(Icons.delete_outline), onPressed: _loescheAuswahl),
              ],
            )
          : AppBar(
        title: Text(widget.project.titel, overflow: TextOverflow.ellipsis),
        actions: [
          if (_speichert)
            const Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
          else if (_ungespeichert)
            IconButton(tooltip: 'Erneut speichern', onPressed: _speichere, icon: const Icon(Icons.cloud_off)),
          IconButton(tooltip: 'Am Set', onPressed: _shots.isEmpty ? null : _amSet, icon: const Icon(Icons.play_circle_outline)),
          IconButton(tooltip: 'Als PDF teilen', onPressed: _shots.isEmpty ? null : _pdf, icon: const Icon(Icons.picture_as_pdf_outlined)),
          PopupMenuButton<String>(
            tooltip: 'Mehr',
            onSelected: _menue,
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'beginn', child: Text('Drehbeginn festlegen')),
              for (final n in vorlagenNamen) PopupMenuItem(value: 'v:$n', child: Text('Vorlage einfügen: $n')),
              const PopupMenuItem(value: 'import', child: Text('Aus CSV importieren')),
              if (_shots.isNotEmpty) const PopupMenuItem(value: 'export', child: Text('Als CSV exportieren')),
            ],
          ),
        ],
      ),
      floatingActionButton: _laedt || _wahl.isNotEmpty
          ? null
          : FloatingActionButton.extended(onPressed: () => _bearbeite(), icon: const Icon(Icons.add), label: const Text('Einstellung')),
      body: _laedt
          ? const Center(child: CircularProgressIndicator())
          : _shots.isEmpty
              ? ListView(children: [
                  LeerZustand(
                    icon: Icons.movie_creation_outlined,
                    titel: 'Noch keine Einstellungen',
                    text: 'Legen Sie die erste an oder beginnen Sie mit einer Vorlage.',
                    aktion: 'Erste Einstellung anlegen',
                    onAktion: () => _bearbeite(),
                  ),
                  Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
                    for (final n in vorlagenNamen) ActionChip(label: Text('Vorlage $n'), onPressed: () => _vorlage(n)),
                  ]),
                ])
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1000),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Text([
                            '$fertig von ${_shots.length} im Kasten',
                            if (dauer > 0) 'Dauer ${dauerText(dauer)}',
                            if (_beginn != null) '${uhrzeit(_beginn!)} bis ${uhrzeit(_beginn! + dauer)} Uhr',
                          ].join('  ·  ')),
                          const SizedBox(height: 8),
                          LinearProgressIndicator(value: fertig / _shots.length),
                          const SizedBox(height: 12),
                          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                            SegmentedButton<bool>(
                              segments: const [
                                ButtonSegment(value: false, icon: Icon(Icons.view_list_outlined), label: Text('Liste')),
                                ButtonSegment(value: true, icon: Icon(Icons.grid_view_outlined), label: Text('Storyboard')),
                              ],
                              selected: {_storyboard},
                              onSelectionChanged: (v) => setState(() => _storyboard = v.first),
                            ),
                            for (final f in const [('alle', 'Alle'), ('offen', 'Offen'), ('muss', 'Muss')])
                              FilterChip(label: Text(f.$2), selected: _filter == f.$1, onSelected: (_) => setState(() {
                                    _filter = f.$1;
                                    _wahl.clear();
                                  })),
                          ]),
                        ]),
                      ),
                      Expanded(
                        child: sichtbar.isEmpty
                            ? Center(child: Text('Keine Treffer.', style: TextStyle(color: theme.colorScheme.onSurfaceVariant)))
                            : _storyboard
                                ? _raster(sichtbar)
                                : _liste(sichtbar, plan),
                      ),
                    ]),
                  ),
                ),
    );
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => setState(_wahl.clear)},
      child: Focus(
        autofocus: true,
        child: PopScope(
          // „Zurück“ beendet zuerst die Auswahl
          canPop: _wahl.isEmpty,
          onPopInvokedWithResult: (weg, _) {
            if (!weg) setState(_wahl.clear);
          },
          child: seite,
        ),
      ),
    );
  }

  Widget _mehr(ShotlistScene s) => PopupMenuButton<String>(
        tooltip: 'Mehr',
        onSelected: (v) {
          if (v == 'edit') _bearbeite(shot: s);
          if (v == 'copy') _verdopple(s);
          if (v == 'insert') _bearbeite(stelle: _wo(s.id) + 1);
          if (v == 'del') _loesche(s);
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'edit', child: Text('Bearbeiten')),
          PopupMenuItem(value: 'copy', child: Text('Duplizieren')),
          PopupMenuItem(value: 'insert', child: Text('Darunter einfügen')),
          PopupMenuItem(value: 'del', child: Text('Löschen')),
        ],
      );

  Widget _liste(List<ShotlistScene> sichtbar, Map<String, String> plan) {
    final theme = Theme.of(context);
    final leise = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    final sortierbar = _filter == 'alle' && _wahl.isEmpty;
    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 96),
      buildDefaultDragHandles: false,
      itemCount: sichtbar.length,
      onReorder: (o, n) {
        if (!sortierbar) return;
        _aendere(() {
          if (n > o) n -= 1;
          _shots.insert(n, _shots.removeAt(o));
        });
      },
      itemBuilder: (_, i) {
        final s = sichtbar[i];
        final neueSzene = s.szene.isNotEmpty && (i == 0 || sichtbar[i - 1].szene != s.szene);
        final technik = [s.einstellungsGroesse, s.perspektive, s.kameraBewegung, s.objektiv, s.kamera, s.bildrate]
            .where((t) => t.isNotEmpty)
            .join(' · ');
        final rest =
            [if (s.ort.isNotEmpty) s.ort, if (s.audioSfx.isNotEmpty) 'Ton: ${s.audioSfx}', if (s.notizen.isNotEmpty) s.notizen].join(' · ');
        final zeit = [if (plan[s.id] != null) plan[s.id]!, if (s.dauer > 0) dauerText(s.dauer)].join(' · ');
        return Column(key: ValueKey(s.id), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (neueSzene)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
              child: Text('${s.szene}  ·  ${dauerText(gesamtdauer(_shots.where((x) => x.szene == s.szene)))}',
                  style: theme.textTheme.titleSmall),
            ),
          Wischbar(rand: const EdgeInsets.only(bottom: 8), aktionen: _wahl.isNotEmpty ? const [] : [WischAktion('Duplizieren', Icons.copy, () => _verdopple(s)), WischAktion.loeschen(() => _loesche(s))], child: Card(
            margin: const EdgeInsets.only(bottom: 8),
            color: _wahl.contains(s.id) ? theme.colorScheme.primary.withOpacity(0.18) : null,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _wahl.isEmpty ? _bearbeite(shot: s) : _markiere(s.id),
              onLongPress: () => _markiere(s.id),
              onSecondaryTapUp: (d) => _rechtsklick(s, d.globalPosition),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (_wahl.isEmpty)
                    Checkbox(value: s.istErledigt, onChanged: (v) => _erledige(s.id, v ?? false))
                  else
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Icon(_wahl.contains(s.id) ? Icons.check_circle : Icons.circle_outlined,
                          color: theme.colorScheme.primary, semanticLabel: _wahl.contains(s.id) ? 'Ausgewählt' : 'Nicht ausgewählt'),
                    ),
                  if (_bilder[s.id] != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 12, top: 4),
                      child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: Image.memory(_bilder[s.id]!, width: 88, height: 56, fit: BoxFit.cover, gaplessPlayback: true)),
                    ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${s.szeneNummer}. ${s.beschreibung.isEmpty ? 'Ohne Beschreibung' : s.beschreibung}',
                            style: TextStyle(decoration: s.istErledigt ? TextDecoration.lineThrough : null)),
                        if (technik.isNotEmpty) Text(technik, style: leise),
                        if (rest.isNotEmpty) Text(rest, style: leise, maxLines: 2, overflow: TextOverflow.ellipsis),
                        if (zeit.isNotEmpty || s.prio == 'muss')
                          Text([zeit, if (s.prio == 'muss') 'Muss'].where((t) => t.isNotEmpty).join(' · '),
                              style: TextStyle(color: theme.colorScheme.primary)),
                      ]),
                    ),
                  ),
                  if (_wahl.isEmpty) _mehr(s),
                  if (sortierbar)
                    ReorderableDragStartListener(
                        index: i, child: const Padding(padding: EdgeInsets.all(12), child: Icon(Icons.drag_handle))),
                ]),
              ),
            ),
          )),
        ]);
      },
    );
  }

  Widget _raster(List<ShotlistScene> sichtbar) {
    final scheme = Theme.of(context).colorScheme;
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 96),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 320, mainAxisExtent: 264, crossAxisSpacing: 8, mainAxisSpacing: 8),
      itemCount: sichtbar.length,
      itemBuilder: (_, i) {
        final s = sichtbar[i];
        return Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          shape: _wahl.contains(s.id)
              ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: scheme.primary, width: 2))
              : null,
          child: InkWell(
            onTap: () => _wahl.isEmpty ? _bearbeite(shot: s) : _markiere(s.id),
            onLongPress: () => _markiere(s.id),
            onSecondaryTapUp: (d) => _rechtsklick(s, d.globalPosition),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(
                height: 160,
                child: _bilder[s.id] != null
                    ? Image.memory(_bilder[s.id]!, fit: BoxFit.cover, gaplessPlayback: true)
                    : ColoredBox(color: scheme.surfaceContainerHigh, child: Icon(Icons.image_outlined, color: scheme.outline)),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 0, 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${s.szeneNummer}. ${s.beschreibung}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(decoration: s.istErledigt ? TextDecoration.lineThrough : null)),
                        Text([s.einstellungsGroesse, s.kameraBewegung].where((t) => t.isNotEmpty).join(' · '),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: scheme.onSurfaceVariant)),
                      ]),
                    ),
                    if (_wahl.isEmpty)
                      _mehr(s)
                    else
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Icon(_wahl.contains(s.id) ? Icons.check_circle : Icons.circle_outlined,
                            color: scheme.primary, semanticLabel: _wahl.contains(s.id) ? 'Ausgewählt' : 'Nicht ausgewählt'),
                      ),
                  ]),
                ),
              ),
            ]),
          ),
        );
      },
    );
  }
}
