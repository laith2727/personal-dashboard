import 'package:flutter/material.dart';

import '../../models/project.dart';
import '../../models/shotlist.dart';
import '../../services/supabase_service.dart';
import '../widgets/confirm.dart';

class ShotlistView extends StatefulWidget {
  final Project project;
  const ShotlistView({super.key, required this.project});

  @override
  State<ShotlistView> createState() => _ShotlistViewState();
}

class _ShotlistViewState extends State<ShotlistView> {
  late List<ShotlistScene> _scenes;
  bool _saving = false;
  bool _dirty = false;

  static const _sizes = [
    'Totale',
    'Halbtotale',
    'Halbnah',
    'Nah',
    'Groß',
    'Detail',
    'Over-the-Shoulder',
  ];
  static const _moves = [
    'Statisch',
    'Schwenk',
    'Neigen',
    'Fahrt',
    'Handheld',
    'Gimbal',
    'Drohne',
    'Zoom',
  ];

  @override
  void initState() {
    super.initState();
    _scenes = List.of(widget.project.shotlist);
  }

  void _renumber() {
    for (var i = 0; i < _scenes.length; i++) {
      _scenes[i] = _scenes[i].copyWith(szeneNummer: i + 1);
    }
  }

  Future<void> _persist() async {
    _renumber();
    setState(() => _saving = true);
    try {
      await SupabaseService.saveShotlist(widget.project.copyWith(shotlist: _scenes));
      if (mounted) setState(() => _dirty = false);
    } catch (e) {
      if (mounted) {
        setState(() => _dirty = true);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Speichern fehlgeschlagen: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _mutate(VoidCallback fn) {
    setState(fn);
    _persist();
  }

  Future<void> _editScene(int? index) async {
    final s = index == null ? null : _scenes[index];
    final desc = TextEditingController(text: s?.beschreibung ?? '');
    final audio = TextEditingController(text: s?.audioSfx ?? '');
    var size = s?.einstellungsGroesse ?? '';
    var move = s?.kameraBewegung ?? '';
    final sizes = {..._sizes, if (size.isNotEmpty) size}.toList();
    final moves = {..._moves, if (move.isNotEmpty) move}.toList();

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(
              16, 0, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(index == null ? 'Neue Szene' : 'Szene ${s!.szeneNummer}',
                    style: Theme.of(ctx).textTheme.titleMedium),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: size.isEmpty ? null : size,
                  decoration: const InputDecoration(labelText: 'Einstellungsgröße'),
                  items: sizes
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (v) => setS(() => size = v ?? ''),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: move.isEmpty ? null : move,
                  decoration: const InputDecoration(labelText: 'Kamerabewegung'),
                  items: moves
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (v) => setS(() => move = v ?? ''),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: desc,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(labelText: 'Beschreibung'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: audio,
                  decoration: const InputDecoration(labelText: 'Audio / SFX'),
                ),
                const SizedBox(height: 16),
                FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Übernehmen')),
              ],
            ),
          ),
        ),
      ),
    );
    if (ok != true) return;
    _mutate(() {
      final scene = (s ??
              ShotlistScene(
                  szeneNummer: _scenes.length + 1,
                  einstellungsGroesse: '',
                  kameraBewegung: '',
                  beschreibung: '',
                  audioSfx: '',
                  istErledigt: false))
          .copyWith(
        einstellungsGroesse: size,
        kameraBewegung: move,
        beschreibung: desc.text.trim(),
        audioSfx: audio.text.trim(),
      );
      if (index == null) {
        _scenes.add(scene);
      } else {
        _scenes[index] = scene;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final done = _scenes.where((s) => s.istErledigt).length;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.project.titel, overflow: TextOverflow.ellipsis),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Center(
              child: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : _dirty
                      ? IconButton(
                          tooltip: 'Erneut speichern',
                          onPressed: _persist,
                          icon: const Icon(Icons.cloud_off))
                      : Text('$done/${_scenes.length}'),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editScene(null),
        icon: const Icon(Icons.add),
        label: const Text('Szene'),
      ),
      body: _scenes.isEmpty
          ? const Center(child: Text('Noch keine Szenen. Fügen Sie die erste manuell hinzu.'))
          : ReorderableListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
              buildDefaultDragHandles: false,
              itemCount: _scenes.length,
              onReorder: (o, n) => _mutate(() {
                if (n > o) n -= 1;
                _scenes.insert(n, _scenes.removeAt(o));
              }),
              itemBuilder: (ctx, i) {
                final s = _scenes[i];
                final meta = [s.einstellungsGroesse, s.kameraBewegung]
                    .where((e) => e.isNotEmpty)
                    .join(' · ');
                return Dismissible(
                  key: ValueKey('scene_${i}_${s.beschreibung}_${s.szeneNummer}'),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    color: Theme.of(ctx).colorScheme.errorContainer,
                    child: const Icon(Icons.delete),
                  ),
                  onDismissed: (_) => _mutate(() => _scenes.removeAt(i)),
                  child: Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      onTap: () => _editScene(i),
                      leading: Checkbox(
                        value: s.istErledigt,
                        onChanged: (v) => _mutate(
                            () => _scenes[i] = s.copyWith(istErledigt: v ?? false)),
                      ),
                      title: Text(
                        '${s.szeneNummer}. ${s.beschreibung.isEmpty ? 'Ohne Beschreibung' : s.beschreibung}',
                        style: TextStyle(
                            decoration: s.istErledigt
                                ? TextDecoration.lineThrough
                                : null),
                      ),
                      subtitle: Text([
                        if (meta.isNotEmpty) meta,
                        if (s.audioSfx.isNotEmpty) 'Ton: ${s.audioSfx}',
                      ].join('\n')),
                      isThreeLine: meta.isNotEmpty && s.audioSfx.isNotEmpty,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PopupMenuButton<String>(
                            tooltip: 'Mehr',
                            onSelected: (v) async {
                              if (v == 'edit') _editScene(i);
                              if (v == 'del' &&
                                  await confirmDelete(context, 'Szene löschen?')) {
                                _mutate(() => _scenes.removeAt(i));
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'edit', child: Text('Bearbeiten')),
                              PopupMenuItem(value: 'del', child: Text('Löschen')),
                            ],
                          ),
                          ReorderableDragStartListener(
                            index: i,
                            child: const Icon(Icons.drag_handle),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
