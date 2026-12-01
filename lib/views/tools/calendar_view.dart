import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../config/betrieb.dart';
import '../../models/calendar.dart';
import '../../models/customer.dart';
import '../../models/project.dart';
import '../../services/csv_helper.dart';
import '../../services/edge_api.dart';
import '../../services/supabase_service.dart';
import 'calendar_edit_view.dart';

class CalendarView extends StatefulWidget {
  const CalendarView({super.key});

  @override
  State<CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends State<CalendarView> {
  List<CalendarItem> _items = [];
  List<Customer> _customers = [];
  List<Project> _projects = [];
  bool _loading = true;
  Map<String, dynamic>? _google;
  bool _syncing = false;
  String _filter = 'alle'; // alle | termine | aufgaben | offen

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _load();
    try {
      _google = await SupabaseService.getGoogleStatus();
    } catch (_) {}
    if (mounted) setState(() {});
    if (_google != null) _sync(silent: true);
  }

  Future<void> _sync({bool silent = false}) async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      final r = await EdgeApi.googleSync();
      await _load();
      _google = await SupabaseService.getGoogleStatus();
      if (!silent) {
        _msg(
            'Sync fertig: ${r['pushed']} gesendet, ${r['pulled']} geholt, ${r['deleted']} gelöscht');
      }
    } catch (e) {
      _msg('Google-Sync fehlgeschlagen: $e');
      await _load();
      try {
        _google = await SupabaseService.getGoogleStatus();
      } catch (_) {}
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _googleMenu(String v) async {
    try {
      if (v == 'connect') await EdgeApi.startGoogleOAuth();
      if (v == 'sync') await _sync();
      if (v == 'disconnect') {
        await EdgeApi.googleDisconnect();
        _google = null;
        if (mounted) setState(() {});
        _msg('Google getrennt');
      }
    } catch (e) {
      _msg('Fehler: $e');
    }
  }

  void _msg(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        SupabaseService.getCalendarItems(),
        SupabaseService.getCustomers(),
        SupabaseService.getProjects(),
      ]);
      if (mounted) {
        setState(() {
          _items = r[0] as List<CalendarItem>;
          _customers = r[1] as List<Customer>;
          _projects = r[2] as List<Project>;
        });
      }
    } catch (e) {
      _msg('Fehler: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _import() async {
    try {
      final items = await CsvHelper.pickAndImport();
      if (items == null) return;
      if (items.isEmpty) {
        _msg('Keine gültigen Zeilen gefunden');
        return;
      }
      await SupabaseService.saveCalendarItems(items);
      _msg('${items.length} Einträge importiert');
      await _load();
    } catch (e) {
      _msg('Import fehlgeschlagen: $e');
    }
  }

  Future<void> _export() async {
    try {
      await CsvHelper.export(_items);
    } catch (e) {
      _msg('Export fehlgeschlagen: $e');
    }
  }

  Future<void> _edit([CalendarItem? existing, DateTime? date]) async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => CalendarEditView(
          item: existing,
          customers: _customers,
          projects: _projects,
          initialDate: date,
        ),
      ),
    );
    if (result == 'delete' && existing != null) {
      await _deleteNow(existing);
    } else if (result == 'saved') {
      await _load();
      if (_google != null) _sync(silent: true);
    }
  }

  Future<void> _toggle(CalendarItem i) async {
    try {
      await SupabaseService.saveCalendarItem(i.copyWith(erledigt: !i.erledigt));
      await _load();
      if (_google != null && i.googleEventId != null) _sync(silent: true);
    } catch (e) {
      _msg('Fehler: $e');
    }
  }

  Future<void> _confirmDelete(CalendarItem i) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('„${i.titel}“ löschen?'),
        content: i.googleEventId != null
            ? const Text(
                'Der verknüpfte Termin in Google Kalender wird ebenfalls gelöscht.')
            : null,
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Löschen')),
        ],
      ),
    );
    if (ok == true) await _deleteNow(i);
  }

  Future<void> _deleteNow(CalendarItem i) async {
    try {
      if (i.googleEventId != null && _google != null) {
        try {
          await EdgeApi.googleDeleteEvent(i.googleEventId!);
        } catch (_) {}
      }
      await SupabaseService.deleteCalendarItem(i.id);
      if (mounted) setState(() => _items.removeWhere((x) => x.id == i.id));
      _msg('Gelöscht');
    } catch (e) {
      _msg('Fehler: $e');
    }
  }

  String? _kundeName(String? id) {
    for (final c in _customers) {
      if (c.id == id) return c.name;
    }
    return null;
  }

  String? _projektTitel(String? id) {
    for (final p in _projects) {
      if (p.id == id) return p.titel;
    }
    return null;
  }

  String _zeit(CalendarItem i) {
    final t = DateFormat('HH:mm');
    if (i.ganztaegig) {
      if (i.ende != null &&
          (i.ende!.year != i.datumZeit.year ||
              i.ende!.month != i.datumZeit.month ||
              i.ende!.day != i.datumZeit.day)) {
        return 'ganztägig bis ${DateFormat('dd.MM.').format(i.ende!)}';
      }
      return 'ganztägig';
    }
    if (i.ende == null) return t.format(i.datumZeit);
    final sameDay = i.ende!.year == i.datumZeit.year &&
        i.ende!.month == i.datumZeit.month &&
        i.ende!.day == i.datumZeit.day;
    return sameDay
        ? '${t.format(i.datumZeit)}–${t.format(i.ende!)}'
        : '${t.format(i.datumZeit)} bis ${DateFormat('dd.MM. HH:mm').format(i.ende!)}';
  }

  List<CalendarItem> get _visible => _items.where((i) {
        switch (_filter) {
          case 'termine':
            return i.typ == 'event';
          case 'aufgaben':
            return i.typ == 'task';
          case 'offen':
            return !i.erledigt;
          default:
            return true;
        }
      }).toList();

  String _safeFmt(DateFormat f, DateTime d) {
    try {
      return f.format(d);
    } catch (_) {
      return DateFormat('dd.MM.yyyy').format(d);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dayFmt = DateFormat('EEEE, dd.MM.yyyy', 'de_DE');
    final groups = <DateTime, List<CalendarItem>>{};
    for (final i in _visible) {
      final k = DateTime(i.datumZeit.year, i.datumZeit.month, i.datumZeit.day);
      groups.putIfAbsent(k, () => []).add(i);
    }
    final days = groups.keys.toList()..sort();
    for (final d in days) {
      groups[d]!.sort((a, b) => a.datumZeit.compareTo(b.datumZeit));
    }
    final today = DateTime.now();
    final todayKey = DateTime(today.year, today.month, today.day);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kalender & Aufgaben'),
        actions: [
          if (_syncing)
            const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2)),
            ),
          if (!Betrieb.lokal)
            PopupMenuButton<String>(
              tooltip: 'Google Kalender',
              icon: Icon(_google == null
                  ? Icons.cloud_off_outlined
                  : Icons.cloud_done_outlined),
              onSelected: _googleMenu,
              itemBuilder: (_) => [
                if (_google == null)
                  const PopupMenuItem(
                      value: 'connect', child: Text('Mit Google verbinden'))
                else ...[
                  PopupMenuItem(
                      enabled: false,
                      child: Text(
                          'Verbunden: ${_google!['google_email'] ?? 'Google'}')),
                  const PopupMenuItem(
                      value: 'sync', child: Text('Jetzt synchronisieren')),
                  const PopupMenuItem(
                      value: 'disconnect', child: Text('Trennen')),
                ],
              ],
            ),
          IconButton(
            tooltip: 'So geht’s',
            icon: const Icon(Icons.info_outline),
            onPressed: () => Navigator.pushNamed(context, '/calendar-help'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Eintrag'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final e in const {
                      'alle': 'Alle',
                      'termine': 'Termine',
                      'aufgaben': 'Aufgaben',
                      'offen': 'Offen',
                    }.entries)
                      ChoiceChip(
                        label: Text(e.value),
                        selected: _filter == e.key,
                        onSelected: (_) => setState(() => _filter = e.key),
                      ),
                    FilledButton.tonal(
                        onPressed: _import, child: const Text('📥 CSV Import')),
                    FilledButton.tonal(
                        onPressed: _items.isEmpty ? null : _export,
                        child: const Text('📤 CSV Export')),
                  ],
                ),
              ),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: _visible.isEmpty
                            ? ListView(children: const [
                                SizedBox(height: 120),
                                Center(child: Text('Keine Einträge')),
                              ])
                            : ListView(
                                padding:
                                    const EdgeInsets.fromLTRB(12, 0, 12, 96),
                                children: [
                                  for (final d in days) ...[
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                          4, 14, 4, 4),
                                      child: Row(
                                        children: [
                                          Text(_safeFmt(dayFmt, d),
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleSmall),
                                          if (d == todayKey) ...[
                                            const SizedBox(width: 8),
                                            const Chip(
                                              label: Text('Heute'),
                                              visualDensity:
                                                  VisualDensity.compact,
                                            ),
                                          ],
                                          const Spacer(),
                                          IconButton(
                                            tooltip: 'Eintrag an diesem Tag',
                                            icon:
                                                const Icon(Icons.add, size: 20),
                                            onPressed: () => _edit(null, d),
                                          ),
                                        ],
                                      ),
                                    ),
                                    for (final i in groups[d]!) _card(i),
                                  ],
                                ],
                              ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(CalendarItem i) {
    final details = <String>[
      _zeit(i),
      if (_kundeName(i.kundeId) != null) _kundeName(i.kundeId)!,
      if (_projektTitel(i.projektId) != null) _projektTitel(i.projektId)!,
      if ((i.ort ?? '').isNotEmpty) '📍 ${i.ort}',
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        onTap: () => _edit(i),
        leading: i.typ == 'task'
            ? Checkbox(value: i.erledigt, onChanged: (_) => _toggle(i))
            : const Icon(Icons.event),
        title: Text(
          i.titel,
          style: TextStyle(
              decoration: i.erledigt ? TextDecoration.lineThrough : null),
        ),
        subtitle: Text(
          '${i.typ == 'event' ? 'Termin' : 'Aufgabe'} · ${details.join(' · ')}'
          '${(i.notizen ?? '').isNotEmpty ? '\n${i.notizen}' : ''}',
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        isThreeLine: (i.notizen ?? '').isNotEmpty,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (i.googleEventId != null)
              const Padding(
                padding: EdgeInsets.only(right: 4),
                child: Tooltip(
                    message: 'Mit Google Kalender verknüpft',
                    child: Icon(Icons.sync, size: 16)),
              ),
            PopupMenuButton<String>(
              tooltip: 'Mehr',
              onSelected: (v) {
                if (v == 'edit') _edit(i);
                if (v == 'del') _confirmDelete(i);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Bearbeiten')),
                PopupMenuItem(value: 'del', child: Text('Löschen')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
