import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../widgets/leer.dart';
import '../../models/customer.dart';
import '../../models/profil.dart';
import '../../models/project.dart';
import '../../models/vertrag.dart';
import '../../services/kundenlink.dart';
import '../../services/pdf_helper.dart';
import '../../services/supabase_service.dart';
import '../../services/vertrag_vorlagen.dart';
import '../widgets/link_dialog.dart';
import '../widgets/nachweise.dart';
import '../widgets/signature_dialog.dart';
import '../widgets/wischbar.dart';

final _date = DateFormat('dd.MM.yyyy');

class VertraegeView extends StatefulWidget {
  const VertraegeView({super.key});

  @override
  State<VertraegeView> createState() => _VertraegeViewState();
}

class _VertraegeViewState extends State<VertraegeView> {
  List<Vertrag> _items = [];
  List<Customer> _customers = [];
  List<Project> _projects = [];
  Profil _profil = Profil(userId: '');
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    Kundenlink.neu.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    Kundenlink.neu.removeListener(_load);
    super.dispose();
  }

  void _msg(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        SupabaseService.getVertraege(),
        SupabaseService.getCustomers(),
        SupabaseService.getProjects(),
        SupabaseService.getProfil(),
      ]);
      if (!mounted) return;
      setState(() {
        _items = (r[0] as List<Vertrag>).reversed.toList();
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

  Future<void> _open([Vertrag? v, String? typ]) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => VertragEditView(
          vertrag: v,
          typ: typ ?? v?.typ ?? 'foto_auftrag',
          customers: _customers,
          projects: _projects,
          profil: _profil,
        ),
      ),
    );
    if (changed == true) _load();
  }

  Future<void> _new() async {
    final typ = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final e in Vertrag.typLabels.entries)
              ListTile(
                leading: Icon(switch (e.key) {
                  'foto_auftrag' => Icons.photo_camera_outlined,
                  'video_auftrag' => Icons.videocam_outlined,
                  'model_release' => Icons.person_outline,
                  _ => Icons.home_work_outlined,
                }),
                title: Text(e.value),
                onTap: () => Navigator.pop(ctx, e.key),
              ),
          ],
        ),
      ),
    );
    if (typ != null) _open(null, typ);
  }

  Future<void> _delete(Vertrag v) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('„${v.titel}“ löschen?'),
        content: v.status == 'unterschrieben'
            ? const Text('Der Vertrag ist unterschrieben. Laden Sie vorher das PDF herunter.')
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
    if (ok != true) return;
    try {
      if (Kundenlink.moeglich) await Kundenlink.zurueckziehen('rechnung', 'vertrag:${v.id}');
      await SupabaseService.deleteVertrag(v.id);
      _load();
    } catch (e) {
      _msg('Fehler: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Verträge und Releases')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _new,
        icon: const Icon(Icons.add),
        label: const Text('Neu'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: RefreshIndicator(
                  onRefresh: _load,
                  child: _items.isEmpty
                      ? ListView(children: [
                          LeerZustand(
                            icon: Icons.draw_outlined,
                            titel: 'Noch keine Verträge',
                            text: 'Verträge und Model-Releases aus Vorlagen erstellen und direkt auf dem Gerät unterschreiben lassen.',
                            aktion: 'Vertrag anlegen',
                            onAktion: _new,
                          ),
                        ])
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
                          children: [
                            for (final v in _items)
                              Wischbar(key: ValueKey(v.id), rand: const EdgeInsets.all(4), aktionen: [WischAktion('Öffnen', Icons.edit_outlined, () => _open(v)), WischAktion.loeschen(() => _delete(v))], child: Card(
                                child: ListTile(
                                  onTap: () => _open(v),
                                  leading: Icon(
                                    v.status == 'unterschrieben'
                                        ? Icons.verified_outlined
                                        : Icons.description_outlined,
                                    color: v.status == 'unterschrieben'
                                        ? Colors.green
                                        : null,
                                  ),
                                  title: Text(v.titel),
                                  subtitle: Text(
                                      '${Vertrag.typLabels[v.typ] ?? v.typ} · ${v.parteiName ?? 'ohne Partei'} · ${Vertrag.statusLabels[v.status]} · ${_date.format(v.createdAt)}'),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: () => _delete(v),
                                  ),
                                ),
                              )),
                          ],
                        ),
                ),
              ),
            ),
    );
  }
}

