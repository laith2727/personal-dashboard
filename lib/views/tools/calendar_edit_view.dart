import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/calendar.dart';
import '../../models/customer.dart';
import '../../models/project.dart';
import '../../services/supabase_service.dart';

/// Ergebnis der Seite: 'saved' oder 'delete' (Löschen wird vom Aufrufer ausgeführt,
/// damit auch der verknüpfte Google-Termin entfernt werden kann).
class CalendarEditView extends StatefulWidget {
  final CalendarItem? item;
  final List<Customer> customers;
  final List<Project> projects;
  final DateTime? initialDate;

  /// Vorbelegung bei einem neuen Eintrag.
  final String? vorProjekt, vorKunde;

  const CalendarEditView({
    super.key,
    this.item,
    required this.customers,
    required this.projects,
    this.initialDate,
    this.vorProjekt,
    this.vorKunde,
  });

  @override
  State<CalendarEditView> createState() => _CalendarEditViewState();
}

class _CalendarEditViewState extends State<CalendarEditView> {
  late String _typ = widget.item?.typ ?? 'event';
  late final _titel = TextEditingController(text: widget.item?.titel ?? '');
  late final _ort = TextEditingController(text: widget.item?.ort ?? '');
  late final _notizen = TextEditingController(text: widget.item?.notizen ?? '');
  late bool _ganztaegig = widget.item?.ganztaegig ?? false;
  late DateTime _start = widget.item?.datumZeit ?? _defaultStart();
  late DateTime? _ende = widget.item?.ende;
  late String? _kundeId = widget.item == null ? widget.vorKunde : widget.item!.kundeId;
  late String? _projektId = widget.item == null ? widget.vorProjekt : widget.item!.projektId;
  late bool _erledigt = widget.item?.erledigt ?? false;
  bool _saving = false;

  final _dateFmt = DateFormat('EEE, dd.MM.yyyy', 'de_DE');
  final _timeFmt = DateFormat('HH:mm');

  DateTime _defaultStart() {
    final base = widget.initialDate ?? DateTime.now();
    final now = DateTime.now();
    final h = base.hour == 0 && base.minute == 0 ? now.hour + 1 : base.hour;
    return DateTime(base.year, base.month, base.day, h.clamp(0, 23), 0);
  }

  @override
  void dispose() {
    _titel.dispose();
    _ort.dispose();
    _notizen.dispose();
    super.dispose();
  }

  String _fmtDate(DateTime d) {
    try {
      return _dateFmt.format(d);
    } catch (_) {
      return DateFormat('dd.MM.yyyy').format(d);
    }
  }

