import 'package:flutter/foundation.dart' show kIsWeb;
import '../../services/belege.dart';
import '../../services/scanner.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../widgets/anhang_dialog.dart';
import '../widgets/leer.dart';
import '../../models/equipment.dart';
import '../../services/supabase_service.dart';
import '../widgets/wischbar.dart';

final _eur = NumberFormat.currency(locale: 'de_DE', symbol: '€');
final _datumFmt = DateFormat('dd.MM.yyyy');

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

Color _statusFarbe(String status, ColorScheme scheme) => switch (status) {
      'verfuegbar' => Colors.green,
      'verliehen' => Colors.orange,
      'reparatur' => scheme.error,
      _ => scheme.outline,
    };

class EquipmentView extends StatefulWidget {
  const EquipmentView({super.key});

  @override
  State<EquipmentView> createState() => _EquipmentViewState();
}

class _EquipmentViewState extends State<EquipmentView> {
  List<Equipment> _items = [];
  Set<String?> _mitRechnung = {};
  bool _loading = true;
  String _query = '';
  String? _filter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final liste = await SupabaseService.getEquipment();
      final rechnungen = await SupabaseService.getExtras('rechnung');
      if (!mounted) return;
      _mitRechnung = {for (final r in rechnungen) r.bezug};
      liste.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      setState(() => _items = liste);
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

  List<Equipment> get _filtered {
    final q = _query.trim().toLowerCase();
    return _items.where((e) {
      if (_filter != null && e.status != _filter) return false;
      if (q.isEmpty) return true;
      return [e.name, e.hersteller, e.seriennummer]
          .whereType<String>()
          .any((s) => s.toLowerCase().contains(q));
    }).toList();
  }

  double get _gesamtwert => _items
      .where((e) => e.status != 'verkauft')
      .fold<double>(0, (sum, e) => sum + (e.kaufpreis ?? 0));

  Future<void> _openForm([Equipment? item]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _EquipmentForm(item: item),
    );
    if (saved == true || item != null) _load(); // Rechnungen ändern sich auch ohne Speichern
  }

  Future<void> _confirmDelete(Equipment e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Gerät löschen?'),
        content: Text('„${e.name}“ wird dauerhaft entfernt.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Löschen'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await SupabaseService.deleteEquipment(e.id);
      if (!mounted) return;
      setState(() => _items.removeWhere((x) => x.id == e.id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gerät gelöscht')),
      );
    } catch (err) {
      _showError(err);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Equipment')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Gerät'),
      ),
      body: _begrenzt(
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Name, Hersteller oder Seriennummer suchen',
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilterChip(
                        label: const Text('Alle'),
                        selected: _filter == null,
                        onSelected: (_) => setState(() => _filter = null),
                      ),
                      for (final s in Equipment.statusLabels.entries)
                        FilterChip(
                          label: Text(s.value),
                          selected: _filter == s.key,
                          onSelected: (_) => setState(() => _filter = s.key),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Card(
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      leading: const Icon(Icons.inventory_2_outlined),
                      title: const Text('Gesamtwert'),
                      trailing: Text(
                        _eur.format(_gesamtwert),
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final list = _filtered;
    return RefreshIndicator(
      onRefresh: _load,
      child: list.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (_items.isEmpty)
                  LeerZustand(
                    icon: Icons.photo_camera_outlined,
                    titel: 'Noch keine Geräte',
                    text: 'Kameras, Objektive und Licht mit Seriennummer und Wert erfassen.',
                    aktion: 'Erstes Gerät anlegen',
                    onAktion: () => _openForm(),
                  )
                else
                  const Padding(padding: EdgeInsets.all(32), child: Text('Keine Treffer.', textAlign: TextAlign.center)),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) => _tile(list[i]),
            ),
    );
  }

  Widget _tile(Equipment e) {
    final scheme = Theme.of(context).colorScheme;
    final farbe = _statusFarbe(e.status, scheme);
    final preis = e.kaufpreis;
    final details = [e.kategorie, e.hersteller]
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .join(' · ');
    final zeile = [
      if (details.isNotEmpty) details,
      Equipment.statusLabels[e.status] ?? e.status,
      if (preis != null) _eur.format(preis),
      if (_mitRechnung.contains(e.id)) 'Rechnung hinterlegt',
    ].join(' · ');

    return Wischbar(key: ValueKey(e.id), aktionen: [WischAktion('Bearbeiten', Icons.edit_outlined, () => _openForm(e)), WischAktion.loeschen(() => _confirmDelete(e))], child: Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        onTap: () => _openForm(e),
        leading: CircleAvatar(
          backgroundColor: farbe.withValues(alpha: .15),
          child: Icon(Icons.inventory_2_outlined, color: farbe),
        ),
        title: Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(zeile, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: IconButton(
          tooltip: 'Löschen',
          icon: Icon(Icons.delete_outline, color: scheme.error),
          onPressed: () => _confirmDelete(e),
        ),
      ),
    ));
  }
}

class _EquipmentForm extends StatefulWidget {
  const _EquipmentForm({this.item});

