import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../widgets/bausteine.dart';
import 'package:intl/intl.dart';

import '../../config/betrieb.dart';
import '../../models/content_plan.dart';
import '../../models/customer.dart';
import '../../models/project.dart';
import '../../services/edge_api.dart';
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
      SnackBar(
          content:
              Text('Fehler: ${e.toString().replaceFirst('Exception: ', '')}')),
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
        builder: (_) =>
            _ContentEditView(item: item, projekte: _projekte, kunden: _kunden),
      ),
    );
    if (geaendert == true) await _load();
  }

  Future<void> _statusSetzen(ContentPlanItem item, String status) async {
    try {
      final neu = item.copyWith(status: status);
      await SupabaseService.saveContentPlan(neu);
      if (neu.kalenderId != null && neu.geplantFuer != null) {
        await SupabaseService.planInKalender(neu);
      }
      await _load();
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _duplizieren(ContentPlanItem item) async {
    try {
      await SupabaseService.saveContentPlan(
        item
            .copyWith(
                id: '',
                titel: '${item.titel} (Kopie)',
                createdAt: DateTime.now())
            .withoutKalender(),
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
                            value: 'board',
                            label: Text('Board'),
                            icon: Icon(Icons.view_week_outlined)),
                        ButtonSegment(
                            value: 'liste',
                            label: Text('Liste'),
                            icon: Icon(Icons.view_list_outlined)),
                        ButtonSegment(
                            value: 'agenda',
                            label: Text('Agenda'),
                            icon: Icon(Icons.today_outlined)),
                      ],
                      selected: {_ansicht},
                      onSelectionChanged: (s) =>
                          setState(() => _ansicht = s.first),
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
        .where((i) =>
            i.status == status &&
            (_filterPlattform == null || i.plattform == _filterPlattform))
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
            child: Text('$label (${liste.length})',
                style: theme.textTheme.titleSmall),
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
    final tf = DateFormat('EEEE, d. MMMM yyyy', 'de_DE');
    final children = <Widget>[];
    String? letzter;
    for (final i in liste) {
      final kopf =
          i.geplantFuer == null ? 'Ohne Termin' : tf.format(i.geplantFuer!);
      if (kopf != letzter) {
        children.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
          child: Text(kopf, style: Theme.of(context).textTheme.titleSmall),
        ));
        letzter = kopf;
      }
      children.add(
          Padding(padding: const EdgeInsets.only(bottom: 8), child: _karte(i)));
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
      i.geplantFuer != null &&
      i.status != 'veroeffentlicht' &&
      i.geplantFuer!.isBefore(DateTime.now());

  Future<void> _inKalender(ContentPlanItem item) async {
    try {
      await SupabaseService.planInKalender(item);
      _msg(item.kalenderId == null
          ? 'Im Kalender eingetragen'
          : 'Kalender-Eintrag aktualisiert');
      await _load();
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
                      const PopupMenuItem<String>(
                          value: 'bearbeiten', child: Text('Bearbeiten')),
                      const PopupMenuDivider(),
                      const PopupMenuItem<String>(
                          enabled: false, child: Text('Status wechseln')),
                      for (final e in ContentPlanItem.statusLabels.entries)
                        if (e.key != item.status)
                          PopupMenuItem<String>(
                              value: 'status:${e.key}', child: Text(e.value)),
                      const PopupMenuDivider(),
                      PopupMenuItem<String>(
                          value: 'kalender',
                          child: Text(item.kalenderId == null
                              ? 'In Kalender eintragen'
                              : 'Kalender abgleichen')),
                      const PopupMenuItem<String>(
                          value: 'duplizieren', child: Text('Duplizieren')),
                      PopupMenuItem<String>(
                        value: 'loeschen',
                        child: Text('Löschen',
                            style: TextStyle(color: scheme.error)),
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
                    label: Text(
                        ContentPlanItem.plattformLabels[item.plattform] ??
                            item.plattform),
                    visualDensity: VisualDensity.compact,
                  ),
                  Chip(
                    label: Text(ContentPlanItem.formatLabels[item.format] ??
                        item.format),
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
                          size: 16,
                          color: _ueberfaellig(item)
                              ? scheme.error
                              : scheme.primary),
                      const SizedBox(width: 4),
                      Text(
                        _kurzFmt.format(item.geplantFuer!) +
                            (_ueberfaellig(item) ? ' · überfällig' : ''),
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: _ueberfaellig(item) ? scheme.error : null),
                      ),
                    ],
                  ),
                ),
              if (item.publishStatus != null && item.publishStatus != 'ok')
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    switch (item.publishStatus) {
                      'wartet' => 'Automatisch: wartet auf Termin',
                      'verarbeitung' => 'Automatisch: wird verarbeitet',
                      _ => 'Automatisch: fehlgeschlagen',
                    },
                    style: theme.textTheme.bodySmall?.copyWith(
                        color: item.publishStatus == 'fehler'
                            ? scheme.error
                            : scheme.onSurfaceVariant),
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
  const _ContentEditView(
      {this.item, required this.projekte, required this.kunden});

  final ContentPlanItem? item;
  final List<Project> projekte;
  final List<Customer> kunden;

  @override
  State<_ContentEditView> createState() => _ContentEditViewState();
}

