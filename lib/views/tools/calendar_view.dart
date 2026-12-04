import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../config/betrieb.dart';
import '../../models/calendar.dart';
import '../../models/customer.dart';
import '../../models/project.dart';
import '../../services/csv_helper.dart';
import '../../services/apple_kalender.dart';
import '../../services/edge_api.dart';
import '../../services/zugang.dart';
import '../../services/supabase_service.dart';
import '../widgets/leer.dart';
import '../widgets/monat.dart';
import 'calendar_edit_view.dart';
import '../widgets/wischbar.dart';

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
  bool _apple = false;

  bool get _verbunden => _google != null || _apple;
  bool _syncing = false;

  /// Zuletzt gemeldeter Fehler: der Abgleich beim Öffnen wiederholt ihn nicht bei jedem Besuch.
  static String _gemeldet = '';
  String _filter = 'alle'; // alle | termine | aufgaben | offen
  DateTime _monat = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _tag;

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
    if (!kIsWeb) _apple = (await Zugang.laden()).appleKalender.isNotEmpty;
    if (mounted) setState(() {});
    if (_verbunden) _sync(silent: true);
  }

  Future<void> _sync({bool silent = false}) async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      final summe = {'pushed': 0, 'pulled': 0, 'deleted': 0};
      final fehler = <String>[];
      Future<void> lauf(String name, Future<Map<String, dynamic>> Function() f) async {
        try {
          final r = await f();
          for (final k in summe.keys) {
            summe[k] = summe[k]! + ((r[k] as num?)?.toInt() ?? 0);
          }
        } catch (e) {
          fehler.add('$name: ${e.toString().replaceFirst('Exception: ', '')}');
        }
      }

      if (_google != null) await lauf('Google', EdgeApi.googleSync);
      if (_apple) await lauf('Apple', () => AppleKalender().abgleichen());
      await _load();
      _google = await SupabaseService.getGoogleStatus();
      if (fehler.isNotEmpty) throw Exception(fehler.join(' '));
      _gemeldet = '';
      if (!silent) {
        _msg('Sync fertig: ${summe['pushed']} gesendet, ${summe['pulled']} geholt, ${summe['deleted']} gelöscht');
      }
    } catch (e) {
      final text = 'Kalender-Abgleich fehlgeschlagen: ${e.toString().replaceFirst('Exception: ', '')}';
      if (!silent || text != _gemeldet) _msg(text);
      _gemeldet = text;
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
      if (v == 'connect') {
        await EdgeApi.startGoogleOAuth();
        if (Betrieb.lokal) {
          _google = await SupabaseService.getGoogleStatus();
          if (mounted) setState(() {});
          await _sync();
        }
      }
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
      if (_verbunden) _sync(silent: true);
    }
  }

  Future<void> _toggle(CalendarItem i) async {
    try {
      await SupabaseService.saveCalendarItem(i.copyWith(erledigt: !i.erledigt));
      await _load();
      if (_verbunden) _sync(silent: true);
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
            ? const Text('Der verknüpfte Termin in Google Kalender wird ebenfalls gelöscht.')
            : null,
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Löschen')),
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
      if (_apple) {
        try {
          await AppleKalender().loesche(i.id);
        } catch (_) {} // der nächste Abgleich holt ihn sonst zurück; dann erneut löschen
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
          (i.ende!.year != i.datumZeit.year || i.ende!.month != i.datumZeit.month || i.ende!.day != i.datumZeit.day)) {
        return 'ganztägig bis ${DateFormat('dd.MM.').format(i.ende!)}';
      }
      return 'ganztägig';
    }
    if (i.ende == null) return t.format(i.datumZeit);
    final sameDay =
        i.ende!.year == i.datumZeit.year && i.ende!.month == i.datumZeit.month && i.ende!.day == i.datumZeit.day;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kalender'),
        actions: [
          if (_syncing)
            const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
            ),
          PopupMenuButton<String>(
            tooltip: 'Google Kalender',
            icon: Icon(_google == null ? Icons.cloud_off_outlined : Icons.cloud_done_outlined),
            onSelected: _googleMenu,
            itemBuilder: (_) => [
              if (_google == null)
                const PopupMenuItem(value: 'connect', child: Text('Mit Google verbinden'))
              else ...[
                PopupMenuItem(enabled: false, child: Text('Verbunden: ${_google!['google_email'] ?? 'Google'}')),
                const PopupMenuItem(value: 'sync', child: Text('Jetzt synchronisieren')),
                const PopupMenuItem(value: 'disconnect', child: Text('Trennen')),
              ],
            ],
          ),
          if (_apple)
            IconButton(
                tooltip: 'Kalender jetzt abgleichen',
                icon: const Icon(Icons.sync),
                onPressed: _syncing ? null : () => _sync()),
          PopupMenuButton<String>(
            tooltip: 'Mehr',
            onSelected: (v) {
              if (v == 'import') _import();
              if (v == 'export') _export();
              if (v == 'hilfe') Navigator.pushNamed(context, '/calendar-help');
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'import', child: Text('CSV importieren')),
              PopupMenuItem(value: 'export', enabled: _items.isNotEmpty, child: const Text('CSV exportieren')),
              const PopupMenuItem(value: 'hilfe', child: Text('So geht’s')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _edit(null, _tag), icon: const Icon(Icons.add), label: const Text('Eintrag')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : LayoutBuilder(builder: (context, c) {
              final raster = Padding(
                padding: const EdgeInsets.all(16),
                child: MonatsAnsicht(
                  monat: _monat,
                  eintraege: _visible,
                  gewaehlt: _tag,
                  onTag: (t) => setState(() {
                    _tag = t;
                    if (t != null) _monat = DateTime(t.year, t.month);
                  }),
                  onMonat: (m) => setState(() {
                    _monat = m;
                    _tag = null;
                  }),
                ),
              );
              if (c.maxWidth >= 860) {
                return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: 440, child: SingleChildScrollView(child: raster)),
                  VerticalDivider(width: 1, thickness: 1, color: Theme.of(context).colorScheme.outlineVariant),
                  Expanded(child: RefreshIndicator(onRefresh: _load, child: ListView(children: _liste()))),
                ]);
              }
              return RefreshIndicator(onRefresh: _load, child: ListView(children: [raster, ..._liste()]));
            }),
    );
  }

  /// Filter und Einträge des gewählten Tages, sonst des angezeigten Monats.
  List<Widget> _liste() {
    final theme = Theme.of(context);
    final tage = _tag != null ? [_tag!] : monatsRaster(_monat).where((t) => t.month == _monat.month).toList();
    final fmt = DateFormat('EEEE, d. MMMM', 'de_DE');
    final inhalt = <Widget>[];
    for (final t in tage) {
      // Ohne gewählten Tag steht ein mehrtägiger Eintrag nur an seinem ersten Tag im Monat
      final eintraege = _visible
          .where((i) => amTag(i, t) && (_tag != null || t.day == 1 || !amTag(i, DateTime(t.year, t.month, t.day - 1))))
          .toList()
        ..sort((a, b) => a.datumZeit.compareTo(b.datumZeit));
      if (eintraege.isEmpty) continue;
      inhalt.add(Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Text(fmt.format(t), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w500)),
      ));
      inhalt.addAll(eintraege.map(_card));
    }
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e
              in const {'alle': 'Alle', 'termine': 'Termine', 'aufgaben': 'Aufgaben', 'offen': 'Offen'}.entries)
            ChoiceChip(
                label: Text(e.value), selected: _filter == e.key, onSelected: (_) => setState(() => _filter = e.key)),
          if (_tag != null)
            InputChip(
                label: Text(DateFormat('d. MMM', 'de_DE').format(_tag!)), onDeleted: () => setState(() => _tag = null)),
        ]),
      ),
      if (inhalt.isEmpty)
        LeerZustand(
          icon: Icons.event_available_outlined,
          titel: _tag != null ? 'Nichts an diesem Tag' : 'Nichts in diesem Monat',
          text: 'Tragen Sie Shootings, Drehs, Abgaben und Aufgaben ein.',
          aktion: 'Eintrag anlegen',
          onAktion: () => _edit(null, _tag),
        )
      else
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: inhalt),
        ),
    ];
  }

  Widget _card(CalendarItem i) {
    final details = <String>[
      _zeit(i),
      if (_kundeName(i.kundeId) != null) _kundeName(i.kundeId)!,
      if (_projektTitel(i.projektId) != null) _projektTitel(i.projektId)!,
      if ((i.ort ?? '').isNotEmpty) i.ort!,
    ];
    return Wischbar(key: ValueKey(i.id), rand: const EdgeInsets.only(bottom: 6), aktionen: [if (i.typ == 'task') WischAktion(i.erledigt ? 'Offen' : 'Erledigt', Icons.check, () => _toggle(i)), WischAktion('Bearbeiten', Icons.edit_outlined, () => _edit(i)), WischAktion.loeschen(() => _confirmDelete(i))], child: Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        onTap: () => _edit(i),
        leading: i.typ == 'task' ? Checkbox(value: i.erledigt, onChanged: (_) => _toggle(i)) : const Icon(Icons.event),
        title: Text(
          i.titel,
          style: TextStyle(decoration: i.erledigt ? TextDecoration.lineThrough : null),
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
                child: Tooltip(message: 'Mit Google Kalender verknüpft', child: Icon(Icons.sync, size: 16)),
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
    ));
  }
}
