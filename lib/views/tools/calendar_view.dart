import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/calendar.dart';
import '../../services/csv_helper.dart';
import '../../services/edge_api.dart';
import '../../services/supabase_service.dart';

class CalendarView extends StatefulWidget {
  const CalendarView({super.key});

  @override
  State<CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends State<CalendarView> {
  List<CalendarItem> _items = [];
  bool _loading = true;
  Map<String, dynamic>? _google;
  bool _syncing = false;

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
        _msg('Sync fertig: ${r['pushed']} gesendet, ${r['pulled']} geholt, ${r['deleted']} gelöscht');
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
      final r = await SupabaseService.getCalendarItems();
      if (mounted) setState(() => _items = r);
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

  Future<void> _edit([CalendarItem? existing]) async {
    final titel = TextEditingController(text: existing?.titel ?? '');
    var typ = existing?.typ ?? 'task';
    var date = existing?.datumZeit ?? DateTime.now();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(existing == null ? 'Neuer Eintrag' : 'Eintrag bearbeiten'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'task', label: Text('Aufgabe'), icon: Icon(Icons.check_circle_outline)),
                  ButtonSegment(value: 'event', label: Text('Termin'), icon: Icon(Icons.event)),
                ],
                selected: {typ},
                onSelectionChanged: (s) => setD(() => typ = s.first),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titel,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Titel'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.schedule),
                label: Text(DateFormat('dd.MM.yyyy HH:mm').format(date)),
                onPressed: () async {
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: date,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (d == null || !ctx.mounted) return;
                  final t = await showTimePicker(
                      context: ctx, initialTime: TimeOfDay.fromDateTime(date));
                  if (t == null) return;
                  setD(() => date = DateTime(d.year, d.month, d.day, t.hour, t.minute));
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Speichern')),
          ],
        ),
      ),
    );
    if (ok != true || titel.text.trim().isEmpty) return;
    try {
      final base = existing ??
          CalendarItem(
              id: '',
              userId: '',
              typ: typ,
              titel: '',
              datumZeit: date,
              erledigt: false,
              createdAt: DateTime.now());
      await SupabaseService.saveCalendarItem(
          base.copyWith(titel: titel.text.trim(), typ: typ, datumZeit: date));
      await _load();
    } catch (e) {
      _msg('Fehler: $e');
    }
  }

  Future<void> _toggle(CalendarItem i) async {
    try {
      await SupabaseService.saveCalendarItem(i.copyWith(erledigt: !i.erledigt));
      await _load();
    } catch (e) {
      _msg('Fehler: $e');
    }
  }

  Future<void> _delete(CalendarItem i) async {
    try {
      if (i.googleEventId != null && _google != null) {
        try {
          await EdgeApi.googleDeleteEvent(i.googleEventId!);
        } catch (_) {}
      }
      await SupabaseService.deleteCalendarItem(i.id);
      setState(() => _items.removeWhere((x) => x.id == i.id));
    } catch (e) {
      _msg('Fehler: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final dayFmt = DateFormat('EEEE, dd.MM.yyyy', 'de_DE');
    final timeFmt = DateFormat('HH:mm');
    final groups = <DateTime, List<CalendarItem>>{};
    for (final i in _items) {
      final k = DateTime(i.datumZeit.year, i.datumZeit.month, i.datumZeit.day);
      groups.putIfAbsent(k, () => []).add(i);
    }
    final days = groups.keys.toList()..sort();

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
          PopupMenuButton<String>(
            tooltip: 'Google Kalender',
            icon: Icon(_google == null ? Icons.cloud_off_outlined : Icons.cloud_done_outlined),
            onSelected: _googleMenu,
            itemBuilder: (_) => [
              if (_google == null)
                const PopupMenuItem(value: 'connect', child: Text('Mit Google verbinden'))
              else ...[
                PopupMenuItem(
                    enabled: false,
                    child: Text('Verbunden: ${_google!['google_email'] ?? 'Google'}')),
                const PopupMenuItem(value: 'sync', child: Text('Jetzt synchronisieren')),
                const PopupMenuItem(value: 'disconnect', child: Text('Trennen')),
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
      floatingActionButton: FloatingActionButton(
        onPressed: () => _edit(),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonal(onPressed: _import, child: const Text('📥 CSV Import')),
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
                    child: _items.isEmpty
                        ? ListView(children: const [
                            SizedBox(height: 120),
                            Center(child: Text('Noch keine Einträge')),
                          ])
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 88),
                            children: [
                              for (final d in days) ...[
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
                                  child: Text(_safeFmt(dayFmt, d),
                                      style: Theme.of(context).textTheme.titleSmall),
                                ),
                                for (final i in groups[d]!)
                                  Dismissible(
                                    key: ValueKey(i.id),
                                    direction: DismissDirection.endToStart,
                                    background: Container(
                                      alignment: Alignment.centerRight,
                                      padding: const EdgeInsets.only(right: 20),
                                      color: Theme.of(context).colorScheme.errorContainer,
                                      child: const Icon(Icons.delete),
                                    ),
                                    onDismissed: (_) => _delete(i),
                                    child: Card(
                                      margin: const EdgeInsets.only(bottom: 6),
                                      child: ListTile(
                                        onTap: () => _edit(i),
                                        leading: Checkbox(
                                            value: i.erledigt, onChanged: (_) => _toggle(i)),
                                        title: Text(i.titel,
                                            style: TextStyle(
                                                decoration: i.erledigt
                                                    ? TextDecoration.lineThrough
                                                    : null)),
                                        subtitle: Text(
                                            '${i.typ == 'event' ? 'Termin' : 'Aufgabe'} · ${timeFmt.format(i.datumZeit)}'),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (i.googleEventId != null)
                                              const Padding(
                                                padding: EdgeInsets.only(right: 6),
                                                child: Icon(Icons.sync, size: 16),
                                              ),
                                            Icon(i.typ == 'event'
                                                ? Icons.event
                                                : Icons.task_alt),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ],
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  String _safeFmt(DateFormat f, DateTime d) {
    try {
      return f.format(d);
    } catch (_) {
      return DateFormat('dd.MM.yyyy').format(d);
    }
  }
}