class _ContentEditViewState extends State<_ContentEditView> {
  late final _titel = TextEditingController(text: widget.item?.titel ?? '');
  late final _caption = TextEditingController(text: widget.item?.caption ?? '');
  late final _hashtags =
      TextEditingController(text: widget.item?.hashtags ?? '');
  late final _url = TextEditingController(text: widget.item?.postUrl ?? '');
  late final _notizen = TextEditingController(text: widget.item?.notizen ?? '');
  late String _plattform = widget.item?.plattform ?? 'instagram';
  late String _format = widget.item?.format ?? 'reel';
  late String _status = widget.item?.status ?? 'idee';
  late DateTime? _geplant = widget.item?.geplantFuer;
  late String? _projektId = widget.item?.projektId;
  late String? _kundeId = widget.item?.kundeId;
  late String? _medienPfad = widget.item?.medienPfad;
  late String? _medienTyp = widget.item?.medienTyp;
  late bool _auto = widget.item?.autoVeroeffentlichen ?? false;
  bool _saving = false;
  bool _uploading = false;
  bool _fertig = false; // gespeichert oder gelöscht
  final _neuHochgeladen = <String>[];
  final _zuLoeschen = <String>[];

  @override
  void dispose() {
    for (final c in [_titel, _caption, _hashtags, _url, _notizen]) {
      c.dispose();
    }
    // Nicht gespeicherte Uploads wieder entfernen
    if (!_fertig) {
      for (final p in _neuHochgeladen) {
        SupabaseService.removeMedium(p);
      }
    }
    super.dispose();
  }

  static const _maxBytes = 50 * 1024 * 1024;

