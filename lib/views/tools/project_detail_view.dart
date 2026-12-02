import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/project.dart';
import '../../services/supabase_service.dart';
import '../widgets/projekt_bezug.dart';
import 'galerien_view.dart';
import '../widgets/anhang_dialog.dart';
import '../../models/location.dart';
import '../../services/drehplan.dart';

final _money = NumberFormat.currency(locale: 'de_DE', symbol: '€');
final _date = DateFormat('dd.MM.yyyy');

const _vorlagen = <String, List<String>>{
  'foto': [
    'Briefing & Ziele klären',
    'Moodboard / Referenzen',
    'Location klären & Genehmigung',
    'Model-/Property-Release',
    'Equipment packen & Akkus laden',
    'Shooting durchführen',
    'Backup der Daten (2 Orte)',
    'Auswahl treffen',
    'Retusche & Farbkorrektur',
    'Galerie ausliefern',
    'Rechnung stellen',
  ],
  'video': [
    'Briefing & Ziele klären',
    'Konzept & Storyboard',
    'Shotlist fertig',
    'Location & Drehgenehmigung',
    'Releases einholen',
    'Equipment packen & Akkus laden',
    'Dreh durchführen',
    'Backup der Daten (2 Orte)',
    'Schnitt',
    'Color Grading & Sounddesign',
    'Abnahme durch Kunde',
    'Export & Auslieferung',
    'Rechnung stellen',
  ],
  'gespraech': [
    'Termin & Ziel klären',
    'Fragen / Gesprächsleitfaden',
    'Angebot besprechen',
    'Nachfassen',
  ],
  'kombi': [
    'Briefing & Ziele klären',
    'Konzept & Shotlist',
    'Location & Genehmigungen',
    'Releases einholen',
    'Equipment packen',
    'Foto-Shooting',
    'Video-Dreh',
    'Backup der Daten (2 Orte)',
    'Bearbeitung Foto',
    'Schnitt & Grading Video',
    'Auslieferung',
    'Rechnung stellen',
  ],
};

class ProjectDetailView extends StatefulWidget {
  final Project project;
  const ProjectDetailView({super.key, required this.project});

  @override
  State<ProjectDetailView> createState() => _ProjectDetailViewState();
}

class _ProjectDetailViewState extends State<ProjectDetailView> {
  late Project _p = widget.project;
  late final _budget = TextEditingController(
      text: _p.budget == null ? '' : _p.budget!.toString().replaceAll('.', ','));
  late final _link = TextEditingController(text: _p.lieferLink ?? '');
  late final _notizen = TextEditingController(text: _p.notizen ?? '');
  final _neu = TextEditingController();

