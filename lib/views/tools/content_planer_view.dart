import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/calendar.dart';
import '../../models/content_plan.dart';
import '../../models/customer.dart';
import '../../models/project.dart';
import '../../services/social_analytics.dart';
import '../../services/supabase_service.dart';
import '../widgets/confirm.dart';

final _datumFmt = DateFormat('dd.MM.yyyy HH:mm');
final _kurzFmt = DateFormat('dd.MM. HH:mm');

String? _opt(TextEditingController c) {
  final t = c.text.trim();
  return t.isEmpty ? null : t;
}

Widget _begrenzt(Widget child) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: child,
      ),
    );

int _anzahlHashtags(String text) =>
    text.split(RegExp(r'\s+')).where((w) => w.startsWith('#')).length;

class ContentPlanerView extends StatefulWidget {
  const ContentPlanerView({super.key});

  @override
  State<ContentPlanerView> createState() => _ContentPlanerViewState();
}

class _ContentPlanerViewState extends State<ContentPlanerView> {
  List<ContentPlanItem> _items = [];
  List<Project> _projekte = [];
  List<Customer> _kunden = [];
  bool _loading = true;
  String _ansicht = 'board'; // board | liste | agenda
  String? _filterPlattform;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await SupabaseService.getContentPlan();
      final projekte = await SupabaseService.getProjects();
      final kunden = await SupabaseService.getCustomers();
      if (!mounted) return;
      setState(() {
        _items = items;
        _projekte = projekte;
        _kunden = kunden;
      });
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showError(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Fehler: ${e.toString().replaceFirst('Exception: ', '')}')),
    );
  }

  void _msg(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  String? _projektName(String? id) {
    if (id == null) return null;
    for (final p in _projekte) {
      if (p.id == id) return p.titel;
    }
    return null;
  }

  String? _kundenName(String? id) {
    if (id == null) return null;
    for (final k in _kunden) {
      if (k.id == id) return k.name;
    }
    return null;
  }

  List<ContentPlanItem> get _sortiert {
    final liste = _filterPlattform == null
        ? [..._items]
        : _items.where((i) => i.plattform == _filterPlattform).toList();
    liste.sort((a, b) {
      final da = a.geplantFuer;
      final db = b.geplantFuer;
      if (da == null && db == null) return b.createdAt.compareTo(a.createdAt);
      if (da == null) return 1;
      if (db == null) return -1;
      return da.compareTo(db);
    });
    return liste;
  }

  Future<void> _oeffnen([ContentPlanItem? item]) async {
    final geaendert = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => _ContentEditView(item: item, projekte: _projekte, kunden: _kunden),
      ),
    );
    if (geaendert == true) await _load();
  }

  Future<void> _statusSetzen(ContentPlanItem item, String status) async {
    try {
      await SupabaseService.saveContentPlan(item.copyWith(status: status));
      await _load();
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _duplizieren(ContentPlanItem item) async {
    try {
      await SupabaseService.saveContentPlan(
        item.copyWith(id: '', titel: '${item.titel} (Kopie)', createdAt: DateTime.now()),
      );
      await _load();
      _msg('Eintrag dupliziert');
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _loeschen(ContentPlanItem item) async {
    final ok = await confirmDelete(
      context,
      '„${item.titel}“ löschen?',
      hint: 'Der Eintrag wird dauerhaft entfernt.',
    );
    if (!ok) return;
    try {
      await SupabaseService.deleteContentPlan(item.id);
      await _load();
      _msg('Eintrag gelöscht');
    } catch (e) {
      _showError(e);
    }
  }

  void _menuAktion(ContentPlanItem item, String aktion) {
    if (aktion == 'bearbeiten') {
      _oeffnen(item);
    } else if (aktion == 'kalender') {
      _inKalender(item);
    } else if (aktion == 'duplizieren') {
      _duplizieren(item);
    } else if (aktion == 'loeschen') {
      _loeschen(item);
    } else if (aktion.startsWith('status:')) {
      _statusSetzen(item, aktion.substring('status:'.length));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Content-Planer')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _oeffnen(),
        icon: const Icon(Icons.add),
        label: const Text('Idee'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _begrenzt(
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                            value: 'board', label: Text('Board'), icon: Icon(Icons.view_week_outlined)),
                        ButtonSegment(
                            value: 'liste', label: Text('Liste'), icon: Icon(Icons.view_list_outlined)),
                        ButtonSegment(
                            value: 'agenda', label: Text('Agenda'), icon: Icon(Icons.today_outlined)),
                      ],
                      selected: {_ansicht},
                      onSelectionChanged: (s) => setState(() => _ansicht = s.first),
                    ),
                  ),
                  _filterChips(),
                  Expanded(
                    child: switch (_ansicht) {
                      'liste' => _liste(),
                      'agenda' => _agenda(),
                      _ => _board(),
                    },
                  ),
                ],
              ),
            ),
    );
  }

  Widget _filterChips() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          ChoiceChip(
            label: const Text('Alle'),
            selected: _filterPlattform == null,
            onSelected: (_) => setState(() => _filterPlattform = null),
          ),
          for (final e in ContentPlanItem.plattformLabels.entries)
            ChoiceChip(
              label: Text(e.value),
              selected: _filterPlattform == e.key,
              onSelected: (_) => setState(() => _filterPlattform = e.key),
            ),
        ],
      ),
    );
  }

  Widget _board() {
    final breite = MediaQuery.sizeOf(context).width;
    final spaltenBreite = breite < 600 ? breite * 0.85 : 280.0;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final e in ContentPlanItem.statusLabels.entries)
            SizedBox(
              width: spaltenBreite,
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: _spalte(e.key, e.value),
              ),
            ),
        ],
      ),
    );
  }

  Widget _spalte(String status, String label) {
    final theme = Theme.of(context);
    final liste = _items
        .where((i) => i.status == status && (_filterPlattform == null || i.plattform == _filterPlattform))
        .toList();
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: Text('$label (${liste.length})', style: theme.textTheme.titleSmall),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: liste.isEmpty ? 1 : liste.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) => liste.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Keine Einträge',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
                        ),
                      )
                    : _karte(liste[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _liste() {
    final liste = _sortiert;
    return RefreshIndicator(
      onRefresh: _load,
      child: liste.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(32),
              children: [
                Text(
                  _items.isEmpty
                      ? 'Noch keine Ideen. Tippen Sie auf „Idee“, um die erste anzulegen.'
                      : 'Keine Einträge für diesen Filter.',
                  textAlign: TextAlign.center,
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              itemCount: liste.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) => _karte(liste[i]),
            ),
    );
  }

  Widget _agenda() {
    final liste = _sortiert;
    if (liste.isEmpty) return _liste();
    final tf = DateFormat('EEEE, d. MMMM yyyy', 'de');
    final children = <Widget>[];
    String? letzter;
    for (final i in liste) {
      final kopf = i.geplantFuer == null ? 'Ohne Termin' : tf.format(i.geplantFuer!);
      if (kopf != letzter) {
        children.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
          child: Text(kopf, style: Theme.of(context).textTheme.titleSmall),
        ));
        letzter = kopf;
      }
      children.add(Padding(padding: const EdgeInsets.only(bottom: 8), child: _karte(i)));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        children: children,
      ),
    );
  }

  bool _ueberfaellig(ContentPlanItem i) =>
      i.geplantFuer != null && i.status != 'veroeffentlicht' && i.geplantFuer!.isBefore(DateTime.now());

  Future<void> _inKalender(ContentPlanItem item) async {
    final d = item.geplantFuer;
    if (d == null) {
      _msg('Bitte zuerst ein Datum festlegen.');
      return;
    }
    try {
      await SupabaseService.saveCalendarItem(CalendarItem(
        typ: 'task',
        titel: 'Posten: ${item.titel}',
        datumZeit: d,
        projektId: item.projektId,
        kundeId: item.kundeId,
        notizen: '${ContentPlanItem.plattformLabels[item.plattform] ?? item.plattform}, '
            '${ContentPlanItem.formatLabels[item.format] ?? item.format}',
      ));
      _msg('Im Kalender eingetragen');
    } catch (e) {
      _showError(e);
    }
  }

  Widget _karte(ContentPlanItem item) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final zuordnung = [_projektName(item.projektId), _kundenName(item.kundeId)]
        .whereType<String>()
        .join(' · ');

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _oeffnen(item),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.titel,
                      style: theme.textTheme.titleSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Aktionen',
                    onSelected: (a) => _menuAktion(item, a),
                    itemBuilder: (_) => [
                      const PopupMenuItem<String>(value: 'bearbeiten', child: Text('Bearbeiten')),
                      const PopupMenuDivider(),
                      const PopupMenuItem<String>(
                          enabled: false, child: Text('Status wechseln')),
                      for (final e in ContentPlanItem.statusLabels.entries)
                        if (e.key != item.status)
                          PopupMenuItem<String>(
                              value: 'status:${e.key}', child: Text(e.value)),
                      const PopupMenuDivider(),
                      const PopupMenuItem<String>(value: 'kalender', child: Text('In Kalender eintragen')),
                      const PopupMenuItem<String>(value: 'duplizieren', child: Text('Duplizieren')),
                      PopupMenuItem<String>(
                        value: 'loeschen',
                        child: Text('Löschen', style: TextStyle(color: scheme.error)),
                      ),
                    ],
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  Chip(
                    label: Text(ContentPlanItem.plattformLabels[item.plattform] ?? item.plattform),
                    visualDensity: VisualDensity.compact,
                  ),
                  Chip(
                    label: Text(ContentPlanItem.formatLabels[item.format] ?? item.format),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              if (item.geplantFuer != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Icon(Icons.schedule,
                          size: 16, color: _ueberfaellig(item) ? scheme.error : scheme.primary),
                      const SizedBox(width: 4),
                      Text(
                        _kurzFmt.format(item.geplantFuer!) + (_ueberfaellig(item) ? ' · überfällig' : ''),
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: _ueberfaellig(item) ? scheme.error : null),
                      ),
                    ],
                  ),
                ),
              if (zuordnung.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    zuordnung,
                    style: theme.textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContentEditView extends StatefulWidget {
  const _ContentEditView({this.item, required this.projekte, required this.kunden});

  final ContentPlanItem? item;
  final List<Project> projekte;
  final List<Customer> kunden;

  @override
  State<_ContentEditView> createState() => _ContentEditViewState();
}

class _ContentEditViewState extends State<_ContentEditView> {
  late final _titel = TextEditingController(text: widget.item?.titel ?? '');
  late final _caption = TextEditingController(text: widget.item?.caption ?? '');
  late final _hashtags = TextEditingController(text: widget.item?.hashtags ?? '');
  late final _url = TextEditingController(text: widget.item?.postUrl ?? '');
  late final _notizen = TextEditingController(text: widget.item?.notizen ?? '');
  late String _plattform = widget.item?.plattform ?? 'instagram';
  late String _format = widget.item?.format ?? 'reel';
  late String _status = widget.item?.status ?? 'idee';
  late DateTime? _geplant = widget.item?.geplantFuer;
  late String? _projektId = widget.item?.projektId;
  late String? _kundeId = widget.item?.kundeId;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_titel, _caption, _hashtags, _url, _notizen]) {
      c.dispose();
    }
    super.dispose();
  }

  void _msg(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _datumWaehlen() async {
    final basis = _geplant ?? DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: basis,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(basis));
    if (!mounted) return;
    setState(() => _geplant = DateTime(
        d.year, d.month, d.day, t?.hour ?? basis.hour, t?.minute ?? basis.minute));
  }

  Future<void> _besteZeit() async {
    try {
      final alle = await SupabaseService.getSocialPosts();
      final p = alle.where((x) => x.plattform == _plattform && x.hatKennzahlen).toList();
      if (p.length < 5) {
        _msg('Für einen Vorschlag brauchen wir mindestens 5 ausgewertete Beiträge auf dieser Plattform.');
        return;
      }
      final slot = SocialAnalytics.topSlots(p, n: 1).first;
      final jetzt = DateTime.now();
      var tag = DateTime(jetzt.year, jetzt.month, jetzt.day, slot.block * 3 + 1);
      while (tag.weekday != slot.wochentag || tag.isBefore(jetzt)) {
        tag = tag.add(const Duration(days: 1));
      }
      if (!mounted) return;
      setState(() => _geplant = tag);
      _msg('Vorschlag: ${slot.label}');
    } catch (e) {
      _msg('Fehler: ${e.toString().replaceFirst('Exception: ', '')}');
    }
  }

  Future<void> _speichern() async {
    final titel = _titel.text.trim();
    if (titel.isEmpty) {
      _msg('Bitte einen Titel eingeben');
      return;
    }
    setState(() => _saving = true);
    try {
      final base = widget.item;
      await SupabaseService.saveContentPlan(ContentPlanItem(
        id: base?.id ?? '',
        userId: base?.userId ?? SupabaseService.currentUser?.id ?? '',
        titel: titel,
        plattform: _plattform,
        format: _format,
        status: _status,
        geplantFuer: _geplant,
        caption: _opt(_caption),
        hashtags: _opt(_hashtags),
        projektId: _projektId,
        kundeId: _kundeId,
        notizen: _opt(_notizen),
        postUrl: _opt(_url),
        createdAt: base?.createdAt,
      ));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _saving = false);
      _msg('Fehler: ${e.toString().replaceFirst('Exception: ', '')}');
    }
  }

  Future<void> _loeschen() async {
    final item = widget.item;
    if (item == null) return;
    final ok = await confirmDelete(
      context,
      '„${item.titel}“ löschen?',
      hint: 'Der Eintrag wird dauerhaft entfernt.',
    );
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    try {
      await SupabaseService.deleteContentPlan(item.id);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _saving = false);
      _msg('Fehler: ${e.toString().replaceFirst('Exception: ', '')}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final existing = widget.item != null;
    final captionLen = _caption.text.length;
    final captionZu = captionLen > 2200;
    final tags = _anzahlHashtags(_hashtags.text);
    final tagsZu = tags > 30;

    return Scaffold(
      appBar: AppBar(title: Text(existing ? 'Eintrag bearbeiten' : 'Neue Idee')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextField(
                controller: _titel,
                autofocus: !existing,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Titel *'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _plattform,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Plattform'),
                items: [
                  for (final e in ContentPlanItem.plattformLabels.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => setState(() => _plattform = v ?? _plattform),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _format,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Format'),
                items: [
                  for (final e in ContentPlanItem.formatLabels.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => setState(() => _format = v ?? _format),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _status,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Status'),
                items: [
                  for (final e in ContentPlanItem.statusLabels.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => setState(() => _status = v ?? _status),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.event),
                    label: Text(_geplant == null
                        ? 'Datum und Uhrzeit wählen'
                        : 'Geplant: ${_datumFmt.format(_geplant!)} Uhr'),
                    onPressed: _datumWaehlen,
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.auto_awesome_outlined),
                    label: const Text('Beste Zeit vorschlagen'),
                    onPressed: _besteZeit,
                  ),
                  if (_geplant != null)
                    IconButton(
                      tooltip: 'Datum entfernen',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() => _geplant = null),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _caption,
                minLines: 3,
                maxLines: 8,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Caption',
                  alignLabelWithHint: true,
                  counterText: '$captionLen / 2200',
                  counterStyle: captionZu ? TextStyle(color: scheme.error) : null,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _hashtags,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Hashtags',
                  hintText: '#beispiel #tipp',
                  counterText: '$tags / 30',
                  counterStyle: tagsZu ? TextStyle(color: scheme.error) : null,
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: widget.projekte.any((p) => p.id == _projektId) ? _projektId : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Projekt'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('– kein Projekt –')),
                  ...widget.projekte.map((p) => DropdownMenuItem(value: p.id, child: Text(p.titel))),
                ],
                onChanged: (v) => setState(() => _projektId = v),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: widget.kunden.any((k) => k.id == _kundeId) ? _kundeId : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Kunde'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('– kein Kunde –')),
                  ...widget.kunden.map((k) => DropdownMenuItem(value: k.id, child: Text(k.name))),
                ],
                onChanged: (v) => setState(() => _kundeId = v),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _url,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(labelText: 'Post-URL'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notizen,
                minLines: 2,
                maxLines: 6,
                decoration: const InputDecoration(
                    labelText: 'Notizen', alignLabelWithHint: true),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: _saving ? null : _speichern,
                      child: _saving
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('Speichern'),
                    ),
                  ),
                  if (existing) ...[
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(foregroundColor: scheme.error),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Löschen'),
                      onPressed: _saving ? null : _loeschen,
                    ),
                  ],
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