  final Equipment? item;

  @override
  State<_EquipmentForm> createState() => _EquipmentFormState();
}

class _EquipmentFormState extends State<_EquipmentForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.item?.name ?? '');
  late final _kategorie = TextEditingController(text: widget.item?.kategorie ?? '');
  late final _hersteller = TextEditingController(text: widget.item?.hersteller ?? '');
  late final _seriennummer =
      TextEditingController(text: widget.item?.seriennummer ?? '');
  late final _preis = TextEditingController(
      text: widget.item?.kaufpreis?.toStringAsFixed(2).replaceAll('.', ',') ?? '');
  late final _notizen = TextEditingController(text: widget.item?.notizen ?? '');
  late DateTime? _kaufdatum = widget.item?.kaufdatum;
  late String _status = widget.item?.status ?? 'verfuegbar';
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _kategorie, _hersteller, _seriennummer, _preis, _notizen]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDatum() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _kaufdatum ?? DateTime.now(),
      firstDate: DateTime(1990),
      lastDate: DateTime(2100),
    );
    if (d != null && mounted) setState(() => _kaufdatum = d);
  }

  /// Erst scannen (im Browser nur direkt nach dem Antippen möglich), dann Gerät und Rechnung speichern.
  Future<void> _scanneUndSpeichere() async {
    try {
      final a = await scanne('Rechnung');
      if (a != null && mounted) await _save(scan: a);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> _save({bool mitRechnung = false, Anhang? scan}) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final base = widget.item;
    final item = Equipment(
      id: base?.id ?? '',
      userId: base?.userId ?? SupabaseService.currentUser?.id ?? '',
      name: _name.text.trim(),
      kategorie: _opt(_kategorie),
      hersteller: _opt(_hersteller),
      seriennummer: _opt(_seriennummer),
      kaufdatum: _kaufdatum,
      kaufpreis: double.tryParse(_preis.text.trim().replaceAll(',', '.')),
      status: _status,
      notizen: _opt(_notizen),
      createdAt: base?.createdAt ?? DateTime.now(),
    );
    try {
      final id = await SupabaseService.saveEquipment(item);
      if (mitRechnung || scan != null) {
        try {
          if (scan != null) {
            await anhangSpeichern('rechnung', id, scan);
          } else {
            await anhangHinzufuegen('rechnung', id);
          }
        } catch (e) {
          // das Gerät ist gespeichert; die Rechnung lässt sich beim Bearbeiten nachreichen
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Rechnung nicht gespeichert: ${e.toString().replaceFirst('Exception: ', '')}')));
        }
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Fehler: ${e.toString().replaceFirst('Exception: ', '')}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Align(
      alignment: Alignment.topCenter,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bottom),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    widget.item == null ? 'Neues Gerät' : 'Gerät bearbeiten',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Name *'),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Name ist erforderlich' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _kategorie,
                    decoration: const InputDecoration(labelText: 'Kategorie'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _hersteller,
                    decoration: const InputDecoration(labelText: 'Hersteller'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _seriennummer,
                    decoration: const InputDecoration(labelText: 'Seriennummer'),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: _pickDatum,
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Kaufdatum',
                        suffixIcon: _kaufdatum == null
                            ? const Icon(Icons.calendar_today_outlined)
                            : IconButton(
                                tooltip: 'Datum entfernen',
                                icon: const Icon(Icons.clear),
                                onPressed: () => setState(() => _kaufdatum = null),
                              ),
                      ),
                      child: Text(
                        _kaufdatum == null ? '–' : _datumFmt.format(_kaufdatum!),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _preis,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Kaufpreis',
                      suffixText: '€',
                    ),
                    validator: (v) {
                      final t = v?.trim() ?? '';
                      if (t.isEmpty) return null;
                      return double.tryParse(t.replaceAll(',', '.')) == null
                          ? 'Ungültiger Betrag'
                          : null;
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _status,
                    decoration: const InputDecoration(labelText: 'Status'),
                    items: [
                      for (final s in Equipment.statusLabels.entries)
                        DropdownMenuItem<String>(value: s.key, child: Text(s.value)),
                    ],
                    onChanged: (v) => setState(() => _status = v ?? _status),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _notizen,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: 'Notizen'),
                  ),
                  const SizedBox(height: 16),
                  if (widget.item != null)
                    AnhangListe(art: 'rechnung', bezug: widget.item!.id, knopf: 'Rechnung hinterlegen')
                  else ...[
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      if (kannScannen)
                        FilledButton.tonalIcon(
                          icon: const Icon(Icons.document_scanner_outlined),
                          label: const Text('Rechnung scannen und speichern'),
                          onPressed: _saving ? null : _scanneUndSpeichere,
                        ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.attach_file),
                        label: const Text('Speichern und Rechnung hinterlegen'),
                        onPressed: _saving ? null : () => _save(mitRechnung: true),
                      ),
                    ]),
                    if (kannScannen && kIsWeb) const ScanHinweis(),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _saving ? null : () => _save(),
                    child: _saving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Speichern'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