  double _einnahmen = 0, _ausgaben = 0, _stunden = 0, _offen = 0;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _stats();
  }

  @override
  void dispose() {
    _budget.dispose();
    _link.dispose();
    _notizen.dispose();
    _neu.dispose();
    super.dispose();
  }

  void _msg(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _stats() async {
    try {
      final r = await Future.wait([
        SupabaseService.getFinanzen(),
        SupabaseService.getZeiten(),
        SupabaseService.getDokumente(),
      ]);
      final fin = (r[0] as List).where((f) => f.projektId == _p.id);
      final zeit = (r[1] as List).where((z) => z.projektId == _p.id);
      final dok = (r[2] as List)
          .where((d) => d.projektId == _p.id && d.typ == 'rechnung' && d.status != 'bezahlt' && d.status != 'storniert');
      if (!mounted) return;
      setState(() {
        _einnahmen = fin.where((f) => f.istEinnahme).fold(0.0, (s, f) => s + f.betrag);
        _ausgaben = fin.where((f) => !f.istEinnahme).fold(0.0, (s, f) => s + f.betrag);
        _stunden = zeit.fold(0.0, (s, z) => s + z.dauer.inSeconds / 3600);
        _offen = dok.fold(0.0, (s, d) => s + d.brutto);
      });
    } catch (_) {}
  }

  Future<void> _drehplan() async {
    try {
      final orte = await SupabaseService.getLocations();
      final termine = await SupabaseService.getCalendarItems();
      final bilder = await SupabaseService.getExtras('bild', bezug: _p.id);
      if (!mounted) return;
      final naechster = (termine.where((t) => t.projektId == _p.id && !t.erledigt && !t.datumZeit.isBefore(DateUtils.dateOnly(DateTime.now()))).toList()
            ..sort((a, b) => a.datumZeit.compareTo(b.datumZeit)))
          .firstOrNull;
      final tag = await showDatePicker(
          context: context, helpText: 'Drehtag', initialDate: naechster?.datumZeit ?? _p.deadline ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
      if (tag == null || !mounted) return;
      final ort = orte.isEmpty
          ? null
          : await showDialog<LocationItem>(
              context: context,
              builder: (ctx) => SimpleDialog(title: const Text('Drehort'), children: [
                for (final o in orte) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, o), child: Text(o.name)),
                SimpleDialogOption(onPressed: () => Navigator.pop(ctx), child: const Text('Ohne Ort')),
              ]),
            );
      await shareDrehplan(_p, tag, ort, termine, bilder);
    } catch (e) {
      _msg('Drehplan fehlgeschlagen: $e');
    }
  }

  Future<void> _persist([Project? p]) async {
    final next = p ?? _p;
    setState(() {
      _p = next;
      _saving = true;
    });
    try {
      await SupabaseService.saveProject(next);
    } catch (e) {
      _msg('Speichern fehlgeschlagen: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveFields() async {
    final b = double.tryParse(_budget.text.trim().replaceAll(',', '.'));
    await _persist(_p.copyWith(
      budget: b,
      clearBudget: _budget.text.trim().isEmpty,
      lieferLink: _link.text.trim(),
      notizen: _notizen.text.trim(),
    ));
    _msg('Gespeichert');
  }

  Future<void> _pickDeadline() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _p.deadline ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) await _persist(_p.copyWith(deadline: d));
  }

  void _addItem(String text) {
    if (text.trim().isEmpty) return;
    _persist(_p.copyWith(
        checkliste: [..._p.checkliste, ChecklistItem(text: text.trim())]));
    _neu.clear();
  }

  void _applyTemplate() {
    final existing = _p.checkliste.map((c) => c.text).toSet();
    final neu = (_vorlagen[_p.typ.db] ?? [])
        .where((t) => !existing.contains(t))
        .map((t) => ChecklistItem(text: t));
    _persist(_p.copyWith(checkliste: [..._p.checkliste, ...neu]));
  }

  @override
  Widget build(BuildContext context) {
    final done = _p.checkliste.where((c) => c.done).length;
    final total = _p.checkliste.length;
    final budgetRest = _p.budget == null ? null : _p.budget! - _ausgaben;
    final theme = Theme.of(context);

    Widget stat(String l, String v, {Color? color}) => Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l, style: theme.textTheme.bodySmall),
                  const SizedBox(height: 4),
                  Text(v,
                      style: theme.textTheme.titleMedium?.copyWith(color: color)),
                ],
              ),
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: Text(_p.titel, overflow: TextOverflow.ellipsis),
        actions: [
          if (_saving)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2)),
            ),
          IconButton(tooltip: 'Drehplan als PDF', icon: const Icon(Icons.picture_as_pdf_outlined), onPressed: _drehplan),
          TextButton.icon(
            onPressed: () => Navigator.pushNamed(context, '/shotlist', arguments: _p),
            icon: const Icon(Icons.movie_creation_outlined),
            label: const Text('Shotlist'),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(children: [
                stat('Einnahmen', _money.format(_einnahmen), color: Colors.green),
                stat('Ausgaben', _money.format(_ausgaben), color: Color(0xFFE5484D)),
              ]),
              Row(children: [
                stat('Gewinn', _money.format(_einnahmen - _ausgaben)),
                stat('Stunden', _stunden.toStringAsFixed(1)),
              ]),
              Row(children: [
                stat('Offene Rechnungen', _money.format(_offen)),
                stat('Budget übrig',
                    budgetRest == null ? '–' : _money.format(budgetRest),
                    color: (budgetRest ?? 0) < 0 ? Color(0xFFE5484D) : null),
              ]),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 200,
                    child: TextField(
                      controller: _budget,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Budget (€)'),
                    ),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.flag_outlined),
                    label: Text(_p.deadline == null
                        ? 'Deadline setzen'
                        : 'Deadline ${_date.format(_p.deadline!)}'),
                    onPressed: _pickDeadline,
                  ),
                  if (_p.deadline != null)
                    IconButton(
                      tooltip: 'Deadline entfernen',
                      icon: const Icon(Icons.close),
                      onPressed: () => _persist(_p.copyWith(clearDeadline: true)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _link,
                      decoration: const InputDecoration(
                          labelText: 'Lieferlink (Galerie / Download)'),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Öffnen',
                    icon: const Icon(Icons.open_in_new),
                    onPressed: () {
                      final u = Uri.tryParse(_link.text.trim());
                      if (u != null && u.hasScheme) {
                        launchUrl(u, mode: LaunchMode.externalApplication);
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notizen,
                minLines: 3,
                maxLines: 8,
                decoration: const InputDecoration(labelText: 'Notizen'),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                    onPressed: _saveFields, child: const Text('Details speichern')),
              ),
              const Divider(height: 40),
              Text('Moodboard', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              AnhangListe(art: 'bild', bezug: _p.id, knopf: 'Referenzbild hinzufügen', nurBild: true),
              const Divider(height: 40),
              Text('Galerien', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              GalerieListe(projektId: _p.id),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.backpack_outlined),
                  label: const Text('Ausrüstung planen'),
                  onPressed: () async {
                    await Navigator.pushNamed(context, '/planer', arguments: _p);
                    final neu = (await SupabaseService.getProjects()).where((x) => x.id == _p.id).firstOrNull;
                    // der Planer ergänzt die Checkliste: den neuen Stand übernehmen, bevor hier wieder gespeichert wird
                    if (neu != null && mounted) setState(() => _p = neu);
                  },
                ),
              ),
              const SizedBox(height: 16),
              ProjektBezug(
                projekt: _p,
                onGeaendert: _stats,
                onPackliste: (punkte) {
                  final da = _p.checkliste.map((c) => c.text).toSet();
                  _persist(_p.copyWith(checkliste: [..._p.checkliste, for (final t in punkte) if (!da.contains(t)) ChecklistItem(text: t)]));
                  _msg('Zur Checkliste hinzugefügt');
                },
              ),
              const Divider(height: 40),
              Row(
                children: [
                  Expanded(
                    child: Text('Checkliste ($done/$total)',
                        style: theme.textTheme.titleMedium),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.auto_awesome_outlined),
                    label: const Text('Vorlage laden'),
                    onPressed: _applyTemplate,
                  ),
                ],
              ),
              if (total > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: LinearProgressIndicator(value: total == 0 ? 0 : done / total),
                ),
              for (var i = 0; i < _p.checkliste.length; i++)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _p.checkliste[i].done,
                  title: Text(
                    _p.checkliste[i].text,
                    style: TextStyle(
                        decoration: _p.checkliste[i].done
                            ? TextDecoration.lineThrough
                            : null),
                  ),
                  secondary: IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      final l = [..._p.checkliste]..removeAt(i);
                      _persist(_p.copyWith(checkliste: l));
                    },
                  ),
                  onChanged: (v) {
                    final l = [..._p.checkliste];
                    l[i] = l[i].copyWith(done: v ?? false);
                    _persist(_p.copyWith(checkliste: l));
                  },
                ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _neu,
                      decoration: const InputDecoration(hintText: 'Neuer Punkt…'),
                      onSubmitted: _addItem,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add),
                    onPressed: () => _addItem(_neu.text),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
