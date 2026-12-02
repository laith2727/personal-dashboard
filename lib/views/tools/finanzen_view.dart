import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../widgets/leer.dart';
import '../../models/customer.dart';
import '../../models/finanz.dart';
import '../../models/project.dart';
import '../../services/supabase_service.dart';
import '../widgets/confirm.dart';
import '../widgets/anhang_dialog.dart';
import '../../services/file_export.dart';
import '../../services/jahresmappe.dart';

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

String _monatLabel(DateTime d) {
  try {
    return DateFormat('MMMM yyyy', 'de_DE').format(d);
  } catch (_) {
    return DateFormat('MM/yyyy').format(d);
  }
}

double _summe(List<FinanzEintrag> liste, bool einnahme) => liste
    .where((e) => e.istEinnahme == einnahme)
    .fold<double>(0, (s, e) => s + e.betrag);

Map<String, double> _nachKategorie(List<FinanzEintrag> liste, bool einnahme) {
  final map = <String, double>{};
  for (final e in liste) {
    if (e.istEinnahme != einnahme) continue;
    final k = e.kategorie ?? 'Ohne Kategorie';
    map[k] = (map[k] ?? 0) + e.betrag;
  }
  return map;
}

class FinanzenView extends StatefulWidget {
  const FinanzenView({super.key});

  @override
  State<FinanzenView> createState() => _FinanzenViewState();
}