  Future<void> _medienWaehlen() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['mp4', 'mov', 'jpg', 'jpeg'],
      withData: true,
    );
    final f = res?.files.single;
    final bytes = f?.bytes;
    if (f == null || bytes == null) return;
    if (bytes.length > _maxBytes) {
      _msg('Die Datei ist größer als 50 MB. Bitte verkleinern Sie sie.');
      return;
    }
    final ext = f.name.split('.').last.toLowerCase();
    final video = ext == 'mp4' || ext == 'mov';
    setState(() => _uploading = true);
    try {
      final pfad = await SupabaseService.uploadMedium(
          f.name,
          bytes,
          video
              ? (ext == 'mov' ? 'video/quicktime' : 'video/mp4')
              : 'image/jpeg');
      final alt = _medienPfad;
      if (alt != null) {
        _neuHochgeladen.contains(alt)
            ? SupabaseService.removeMedium(alt)
            : _zuLoeschen.add(alt);
        _neuHochgeladen.remove(alt);
      }
      _neuHochgeladen.add(pfad);
      if (mounted) {
        setState(() {
          _medienPfad = pfad;
          _medienTyp = video ? 'video' : 'bild';
        });
      }
    } catch (e) {
      _msg(
          'Hochladen fehlgeschlagen: ${e.toString().replaceFirst('Exception: ', '')}');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _medienEntfernen() {
    final alt = _medienPfad;
    if (alt != null) {
      _neuHochgeladen.contains(alt)
          ? SupabaseService.removeMedium(alt)
          : _zuLoeschen.add(alt);
      _neuHochgeladen.remove(alt);
    }
    setState(() {
      _medienPfad = null;
      _medienTyp = null;
      _auto = false;
    });
  }

  String? _autoProblem() => ContentPlanItem.autoProblem(
        plattform: _plattform,
        format: _format,
        medienPfad: _medienPfad,
        medienTyp: _medienTyp,
        geplant: _geplant,
        jetzt: DateTime.now(),
      );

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
    final t = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(basis));
    if (!mounted) return;
    setState(() => _geplant = DateTime(d.year, d.month, d.day,
        t?.hour ?? basis.hour, t?.minute ?? basis.minute));
  }

  Future<void> _besteZeit() async {
    try {
      final alle = await SupabaseService.getSocialPosts();
      final p = alle
          .where((x) => x.plattform == _plattform && x.hatKennzahlen)
          .toList();
      if (p.length < 5) {
        _msg(
            'Für einen Vorschlag brauchen wir mindestens 5 ausgewertete Beiträge auf dieser Plattform.');
        return;
      }
      final slot = SocialAnalytics.topSlots(p, n: 1).first;
      final jetzt = DateTime.now();
      var tag =
          DateTime(jetzt.year, jetzt.month, jetzt.day, slot.block * 3 + 1);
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

  Future<void> _jetztVeroeffentlichen() async {
    final item = widget.item;
    if (item == null) return;
    final problem = _autoProblem();
    // Der Termin muss für „Jetzt“ nicht in der Zukunft liegen
    if (problem != null &&
        problem != 'Der Termin muss in der Zukunft liegen.' &&
        problem != 'Legen Sie einen Termin fest.') {
      _msg(problem);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Jetzt auf Instagram veröffentlichen?'),
        content: const Text(
            'Der Beitrag wird sofort öffentlich auf Ihrem Instagram-Konto sichtbar. '
            'Das lässt sich hier nicht rückgängig machen.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Veröffentlichen')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    try {
      // Aktuelle Eingaben zuerst sichern, damit der Server dieselben Daten sieht
      await SupabaseService.saveContentPlan(ContentPlanItem(
        id: item.id,
        userId: item.userId,
        titel: _titel.text.trim().isEmpty ? item.titel : _titel.text.trim(),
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
        kalenderId: item.kalenderId,
        medienPfad: _medienPfad,
        medienTyp: _medienTyp,
        autoVeroeffentlichen: _auto,
        createdAt: item.createdAt,
      ));
      _fertig = true;
      for (final p in _zuLoeschen) {
        SupabaseService.removeMedium(p);
      }
      final r = await EdgeApi.instagramPublish(item.id);
      _msg(switch (r['status']) {
        'ok' => 'Auf Instagram veröffentlicht.',
        'verarbeitung' =>
          'Instagram verarbeitet das Video noch. Es wird automatisch veröffentlicht.',
        'fehler' => 'Fehlgeschlagen: ${r['fehler']}',
        _ => 'Status: ${r['status']}',
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _saving = false);
      _msg('Fehler: ${e.toString().replaceFirst('Exception: ', '')}');
    }
  }

  Widget _veroeffentlichung() {
    if (Betrieb.lokal) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final item = widget.item;
    final status = item?.publishStatus;
    final problem = _autoProblem();
    final statusText = switch (status) {
      'wartet' => 'Wartet auf den Termin',
      'verarbeitung' => 'Wird von Instagram verarbeitet',
      'ok' => 'Veröffentlicht',
      'fehler' =>
        'Fehlgeschlagen: ${item?.publishFehler ?? 'Unbekannter Fehler'}',
      _ => null,
    };
    if (item?.publishStatus == 'ok') {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Icon(Icons.check_circle_outline, color: theme.colorScheme.primary),
            const SizedBox(width: 12),
            const Expanded(
                child: Text(
                    'Dieser Beitrag wurde automatisch auf Instagram veröffentlicht.')),
          ]),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Veröffentlichung auf Instagram',
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          Text(
            'Laden Sie das fertige Video (MP4, MOV) oder Bild (JPEG) hoch, bis 50 MB. '
            'Der Beitrag erscheint zum geplanten Termin auf Ihrem Konto. Danach wird die Datei hier gelöscht.',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  icon: _uploading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.upload_file),
                  label: Text(
                      _medienPfad == null ? 'Datei wählen' : 'Datei ersetzen'),
                  onPressed: _uploading || _saving ? null : _medienWaehlen,
                ),
                if (_medienPfad != null) ...[
                  Chip(
                    avatar: Icon(
                        _medienTyp == 'video'
                            ? Icons.movie_outlined
                            : Icons.image_outlined,
                        size: 16),
                    label: Text(_medienTyp == 'video'
                        ? 'Video hochgeladen'
                        : 'Bild hochgeladen'),
                  ),
                  IconButton(
                      tooltip: 'Datei entfernen',
                      icon: const Icon(Icons.close),
                      onPressed: _medienEntfernen),
                ],
              ]),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Zum Termin automatisch veröffentlichen'),
            subtitle:
                Text(problem ?? 'Bereit. Die Prüfung läuft alle 5 Minuten.'),
            value: _auto,
            onChanged: (v) {
              if (v && problem != null) {
                _msg(problem);
                return;
              }
              setState(() => _auto = v);
            },
          ),
          if (statusText != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Status: $statusText',
                  style: theme.textTheme.bodySmall?.copyWith(
                      color: status == 'fehler'
                          ? theme.colorScheme.error
                          : theme.colorScheme.onSurfaceVariant)),
            ),
          if (item != null && _medienPfad != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextButton.icon(
                icon: const Icon(Icons.send_outlined),
                label: Text(status == 'fehler'
                    ? 'Erneut versuchen, jetzt veröffentlichen'
                    : 'Jetzt veröffentlichen'),
                onPressed:
                    _saving || _uploading ? null : _jetztVeroeffentlichen,
              ),
            ),
        ]),
      ),
    );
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
      final neu = ContentPlanItem(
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
        kalenderId: base?.kalenderId,
        medienPfad: _medienPfad,
        medienTyp: _medienTyp,
        autoVeroeffentlichen: _auto,
        createdAt: base?.createdAt,
      );
      final geaendert = base == null ||
          !base.autoVeroeffentlichen ||
          base.geplantFuer != _geplant ||
          base.medienPfad != _medienPfad;
      if (_auto && geaendert && _autoProblem() != null) {
        setState(() => _saving = false);
        _msg('Automatisch veröffentlichen: ${_autoProblem()}');
        return;
      }
      await SupabaseService.saveContentPlan(neu);
      _fertig = true;
      for (final p in _zuLoeschen) {
        SupabaseService.removeMedium(p);
      }
      if (neu.kalenderId != null && neu.geplantFuer != null) {
        await SupabaseService.planInKalender(neu);
      }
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
      _fertig = true;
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
      appBar:
          AppBar(title: Text(existing ? 'Eintrag bearbeiten' : 'Neue Idee')),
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
                  counterStyle:
                      captionZu ? TextStyle(color: scheme.error) : null,
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                    onPressed: () async {
                      await zeigeBausteine(context, _caption, hashtags: false);
                      setState(() {});
                    },
                    child: const Text('Caption-Vorlagen')),
              ),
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
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                    onPressed: () async {
                      await zeigeBausteine(context, _hashtags, hashtags: true);
                      setState(() {});
                    },
                    child: const Text('Hashtag-Sets')),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: widget.projekte.any((p) => p.id == _projektId)
                    ? _projektId
                    : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Projekt'),
                items: [
                  const DropdownMenuItem(
                      value: null, child: Text('– kein Projekt –')),
                  ...widget.projekte.map((p) =>
                      DropdownMenuItem(value: p.id, child: Text(p.titel))),
                ],
                onChanged: (v) => setState(() => _projektId = v),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: widget.kunden.any((k) => k.id == _kundeId)
                    ? _kundeId
                    : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Kunde'),
                items: [
                  const DropdownMenuItem(
                      value: null, child: Text('– kein Kunde –')),
                  ...widget.kunden.map((k) =>
                      DropdownMenuItem(value: k.id, child: Text(k.name))),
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
              _veroeffentlichung(),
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
                      style: OutlinedButton.styleFrom(
                          foregroundColor: scheme.error),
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