class VertragEditView extends StatefulWidget {
  final Vertrag? vertrag;
  final String typ;
  final List<Customer> customers;
  final List<Project> projects;
  final Profil profil;

  const VertragEditView({
    super.key,
    required this.vertrag,
    required this.typ,
    required this.customers,
    required this.projects,
    required this.profil,
  });

  @override
  State<VertragEditView> createState() => _VertragEditViewState();
}

class _VertragEditViewState extends State<VertragEditView> {
  late Vertrag _v = widget.vertrag ??
      Vertrag(typ: widget.typ, titel: VertragVorlagen.titelFuer(widget.typ, null));
  late final _partei = TextEditingController(text: _v.parteiName ?? '');
  late final _ort = TextEditingController(text: _v.ort ?? '');
  late final _inhalt = TextEditingController(text: _v.inhalt);
  final _honorar = TextEditingController();
  final _termin = TextEditingController();
  final _location = TextEditingController();
  String _nutzung = 'web_social';
  bool _saving = false;

  bool get _signed => _v.status == 'unterschrieben';
  bool get _release => _v.typ.endsWith('release');

  @override
  void initState() {
    super.initState();
    Kundenlink.neu.addListener(_abgeholt);
  }

  /// Der Partner hat über den Link unterschrieben, während der Vertrag offen ist.
  Future<void> _abgeholt() async {
    final v = (await SupabaseService.getVertraege()).where((x) => x.id == _v.id).firstOrNull;
    if (v != null && v.status == 'unterschrieben' && !_signed && mounted) setState(() => _v = v);
  }

  @override
  void dispose() {
    Kundenlink.neu.removeListener(_abgeholt);
    for (final c in [_partei, _ort, _inhalt, _honorar, _termin, _location]) {
      c.dispose();
    }
    super.dispose();
  }

  void _msg(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Customer? get _kunde {
    for (final c in widget.customers) {
      if (c.id == _v.kundeId) return c;
    }
    return null;
  }

  Project? get _projekt {
    for (final p in widget.projects) {
      if (p.id == _v.projektId) return p;
    }
    return null;
  }

  String get _ichName {
    final p = widget.profil;
    final parts = [
      if ((p.firmenname ?? '').isNotEmpty) p.firmenname!,
      if ((p.inhaber ?? '').isNotEmpty) p.inhaber!,
      if ((p.adresse ?? '').isNotEmpty) p.adresse!,
      if ((p.plzOrt ?? '').isNotEmpty) p.plzOrt!,
    ];
    return parts.join(', ');
  }

  void _erzeuge() {
    final text = VertragVorlagen.erzeuge(
      typ: _v.typ,
      auftragnehmer: _ichName,
      gegenpartei: _partei.text.trim(),
      projekt: _projekt?.titel ?? '',
      ort: _ort.text.trim().isEmpty ? '[Ort]' : _ort.text.trim(),
      datum: _date.format(DateTime.now()),
      honorar: _honorar.text.trim().isEmpty ? '' : '${_honorar.text.trim()} €',
      nutzung: _nutzung,
      termin: _termin.text.trim(),
      location: _location.text.trim(),
    );
    setState(() {
      _inhalt.text = text;
      _v = _v.copyWith(titel: VertragVorlagen.titelFuer(_v.typ, _projekt?.titel));
    });
  }

  Vertrag _current() => _v.copyWith(
        parteiName: _partei.text.trim(),
        ort: _ort.text.trim(),
        inhalt: _inhalt.text,
      );

  Future<void> _save({Vertrag? override}) async {
    final v = override ?? _current();
    setState(() => _saving = true);
    try {
      await SupabaseService.saveVertrag(v);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _saving = false);
      _msg('Fehler: $e');
    }
  }

