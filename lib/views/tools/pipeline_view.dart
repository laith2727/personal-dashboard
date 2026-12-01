import 'package:flutter/material.dart';

import '../../models/customer.dart';
import '../../models/project.dart';
import '../../services/supabase_service.dart';

class PipelineView extends StatefulWidget {
  const PipelineView({super.key});

  @override
  State<PipelineView> createState() => _PipelineViewState();
}

class _PipelineViewState extends State<PipelineView> {
  List<Project> _projects = [];
  List<Customer> _customers = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _err(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Fehler: $e')));
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        SupabaseService.getProjects(),
        SupabaseService.getCustomers(),
      ]);
      if (!mounted) return;
      setState(() {
        _projects = r[0] as List<Project>;
        _customers = r[1] as List<Customer>;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      _err(e);
    }
  }

  String _customerName(String? id) {
    for (final c in _customers) {
      if (c.id == id) return c.name;
    }
    return 'Kein Kunde';
  }

  Future<void> _move(Project p, ProjektStatus s) async {
    if (p.status == s) return;
    final old = p.status;
    setState(() => _projects =
        _projects.map((e) => e.id == p.id ? e.copyWith(status: s) : e).toList());
    try {
      await SupabaseService.updateProjectStatus(p.id, s);
    } catch (e) {
      setState(() => _projects = _projects
          .map((x) => x.id == p.id ? x.copyWith(status: old) : x)
          .toList());
      _err(e);
    }
  }

  Future<void> _edit([Project? existing]) async {
    final titel = TextEditingController(text: existing?.titel ?? '');
    String? kundeId = existing?.kundeId;
    if (kundeId != null && !_customers.any((c) => c.id == kundeId)) {
      kundeId = null;
    }
    var typ = existing?.typ ?? ProjektTyp.foto;
    var status = existing?.status ?? ProjektStatus.konzept;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(existing == null ? 'Neues Projekt' : 'Projekt bearbeiten'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titel,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Titel'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  value: kundeId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Kunde'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('– kein Kunde –')),
                    ..._customers.map((c) => DropdownMenuItem(
                          value: c.id,
                          child: Text(c.unternehmen?.isNotEmpty == true
                              ? '${c.name} (${c.unternehmen})'
                              : c.name),
                        )),
                  ],
                  onChanged: (v) => setD(() => kundeId = v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<ProjektTyp>(
                  value: typ,
                  decoration: const InputDecoration(labelText: 'Projekttyp'),
                  items: ProjektTyp.values
                      .map((t) => DropdownMenuItem(
                            value: t,
                            child: Row(children: [
                              Icon(t.icon, size: 20),
                              const SizedBox(width: 10),
                              Text(t.label),
                            ]),
                          ))
                      .toList(),
                  onChanged: (v) => setD(() => typ = v ?? typ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<ProjektStatus>(
                  value: status,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: ProjektStatus.values
                      .map((s) =>
                          DropdownMenuItem(value: s, child: Text(s.label)))
                      .toList(),
                  onChanged: (v) => setD(() => status = v ?? status),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Abbrechen')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Speichern')),
          ],
        ),
      ),
    );
    if (saved != true || titel.text.trim().isEmpty) return;
    try {
      final base = existing ??
          Project(
              id: '',
              userId: '',
              titel: '',
              typ: typ,
              status: status,
              shotlist: const [],
              createdAt: DateTime.now());
      await SupabaseService.saveProject(base.copyWith(
        titel: titel.text.trim(),
        kundeId: kundeId,
        clearKunde: kundeId == null,
        typ: typ,
        status: status,
      ));
      await _load();
    } catch (e) {
      _err(e);
    }
  }

  Future<void> _delete(Project p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Projekt löschen?'),
        content: Text('„${p.titel}“ inkl. Shotlist wird gelöscht.'),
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
      await SupabaseService.deleteProject(p.id);
      await _load();
    } catch (e) {
      _err(e);
    }
  }

  Future<void> _openShotlist(Project p) async {
    await Navigator.pushNamed(context, '/shotlist', arguments: p);
    _load();
  }

  Future<void> _openDetail(Project p) async {
    await Navigator.pushNamed(context, '/project', arguments: p);
    _load();
  }

  Widget _card(Project p) {
    final done = p.shotlist.where((s) => s.istErledigt).length;
    final card = Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openShotlist(p),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          child: Row(
            children: [
              Icon(p.typ.icon),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.titel,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(_customerName(p.kundeId),
                        style: Theme.of(context).textTheme.bodySmall),
                    Text('Shotlist: $done/${p.shotlist.length}',
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'edit') _edit(p);
                  if (v == 'del') _delete(p);
                  if (v == 'shot') _openShotlist(p);
                  if (v == 'detail') _openDetail(p);
                  if (v.startsWith('s:')) {
                    _move(p, ProjektStatus.values.firstWhere((s) => s.db == v.substring(2)));
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'detail', child: Text('Details & Checkliste')),
                  const PopupMenuItem(value: 'shot', child: Text('Shotlist öffnen')),
                  const PopupMenuItem(value: 'edit', child: Text('Bearbeiten')),
                  for (final s in ProjektStatus.values)
                    if (s != p.status)
                      PopupMenuItem(value: 's:${s.db}', child: Text('→ ${s.label}')),
                  const PopupMenuItem(value: 'del', child: Text('Löschen')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return LongPressDraggable<Project>(
      data: p,
      feedback: Material(
        color: Colors.transparent,
        child: SizedBox(width: 260, child: Opacity(opacity: .85, child: card)),
      ),
      childWhenDragging: Opacity(opacity: .3, child: card),
      child: card,
    );
  }

  Widget _column(ProjektStatus s, double width) {
    final items = _projects.where((p) => p.status == s).toList();
    final scheme = Theme.of(context).colorScheme;
    return DragTarget<Project>(
      onAcceptWithDetails: (d) => _move(d.data, s),
      builder: (ctx, cand, _) => Container(
        width: width,
        margin: const EdgeInsets.only(right: 12),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: cand.isNotEmpty
              ? scheme.primaryContainer.withOpacity(.4)
              : scheme.surfaceContainerHighest.withOpacity(.4),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8, left: 4),
              child: Text('${s.label} (${items.length})',
                  style: Theme.of(context).textTheme.titleSmall),
            ),
            Expanded(
              child: ListView(children: items.map(_card).toList()),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pipeline'), actions: [
        IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Projekt'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : LayoutBuilder(builder: (ctx, c) {
              final w = c.maxWidth;
              final colW = w < 700 ? w * .82 : (w - 48) / 4 < 260 ? 260.0 : (w - 48) / 4;
              return RefreshIndicator(
                onRefresh: _load,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 0, 80),
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children:
                        ProjektStatus.values.map((s) => _column(s, colW)).toList(),
                  ),
                ),
              );
            }),
    );
  }
}
