import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../widgets/leer.dart';
import '../../models/customer.dart';
import '../../models/dokument.dart';
import '../../models/finanz.dart';
import '../../models/profil.dart';
import '../../models/project.dart';
import '../../services/pdf_helper.dart';
import '../../services/plan.dart';
import '../../services/supabase_service.dart';

final _money = NumberFormat.currency(locale: 'de_DE', symbol: '€');
final _date = DateFormat('dd.MM.yyyy');

class DokumenteView extends StatefulWidget {
  const DokumenteView({super.key});

  @override
  State<DokumenteView> createState() => _DokumenteViewState();
}

class _DokumenteViewState extends State<DokumenteView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  List<Dokument> _docs = [];
  List<Customer> _customers = [];
  List<Project> _projects = [];
  Profil _profil = Profil(userId: '');
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabs.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _msg(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        SupabaseService.getDokumente(),
        SupabaseService.getCustomers(),
        SupabaseService.getProjects(),
        SupabaseService.getProfil(),
      ]);
      if (!mounted) return;
      setState(() {
        _docs = r[0] as List<Dokument>;
        _customers = r[1] as List<Customer>;
        _projects = r[2] as List<Project>;
        _profil = r[3] as Profil;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      _msg('Fehler: $e');
    }
  }

  String get _typ => _tabs.index == 0 ? 'angebot' : 'rechnung';

  Customer? _kunde(String? id) {
    for (final c in _customers) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<void> _open([Dokument? d, String? typ]) async {
    if (d == null) {
      final monat = _docs
          .where((x) =>
              x.datum.year == DateTime.now().year &&
              x.datum.month == DateTime.now().month)
          .length;
      if (!Plan.erlaubt(_profil, 'dokumente_pro_monat', monat)) {
        _msg(Plan.hinweis('dokumente_pro_monat'));
        return;
      }
    }
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => DokumentEditView(
          dokument: d,
          typ: typ ?? _typ,
          customers: _customers,
          projects: _projects,
          profil: _profil,
        ),
      ),
    );
    if (changed == true) _load();
  }

  Future<void> _toInvoice(Dokument a) async {
    try {
      final nr = await SupabaseService.nextDokumentNummer(
          'rechnung', _profil.rechnungsPrefix);
      await SupabaseService.saveDokument(Dokument(
        typ: 'rechnung',
        nummer: nr,
        kundeId: a.kundeId,
        projektId: a.projektId,
        datum: DateTime.now(),
        faelligAm: DateTime.now().add(const Duration(days: 14)),
        positionen: a.positionen,
        ustSatz: a.ustSatz,
        notizen: a.notizen,
      ));
      await SupabaseService.saveDokument(a.copyWith(status: 'angenommen'));
      _msg('Rechnung $nr erstellt');
      _tabs.animateTo(1);
      _load();
    } catch (e) {
      _msg('Fehler: $e');
    }
  }

  Future<void> _paid(Dokument r) async {
    try {
      await SupabaseService.saveDokument(r.copyWith(status: 'bezahlt'));
      await SupabaseService.saveFinanz(FinanzEintrag(
        typ: 'einnahme',
        betrag: _profil.kleinunternehmer ? r.netto : r.brutto,
        kategorie: 'Auftrag',
        beschreibung: 'Rechnung ${r.nummer}',
        datum: DateTime.now(),
        projektId: r.projektId,
        kundeId: r.kundeId,
      ));
      _msg('Als bezahlt markiert und als Einnahme gebucht');
      _load();
    } catch (e) {
      _msg('Fehler: $e');
    }
  }

  Future<void> _pdf(Dokument d) async {
    try {
      await PdfHelper.share(d, _profil, _kunde(d.kundeId));
    } catch (e) {
      _msg('PDF-Fehler: $e');
    }
  }

  Future<void> _delete(Dokument d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${d.nummer} löschen?'),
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
    if (ok != true) return;
    try {
      await SupabaseService.deleteDokument(d.id);
      _load();
    } catch (e) {
      _msg('Fehler: $e');
    }
  }

  Color _statusColor(String s) => switch (s) {
        'bezahlt' || 'angenommen' => Colors.green,
        'gesendet' => Colors.blue,
        'abgelehnt' || 'storniert' => Colors.red,
        _ => Colors.grey,
      };

  Widget _list(String typ) {
    final items = _docs.where((d) => d.typ == typ).toList()
      ..sort((a, b) => b.datum.compareTo(a.datum));
    final offen = items
        .where((d) =>
            typ == 'rechnung' && (d.status == 'gesendet' || d.status == 'entwurf'))
        .fold<double>(0, (s, d) => s + d.brutto);
    if (items.isEmpty) {
      final angebot = typ == 'angebot';
      return LeerZustand(
        icon: Icons.receipt_long_outlined,
        titel: angebot ? 'Noch keine Angebote' : 'Noch keine Rechnungen',
        text: angebot
            ? 'Erstellen Sie ein Angebot als PDF und machen Sie daraus später eine Rechnung.'
            : 'Schreiben Sie Ihre erste Rechnung. Anschrift und Bankverbindung kommen aus den Einstellungen.',
        aktion: angebot ? 'Angebot erstellen' : 'Rechnung schreiben',
        onAktion: () => _open(null, typ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
        children: [
          if (typ == 'rechnung')
            Card(
              child: ListTile(
                leading: const Icon(Icons.hourglass_bottom),
                title: const Text('Offene Rechnungen'),
                trailing: Text(_money.format(offen),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          for (final d in items)
            Card(
              child: ListTile(
                onTap: () => _open(d),
                title: Text('${d.nummer} · ${_kunde(d.kundeId)?.name ?? 'Ohne Kunde'}'),
                subtitle: Text(
                    '${_date.format(d.datum)} · ${Dokument.statusLabels[d.status] ?? d.status}'),
                leading: Icon(Icons.circle, size: 12, color: _statusColor(d.status)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_money.format(d.brutto),
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    PopupMenuButton<String>(
                      onSelected: (v) {
                        if (v == 'pdf') _pdf(d);
                        if (v == 'edit') _open(d);
                        if (v == 'invoice') _toInvoice(d);
                        if (v == 'paid') _paid(d);
                        if (v == 'del') _delete(d);
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'pdf', child: Text('PDF exportieren')),
                        const PopupMenuItem(value: 'edit', child: Text('Bearbeiten')),
                        if (d.typ == 'angebot')
                          const PopupMenuItem(
                              value: 'invoice', child: Text('In Rechnung umwandeln')),
                        if (d.typ == 'rechnung' && d.status != 'bezahlt')
                          const PopupMenuItem(
                              value: 'paid', child: Text('Bezahlt + Einnahme buchen')),
                        const PopupMenuItem(value: 'del', child: Text('Löschen')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Angebote & Rechnungen'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [Tab(text: 'Angebote'), Tab(text: 'Rechnungen')],
        ),
        actions: [
          IconButton(
            tooltip: 'Firmendaten',
            icon: const Icon(Icons.business),
            onPressed: () async {
              await Navigator.pushNamed(context, '/profil');
              _load();
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(),
        icon: const Icon(Icons.add),
        label: Text(_tabs.index == 0 ? 'Angebot' : 'Rechnung'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: TabBarView(
                  controller: _tabs,
                  children: [_list('angebot'), _list('rechnung')],
                ),
              ),
            ),
    );
  }
}

class DokumentEditView extends StatefulWidget {
  final Dokument? dokument;
  final String typ;
  final List<Customer> customers;
  final List<Project> projects;
  final Profil profil;

  const DokumentEditView({
    super.key,
    required this.dokument,
    required this.typ,
    required this.customers,
    required this.projects,
    required this.profil,
  });

  @override
  State<DokumentEditView> createState() => _DokumentEditViewState();
}

class _PosCtrl {
  final TextEditingController text;
  final TextEditingController menge;
  final TextEditingController preis;
  _PosCtrl(Position p)
      : text = TextEditingController(text: p.beschreibung),
        menge = TextEditingController(text: _fmt(p.menge)),
        preis = TextEditingController(text: _fmt(p.einzelpreis));

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString().replaceAll('.', ',');

  static double parse(String s) =>
      double.tryParse(s.trim().replaceAll(',', '.')) ?? 0;

  Position toPosition() => Position(
      beschreibung: text.text.trim(),
      menge: parse(menge.text),
      einzelpreis: parse(preis.text));

  void dispose() {
    text.dispose();
    menge.dispose();
    preis.dispose();
  }
}

class _DokumentEditViewState extends State<DokumentEditView> {
  late String _nummer = widget.dokument?.nummer ?? '';
  late String? _kundeId = widget.dokument?.kundeId;
  late String? _projektId = widget.dokument?.projektId;
  late String _status = widget.dokument?.status ?? 'entwurf';
  late DateTime _datum = widget.dokument?.datum ?? DateTime.now();
  late DateTime? _faellig = widget.dokument?.faelligAm ??
      (widget.dokument == null
          ? DateTime.now().add(Duration(days: widget.typ == 'rechnung' ? 14 : 30))
          : null);
  late double _ust = widget.dokument?.ustSatz ??
      (widget.profil.kleinunternehmer ? 0 : 19);
  late final TextEditingController _notizen =
      TextEditingController(text: widget.dokument?.notizen ?? '');
  late final List<_PosCtrl> _pos = (widget.dokument?.positionen.isNotEmpty ?? false)
      ? widget.dokument!.positionen.map(_PosCtrl.new).toList()
      : [_PosCtrl(Position())];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.dokument == null) {
      SupabaseService.nextDokumentNummer(widget.typ, widget.profil.rechnungsPrefix)
          .then((n) {
        if (mounted) setState(() => _nummer = n);
      }).catchError((_) {});
    }
  }

  @override
  void dispose() {
    for (final p in _pos) {
      p.dispose();
    }
    _notizen.dispose();
    super.dispose();
  }

  Dokument _build() => Dokument(
        id: widget.dokument?.id ?? '',
        userId: widget.dokument?.userId ?? '',
        typ: widget.typ,
        nummer: _nummer,
        kundeId: _kundeId,
        projektId: _projektId,
        status: _status,
        datum: _datum,
        faelligAm: _faellig,
        positionen: _pos
            .map((p) => p.toPosition())
            .where((p) => p.beschreibung.isNotEmpty || p.einzelpreis != 0)
            .toList(),
        ustSatz: _ust,
        notizen: _notizen.text.trim().isEmpty ? null : _notizen.text.trim(),
      );

  Future<void> _save() async {
    if (_nummer.isEmpty) return;
    setState(() => _saving = true);
    try {
      await SupabaseService.saveDokument(_build());
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Fehler: $e')));
    }
  }

  Future<DateTime?> _pick(DateTime initial) => showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
      );

  @override
  Widget build(BuildContext context) {
    final doc = _build();
    final istRechnung = widget.typ == 'rechnung';
    final statusOptions = istRechnung
        ? ['entwurf', 'gesendet', 'bezahlt', 'storniert']
        : ['entwurf', 'gesendet', 'angenommen', 'abgelehnt'];
    final status = statusOptions.contains(_status) ? _status : statusOptions.first;

    return Scaffold(
      appBar: AppBar(
        title: Text('${istRechnung ? 'Rechnung' : 'Angebot'} $_nummer'),
        actions: [
          IconButton(
            tooltip: 'PDF',
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: () async {
              try {
                Customer? k;
                for (final c in widget.customers) {
                  if (c.id == _kundeId) k = c;
                }
                await PdfHelper.share(doc, widget.profil, k);
              } catch (e) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text('PDF-Fehler: $e')));
              }
            },
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              DropdownButtonFormField<String?>(
                initialValue: widget.customers.any((c) => c.id == _kundeId) ? _kundeId : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Kunde'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('– kein Kunde –')),
                  ...widget.customers.map(
                      (c) => DropdownMenuItem(value: c.id, child: Text(c.name))),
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
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.event),
                    label: Text('Datum ${_date.format(_datum)}'),
                    onPressed: () async {
                      final d = await _pick(_datum);
                      if (d != null) setState(() => _datum = d);
                    },
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.event_available),
                    label: Text(
                        '${istRechnung ? 'Zahlbar bis' : 'Gültig bis'} ${_faellig == null ? '–' : _date.format(_faellig!)}'),
                    onPressed: () async {
                      final d = await _pick(_faellig ?? _datum);
                      if (d != null) setState(() => _faellig = d);
                    },
                  ),
                  SizedBox(
                    width: 200,
                    child: DropdownButtonFormField<String>(
                      initialValue: status,
                      decoration: const InputDecoration(labelText: 'Status'),
                      items: statusOptions
                          .map((s) => DropdownMenuItem(
                              value: s, child: Text(Dokument.statusLabels[s] ?? s)))
                          .toList(),
                      onChanged: (v) => setState(() => _status = v ?? _status),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text('Positionen', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              for (var i = 0; i < _pos.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 5,
                        child: TextField(
                          controller: _pos[i].text,
                          decoration: const InputDecoration(labelText: 'Beschreibung'),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 64,
                        child: TextField(
                          controller: _pos[i].menge,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Menge'),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 96,
                        child: TextField(
                          controller: _pos[i].preis,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Preis €'),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: _pos.length == 1
                            ? null
                            : () => setState(() => _pos.removeAt(i).dispose()),
                      ),
                    ],
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Position hinzufügen'),
                  onPressed: () => setState(() => _pos.add(_PosCtrl(Position()))),
                ),
              ),
              const Divider(),
              if (!widget.profil.kleinunternehmer)
                Row(
                  children: [
                    const Text('USt-Satz'),
                    const SizedBox(width: 12),
                    SegmentedButton<double>(
                      segments: const [
                        ButtonSegment(value: 0, label: Text('0 %')),
                        ButtonSegment(value: 7, label: Text('7 %')),
                        ButtonSegment(value: 19, label: Text('19 %')),
                      ],
                      selected: {_ust},
                      onSelectionChanged: (s) => setState(() => _ust = s.first),
                    ),
                  ],
                )
              else
                const Text('Kleinunternehmer (§ 19 UStG): keine Umsatzsteuer.'),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('Netto ${_money.format(doc.netto)}'),
                    if (!widget.profil.kleinunternehmer && _ust > 0)
                      Text('USt ${_money.format(doc.ust)}'),
                    Text(
                      'Gesamt ${_money.format(widget.profil.kleinunternehmer ? doc.netto : doc.brutto)}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notizen,
                minLines: 2,
                maxLines: 5,
                decoration: const InputDecoration(
                    labelText: 'Hinweise / Zahlungsbedingungen'),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Speichern'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