  Future<void> _sign({required bool gegenpartei}) async {
    if (_inhalt.text.trim().isEmpty) {
      _msg('Erzeugen Sie zuerst den Vertragstext');
      return;
    }
    final b64 = await showSignatureDialog(
        context, gegenpartei ? 'Unterschrift Vertragspartner' : 'Meine Unterschrift');
    if (b64 == null) return;
    var v = _current();
    v = gegenpartei
        ? v.copyWith(unterschriftGegenpartei: b64)
        : v.copyWith(unterschriftIch: b64);
    // als unterschrieben markieren, sobald der Vertragspartner unterschrieben hat
    if (v.unterschriftGegenpartei != null) {
      v = v.copyWith(status: 'unterschrieben', unterschriebenAm: DateTime.now());
    }
    if (!mounted) return;
    setState(() => _v = v);
    // eine Unterschrift darf beim Verlassen nicht verloren gehen
    if (v.id.isEmpty) {
      _msg('Tippen Sie auf „Speichern“, damit die Unterschrift bleibt.');
      return;
    }
    try {
      await SupabaseService.saveVertrag(v);
      _msg('Unterschrift gespeichert');
    } catch (e) {
      _msg('Fehler: $e');
    }
  }

  Future<void> _link() async {
    if (_inhalt.text.trim().isEmpty) return _msg('Erzeugen Sie zuerst den Vertragstext');
    if (_v.id.isEmpty) return _msg('Speichern Sie den Vertrag zuerst und öffnen Sie ihn dann wieder.');
    try {
      // ohne eigene Unterschrift fehlt dem fertigen Vertrag eine; Abbrechen sendet trotzdem
      final ich = _v.unterschriftIch ?? await eigeneUnterschrift(context);
      var v = _current().copyWith(unterschriftIch: ich, status: 'gesendet');
      await SupabaseService.saveVertrag(v);
      if (!mounted) return;
      setState(() => _v = v);
      _msg('Der Link wird erstellt');
      final k = _kunde;
      final link = await Kundenlink.vertrag(v, widget.profil, k);
      if (!mounted) return;
      await zeigeKundenlink(context,
          link: link,
          betreff: '${v.titel} zum Unterschreiben',
          an: k?.email ?? '',
          telefon: k?.telefon ?? '',
          zurueck: () => Kundenlink.zurueckziehen('rechnung', 'vertrag:${v.id}'));
    } catch (e) {
      _msg('Fehler: ${e.toString().replaceFirst('Exception: ', '')}');
    }
  }