class _FinanzenViewState extends State<FinanzenView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this)
    ..addListener(() => setState(() {}));
  List<FinanzEintrag> _eintraege = [];
  List<Project> _projekte = [];
  List<Customer> _kunden = [];
  bool _loading = true;
  String _filter = 'alle';
  DateTime _monat = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final eintraege = List<FinanzEintrag>.of(await SupabaseService.getFinanzen())
        ..sort((a, b) => b.datum.compareTo(a.datum));
      final projekte = await SupabaseService.getProjects();
      final kunden = await SupabaseService.getCustomers();
      if (!mounted) return;
      setState(() {
        _eintraege = eintraege;
        _projekte = projekte;
        _kunden = kunden;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      _showError(e);
    }
  }

  void _showError(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Fehler: ${e.toString().replaceFirst('Exception: ', '')}')),
    );
  }

  Future<void> _bearbeiten([FinanzEintrag? e]) async {
    final ergebnis = await showDialog<FinanzEintrag>(
      context: context,
      builder: (_) => _FinanzDialog(item: e, projekte: _projekte, kunden: _kunden),
    );
    if (ergebnis == null) return;
    try {
      await SupabaseService.saveFinanz(ergebnis);
      await _load();
    } catch (err) {
      _showError(err);
    }
  }

  Future<bool> _loeschen(FinanzEintrag e) async {
    try {
      await SupabaseService.deleteFinanz(e.id);
      return true;
    } catch (err) {
      _showError(err);
      return false;
    }
  }

  List<FinanzEintrag> get _gefiltert {
    if (_filter == 'alle') return _eintraege;
    final einnahme = _filter == 'einnahme';
    return _eintraege.where((e) => e.istEinnahme == einnahme).toList();
  }

  Future<void> _csvKopieren() async {
    final buf = StringBuffer('Datum;Typ;Kategorie;Beschreibung;Betrag\n');
    for (final e in _gefiltert) {
      buf.writeln([
        _datumFmt.format(e.datum),
        e.istEinnahme ? 'Einnahme' : 'Ausgabe',
        e.kategorie ?? '',
        (e.beschreibung ?? '').replaceAll(RegExp(r'[;\n\r]'), ','),
        e.betrag.toStringAsFixed(2).replaceAll('.', ','),
      ].join(';'));
    }
    try {
      await Clipboard.setData(ClipboardData(text: buf.toString()));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('CSV kopiert')),
      );
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _belege(FinanzEintrag e) => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Belege'),
          content: SizedBox(width: 400, child: SingleChildScrollView(child: AnhangListe(art: 'beleg', bezug: e.id, knopf: 'Foto oder PDF anhängen'))),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Schließen'))],
        ),
      );

  Future<void> _jahr() async {
    final jahre = {DateTime.now().year, for (final e in _eintraege) e.datum.year}.toList()..sort((a, b) => b.compareTo(a));
    final wahl = await showDialog<(int, bool)>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Jahresübersicht'),
        children: [
          for (final j in jahre.take(6)) ...[
            SimpleDialogOption(onPressed: () => Navigator.pop(ctx, (j, true)), child: Text('$j als PDF mit Belegen')),
            SimpleDialogOption(onPressed: () => Navigator.pop(ctx, (j, false)), child: Text('$j als Tabelle (CSV)')),
          ],
        ],
      ),
    );
    if (wahl == null) return;
    try {
      final belege = await SupabaseService.getExtras('beleg');
      if (wahl.$2) {
        await shareJahresmappe(_eintraege, wahl.$1, belege);
      } else {
        await FileExport.text('finanzen-${wahl.$1}.csv', '\uFEFF${jahresCsv(_eintraege, wahl.$1, {for (final b in belege) b.bezug ?? ''})}');
      }
    } catch (e) {
      _showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Finanzen'),
        actions: [
          IconButton(
            tooltip: 'CSV kopieren',
            icon: const Icon(Icons.copy),
            onPressed: _csvKopieren,
          ),
          IconButton(tooltip: 'Jahresübersicht', icon: const Icon(Icons.summarize_outlined), onPressed: _loading ? null : _jahr),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: _loading ? null : () => _bearbeiten(),
              icon: const Icon(Icons.add),
              label: const Text('Buchung'),
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Übersicht'),
            Tab(text: 'Buchungen'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabs,
              children: [
                _uebersicht(theme),
                _buchungen(theme),
              ],
            ),
    );
  }

  List<FinanzEintrag> get _monatEintraege => _eintraege
      .where((e) => e.datum.year == _monat.year && e.datum.month == _monat.month)
      .toList();

  Widget _uebersicht(ThemeData theme) {
    final scheme = theme.colorScheme;
    final liste = _monatEintraege;
    final ein = _summe(liste, true);
    final aus = _summe(liste, false);
    final gewinn = ein - aus;

    return _begrenzt(
      SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Vorheriger Monat',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => setState(
                      () => _monat = DateTime(_monat.year, _monat.month - 1)),
                ),
                Expanded(
                  child: Text(
                    _monatLabel(_monat),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Nächster Monat',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => setState(
                      () => _monat = DateTime(_monat.year, _monat.month + 1)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('Gewinn', style: TextStyle(color: scheme.onSurfaceVariant)),
                  const SizedBox(height: 4),
                  Text(_eur.format(gewinn),
                      style: theme.textTheme.displaySmall
                          ?.copyWith(fontWeight: FontWeight.w500, color: gewinn < 0 ? scheme.error : null)),
                  const SizedBox(height: 16),
                  Wrap(spacing: 40, runSpacing: 12, children: [
                    _kennzahl(theme, 'Einnahmen', ein, const Color(0xFF4CC38A)),
                    _kennzahl(theme, 'Ausgaben', aus, scheme.error),
                  ]),
                ]),
              ),
            ),
            const SizedBox(height: 24),
            Text('Nach Kategorie', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            _kategorieSektion(
              theme,
              scheme,
              'Einnahmen',
              _nachKategorie(liste, true),
              Colors.green,
            ),
            const SizedBox(height: 16),
            _kategorieSektion(
              theme,
              scheme,
              'Ausgaben',
              _nachKategorie(liste, false),
              scheme.error,
            ),
            const SizedBox(height: 24),
            Text('Letzte 6 Monate', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            _verlauf(theme, scheme),
          ],
        ),
      ),
    );
  }

  Widget _kennzahl(ThemeData theme, String label, double wert, Color farbe) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: farbe, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Text(label, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
      ]),
      const SizedBox(height: 2),
      Text(_eur.format(wert), style: theme.textTheme.titleLarge),
    ]);
  }

  Widget _kategorieSektion(
    ThemeData theme,
    ColorScheme scheme,
    String titel,
    Map<String, double> werte,
    Color farbe,
  ) {
    if (werte.isEmpty) {
      return Text('Keine $titel in diesem Monat.', style: theme.textTheme.bodySmall);
    }
    final sortiert = werte.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final max = sortiert.first.value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(titel, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        for (final e in sortiert)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(e.key, overflow: TextOverflow.ellipsis),
                    ),
                    Text(_eur.format(e.value), style: theme.textTheme.bodySmall),
                  ],
                ),
                const SizedBox(height: 4),
                Container(
                  height: 10,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: max <= 0 ? 0 : (e.value / max).clamp(0.0, 1.0).toDouble(),
                    child: Container(
                      decoration: BoxDecoration(
                        color: farbe,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _verlauf(ThemeData theme, ColorScheme scheme) {
    final monate = [
      for (var i = 5; i >= 0; i--) DateTime(_monat.year, _monat.month - i),
    ];
    final daten = [
      for (final m in monate)
        _eintraege.where((e) => e.datum.year == m.year && e.datum.month == m.month).toList(),
    ];
    final einn = [for (final l in daten) _summe(l, true)];
    final ausg = [for (final l in daten) _summe(l, false)];
    final max = [...einn, ...ausg].fold<double>(0, (a, b) => b > a ? b : a);

    Widget balken(double wert, Color farbe) {
      final h = max <= 0 ? 0.0 : wert / max * 120;
      return Container(
        height: h,
        decoration: BoxDecoration(
          color: farbe,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 170,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < monate.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(
                      children: [
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(child: balken(einn[i], Colors.green)),
                              const SizedBox(width: 2),
                              Expanded(child: balken(ausg[i], scheme.error)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          DateFormat('MM/yy').format(monate[i]),
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(width: 10, height: 10, color: Colors.green),
            const SizedBox(width: 6),
            Text('Einnahmen', style: theme.textTheme.bodySmall),
            const SizedBox(width: 16),
            Container(width: 10, height: 10, color: scheme.error),
            const SizedBox(width: 6),
            Text('Ausgaben', style: theme.textTheme.bodySmall),
          ],
        ),
      ],
    );
  }

  Widget _buchungen(ThemeData theme) {
    final scheme = theme.colorScheme;
    final liste = _gefiltert;
    return _begrenzt(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'alle', label: Text('Alle')),
                ButtonSegment(
                  value: 'einnahme',
                  label: Text('Einnahmen'),
                  icon: Icon(Icons.arrow_downward),
                ),
                ButtonSegment(
                  value: 'ausgabe',
                  label: Text('Ausgaben'),
                  icon: Icon(Icons.arrow_upward),
                ),
              ],
              selected: {_filter},
              onSelectionChanged: (s) => setState(() => _filter = s.first),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: liste.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        if (_eintraege.isEmpty)
                          LeerZustand(
                            icon: Icons.account_balance_wallet_outlined,
                            titel: 'Noch keine Buchungen',
                            text: 'Einnahmen und Ausgaben erfassen, mit Monatsverlauf und Auswertung.',
                            aktion: 'Erste Buchung erfassen',
                            onAktion: () => _bearbeiten(),
                          )
                        else
                          const Padding(
                              padding: EdgeInsets.all(32),
                              child: Text('Keine Buchungen für diesen Filter.', textAlign: TextAlign.center)),
                      ],
                    )
                  : ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                      children: [for (final e in liste) _buchung(e, scheme)],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buchung(FinanzEintrag e, ColorScheme scheme) {
    final farbe = e.istEinnahme ? Colors.green : scheme.error;
    final b = e.beschreibung?.trim();
    final hatBeschreibung = b != null && b.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Dismissible(
        key: ValueKey(e.id),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          decoration: BoxDecoration(
            color: scheme.errorContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
        ),
        confirmDismiss: (_) => _loeschen(e),
        onDismissed: (_) => setState(() => _eintraege.removeWhere((x) => x.id == e.id)),
        child: Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            onTap: () => _bearbeiten(e),
            leading: CircleAvatar(
              backgroundColor: farbe.withValues(alpha: .15),
              child: Icon(
                e.istEinnahme ? Icons.arrow_downward : Icons.arrow_upward,
                color: farbe,
              ),
            ),
            title: Text(e.kategorie ?? 'Ohne Kategorie'),
            subtitle: Text(
              [_datumFmt.format(e.datum), if (hatBeschreibung) b].join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${e.istEinnahme ? '+' : '-'} ${_eur.format(e.betrag)}',
                  style: TextStyle(color: farbe, fontWeight: FontWeight.w600),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Mehr',
                  onSelected: (v) async {
                    if (v == 'edit') _bearbeiten(e);
                    if (v == 'beleg') _belege(e);
                    if (v == 'del' && await confirmDelete(context, 'Buchung löschen?')) {
                      if (await _loeschen(e) && mounted) {
                        setState(() => _eintraege.removeWhere((x) => x.id == e.id));
                      }
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Bearbeiten')),
                    PopupMenuItem(value: 'beleg', child: Text('Belege')),
                    PopupMenuItem(value: 'del', child: Text('Löschen')),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FinanzDialog extends StatefulWidget {
  const _FinanzDialog({this.item, required this.projekte, required this.kunden});

  final FinanzEintrag? item;
  final List<Project> projekte;
  final List<Customer> kunden;

  @override
  State<_FinanzDialog> createState() => _FinanzDialogState();
}

class _FinanzDialogState extends State<_FinanzDialog> {
  late String _typ = widget.item?.typ ?? 'ausgabe';
  late final _betrag = TextEditingController(
      text: widget.item?.betrag.toStringAsFixed(2).replaceAll('.', ',') ?? '');
  late final _beschreibung = TextEditingController(text: widget.item?.beschreibung ?? '');
  late DateTime _datum = widget.item?.datum ?? DateTime.now();
  late String? _kategorie = _kategorienFuer(_typ).contains(widget.item?.kategorie)
      ? widget.item?.kategorie
      : null;
  late String? _projektId = widget.projekte.any((p) => p.id == widget.item?.projektId)
      ? widget.item?.projektId
      : null;
  late String? _kundeId = widget.kunden.any((k) => k.id == widget.item?.kundeId)
      ? widget.item?.kundeId
      : null;
  String? _fehler;

  @override
  void dispose() {
    _betrag.dispose();
    _beschreibung.dispose();
    super.dispose();
  }

  List<String> _kategorienFuer(String typ) =>
      typ == 'einnahme' ? FinanzEintrag.einnahmeKategorien : FinanzEintrag.ausgabeKategorien;

  Future<void> _pickDatum() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _datum,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _datum = d);
  }

  void _speichern() {
    final betrag = double.tryParse(_betrag.text.trim().replaceAll(',', '.'));
    if (betrag == null || betrag <= 0) {
      setState(() => _fehler = 'Bitte einen gültigen Betrag eingeben.');
      return;
    }
    final base = widget.item;
    Navigator.pop(
      context,
      FinanzEintrag(
        id: base?.id ?? '',
        userId: base?.userId ?? SupabaseService.currentUser?.id ?? '',
        typ: _typ,
        betrag: betrag,
        kategorie: _kategorie,
        beschreibung: _opt(_beschreibung),
        datum: _datum,
        projektId: _projektId,
        kundeId: _kundeId,
        createdAt: base?.createdAt ?? DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(widget.item == null ? 'Neue Buchung' : 'Buchung bearbeiten'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'einnahme',
                  label: Text('Einnahme'),
                  icon: Icon(Icons.arrow_downward),
                ),
                ButtonSegment(
                  value: 'ausgabe',
                  label: Text('Ausgabe'),
                  icon: Icon(Icons.arrow_upward),
                ),
              ],
              selected: {_typ},
              onSelectionChanged: (s) => setState(() {
                _typ = s.first;
                if (!_kategorienFuer(_typ).contains(_kategorie)) _kategorie = null;
              }),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _betrag,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Betrag', suffixText: '€'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              key: ValueKey(_typ),
              initialValue: _kategorie,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Kategorie'),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('– keine –'),
                ),
                for (final k in _kategorienFuer(_typ))
                  DropdownMenuItem<String?>(value: k, child: Text(k)),
              ],
              onChanged: (v) => setState(() => _kategorie = v),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _beschreibung,
              decoration: const InputDecoration(labelText: 'Beschreibung'),
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: _pickDatum,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Datum',
                  suffixIcon: Icon(Icons.calendar_today_outlined),
                ),
                child: Text(_datumFmt.format(_datum)),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              initialValue: _projektId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Projekt (optional)'),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('– kein Projekt –'),
                ),
                for (final p in widget.projekte)
                  DropdownMenuItem<String?>(
                    value: p.id,
                    child: Text(p.titel, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() => _projektId = v),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              initialValue: _kundeId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Kunde (optional)'),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('– kein Kunde –'),
                ),
                for (final k in widget.kunden)
                  DropdownMenuItem<String?>(
                    value: k.id,
                    child: Text(
                      (k.unternehmen?.isNotEmpty == true)
                          ? '${k.name} (${k.unternehmen})'
                          : k.name,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => setState(() => _kundeId = v),
            ),
            if (_fehler != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_fehler!, style: TextStyle(color: scheme.error)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          onPressed: _speichern,
          child: const Text('Speichern'),
        ),
      ],
    );
  }
}