  Future<DateTime?> _pick(DateTime initial, {required bool withTime}) async {
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d == null || !mounted) return null;
    if (!withTime) return DateTime(d.year, d.month, d.day);
    final t = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (t == null) return null;
    return DateTime(d.year, d.month, d.day, t.hour, t.minute);
  }

  String _describe(DateTime d) =>
      _ganztaegig ? _fmtDate(d) : '${_fmtDate(d)}, ${_timeFmt.format(d)} Uhr';

  Future<void> _save() async {
    final titel = _titel.text.trim();
    if (titel.isEmpty) {
      _msg('Bitte einen Titel eingeben');
      return;
    }
    if (_ende != null && _ende!.isBefore(_start)) {
      _msg('Das Ende liegt vor dem Beginn');
      return;
    }
    setState(() => _saving = true);
    try {
      final old = widget.item;
      final next = CalendarItem(
        id: old?.id ?? '',
        userId: old?.userId ?? '',
        typ: _typ,
        titel: titel,
        datumZeit: _start,
        ende: _ende,
        ganztaegig: _ganztaegig,
        ort: _typ == 'event' && _ort.text.trim().isNotEmpty ? _ort.text.trim() : null,
        notizen: _notizen.text.trim().isEmpty ? null : _notizen.text.trim(),
        erledigt: _typ == 'task' ? _erledigt : false,
        kundeId: _kundeId,
        projektId: _projektId,
        createdAt: old?.createdAt,
        googleEventId: old?.googleEventId,
      );
      await SupabaseService.saveCalendarItem(next);
      if (mounted) Navigator.pop(context, 'saved');
    } catch (e) {
      if (mounted) setState(() => _saving = false);
      _msg('Fehler: $e');
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('„${_titel.text.trim().isEmpty ? 'Eintrag' : _titel.text.trim()}“ löschen?'),
        content: widget.item?.googleEventId != null
            ? const Text('Der verknüpfte Termin in Google Kalender wird ebenfalls gelöscht.')
            : null,
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Löschen')),
        ],
      ),
    );
    if (ok == true && mounted) Navigator.pop(context, 'delete');
  }

  void _msg(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.item != null;
    final isEvent = _typ == 'event';
    return Scaffold(
      appBar: AppBar(
        title: Text(existing ? 'Eintrag bearbeiten' : 'Neuer Eintrag'),
        actions: [
          if (existing)
            IconButton(
              tooltip: 'Löschen',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                      value: 'event', label: Text('Termin'), icon: Icon(Icons.event)),
                  ButtonSegment(
                      value: 'task',
                      label: Text('Aufgabe'),
                      icon: Icon(Icons.check_circle_outline)),
                ],
                selected: {_typ},
                onSelectionChanged: (s) => setState(() => _typ = s.first),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _titel,
                autofocus: !existing,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Titel *'),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Ganztägig'),
                value: _ganztaegig,
                onChanged: (v) => setState(() {
                  _ganztaegig = v;
                  if (v) {
                    _start = DateTime(_start.year, _start.month, _start.day);
                    if (_ende != null) {
                      _ende = DateTime(_ende!.year, _ende!.month, _ende!.day);
                    }
                  }
                }),
              ),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.schedule),
                    label: Text('Beginn: ${_describe(_start)}'),
                    onPressed: () async {
                      final d = await _pick(_start, withTime: !_ganztaegig);
                      if (d == null) return;
                      setState(() {
                        final diff = _ende?.difference(_start);
                        _start = d;
                        if (diff != null) _ende = d.add(diff);
                      });
                    },
                  ),
                  if (_ende == null)
                    TextButton.icon(
                      icon: const Icon(Icons.add),
                      label: const Text('Ende setzen'),
                      onPressed: () => setState(() => _ende =
                          _ganztaegig ? _start : _start.add(const Duration(hours: 1))),
                    )
                  else ...[
                    OutlinedButton.icon(
                      icon: const Icon(Icons.schedule_outlined),
                      label: Text('Ende: ${_describe(_ende!)}'),
                      onPressed: () async {
                        final d = await _pick(_ende!, withTime: !_ganztaegig);
                        if (d != null && mounted) setState(() => _ende = d);
                      },
                    ),
                    IconButton(
                      tooltip: 'Ende entfernen',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() => _ende = null),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                initialValue: widget.customers.any((c) => c.id == _kundeId) ? _kundeId : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Kunde'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('– kein Kunde –')),
                  ...widget.customers.map((c) => DropdownMenuItem(
                      value: c.id,
                      child: Text(c.unternehmen?.isNotEmpty == true
                          ? '${c.name} (${c.unternehmen})'
                          : c.name))),
                ],
                onChanged: (v) => setState(() => _kundeId = v),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: widget.projects.any((p) => p.id == _projektId) ? _projektId : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Projekt'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('– kein Projekt –')),
                  ...widget.projects.map(
                      (p) => DropdownMenuItem(value: p.id, child: Text(p.titel))),
                ],
                onChanged: (v) => setState(() => _projektId = v),
              ),
              if (isEvent) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _ort,
                  decoration: const InputDecoration(
                      labelText: 'Ort', prefixIcon: Icon(Icons.place_outlined)),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _notizen,
                minLines: 3,
                maxLines: 8,
                decoration: const InputDecoration(
                    labelText: 'Notizen / Beschreibung', alignLabelWithHint: true),
              ),
              if (!isEvent)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text('Erledigt'),
                  value: _erledigt,
                  onChanged: (v) => setState(() => _erledigt = v ?? false),
                ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: _saving ? null : _save,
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
                          foregroundColor: Theme.of(context).colorScheme.error),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Löschen'),
                      onPressed: _delete,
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