  Future<void> _unlock() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unterschriften entfernen?'),
        content: const Text(
            'Dann kann der Text wieder bearbeitet werden. Beide Unterschriften werden gelöscht.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Entfernen')),
        ],
      ),
    );
    if (ok == true) {
      if (mounted) setState(() => _v = _current().copyWith(status: 'entwurf', clearSignaturen: true));
    }
  }

  Future<void> _pdf() async {
    try {
      await PdfHelper.shareVertrag(_current(), widget.profil, _kunde);
    } catch (e) {
      _msg('PDF-Fehler: $e');
    }
  }

  Widget _sigBox(String label, String? b64) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          Container(
            height: 80,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: b64 == null
                ? const Center(
                    child: Text('–', style: TextStyle(color: Colors.black38)))
                : Image.memory(base64Decode(b64), fit: BoxFit.contain),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEmpty = _inhalt.text.trim().isEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Text(Vertrag.typLabels[_v.typ] ?? 'Vertrag'),
        actions: [
          IconButton(
              tooltip: 'PDF',
              onPressed: isEmpty ? null : _pdf,
              icon: const Icon(Icons.picture_as_pdf)),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    'Hinweis: Die Vorlagen sind allgemeine Muster und keine Rechtsberatung. '
                    'Lassen Sie sie vor dem regelmäßigen Einsatz anwaltlich prüfen und passen Sie sie an Ihren Fall an.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (_signed)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.verified, color: Colors.green),
                    title: const Text('Unterschrieben'),
                    subtitle: Text(_v.unterschriebenAm == null
                        ? ''
                        : DateFormat('dd.MM.yyyy HH:mm').format(_v.unterschriebenAm!)),
                    trailing:
                        TextButton(onPressed: _unlock, child: const Text('Entsperren')),
                  ),
                ),
              DropdownButtonFormField<String?>(
                initialValue:
                    widget.customers.any((c) => c.id == _v.kundeId) ? _v.kundeId : null,
                isExpanded: true,
                decoration: InputDecoration(
                    labelText: _release ? 'Aus Kunden übernehmen (optional)' : 'Kunde'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('– keiner –')),
                  ...widget.customers
                      .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))),
                ],
                onChanged: _signed
                    ? null
                    : (id) {
                        setState(() {
                          _v = _v.copyWith(kundeId: id);
                          final k = _kunde;
                          if (k != null) {
                            _partei.text = [
                              if ((k.unternehmen ?? '').isNotEmpty) k.unternehmen!,
                              k.name,
                            ].join(', ');
                          }
                        });
                      },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _partei,
                readOnly: _signed,
                decoration: InputDecoration(
                    labelText: switch (_v.typ) {
                  'model_release' => 'Name des Models',
                  'property_release' => 'Eigentümer / Berechtigter',
                  _ => 'Auftraggeber (Name, Anschrift)',
                }),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue:
                    widget.projects.any((p) => p.id == _v.projektId) ? _v.projektId : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Projekt'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('– keins –')),
                  ...widget.projects
                      .map((p) => DropdownMenuItem(value: p.id, child: Text(p.titel))),
                ],
                onChanged: _signed ? null : (id) => setState(() => _v = _v.copyWith(projektId: id)),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ort,
                      readOnly: _signed,
                      decoration: const InputDecoration(labelText: 'Ort'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _honorar,
                      readOnly: _signed,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                          labelText: _release ? 'Gegenleistung (€ / Text)' : 'Honorar (€)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _termin,
                      readOnly: _signed,
                      decoration: const InputDecoration(labelText: 'Termin'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _location,
                      readOnly: _signed,
                      decoration: const InputDecoration(labelText: 'Ort / Adresse der Aufnahme'),
                    ),
                  ),
                ],
              ),
              if (_v.typ.endsWith('auftrag')) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _nutzung,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Nutzungsrechte'),
                  items: VertragVorlagen.nutzungsarten.entries
                      .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                      .toList(),
                  onChanged: _signed ? null : (v) => setState(() => _nutzung = v ?? _nutzung),
                ),
              ],
              const SizedBox(height: 16),
              if (!_signed)
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.tonalIcon(
                    icon: const Icon(Icons.description_outlined),
                    label: Text(isEmpty ? 'Vertragstext erzeugen' : 'Text neu erzeugen'),
                    onPressed: _erzeuge,
                  ),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: _inhalt,
                readOnly: _signed,
                minLines: 12,
                maxLines: 40,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                    labelText: 'Vertragstext', alignLabelWithHint: true),
              ),
              const SizedBox(height: 16),
              Row(children: [
                _sigBox('Auftragnehmer', _v.unterschriftIch),
                const SizedBox(width: 12),
                _sigBox('Vertragspartner', _v.unterschriftGegenpartei),
              ]),
              const SizedBox(height: 8),
              if (!_signed)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.draw_outlined),
                      label: const Text('Ich unterschreibe'),
                      onPressed: () => _sign(gegenpartei: false),
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.draw),
                      label: const Text('Partner unterschreibt'),
                      onPressed: () => _sign(gegenpartei: true),
                    ),
                    if (Kundenlink.moeglich)
                      FilledButton.tonalIcon(
                        icon: const Icon(Icons.link),
                        label: const Text('Per Link unterschreiben lassen'),
                        onPressed: _link,
                      ),
                  ],
                ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : () => _save(),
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
