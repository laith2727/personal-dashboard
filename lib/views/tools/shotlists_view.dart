import 'package:flutter/material.dart';

import '../../models/project.dart';
import '../../services/supabase_service.dart';

/// Alle Projekte mit ihrer Shotlist.
class ShotlistsView extends StatefulWidget {
  const ShotlistsView({super.key});

  @override
  State<ShotlistsView> createState() => _ShotlistsViewState();
}

class _ShotlistsViewState extends State<ShotlistsView> {
  List<Project>? _projekte;
  Object? _fehler;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    try {
      final p = await SupabaseService.getProjects();
      if (mounted) setState(() => _projekte = p);
    } catch (e) {
      if (mounted) setState(() => _fehler = e);
    }
  }

  Future<void> _oeffne(String route, [Object? p]) async {
    await Navigator.pushNamed(context, route, arguments: p);
    _laden();
  }

  @override
  Widget build(BuildContext context) {
    final p = _projekte;
    return Scaffold(
      appBar: AppBar(title: const Text('Shotlists')),
      body: _fehler != null
          ? Center(child: Text('Laden fehlgeschlagen: $_fehler'))
          : p == null
              ? const Center(child: CircularProgressIndicator())
              : p.isEmpty
                  ? Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Text('Eine Shotlist gehört zu einem Projekt.'),
                        const SizedBox(height: 12),
                        FilledButton(
                            onPressed: () => _oeffne('/pipeline'),
                            child: const Text('Projekt anlegen')),
                      ]),
                    )
                  : ListView(children: [
                      for (final x in p)
                        ListTile(
                          title: Text(x.titel),
                          subtitle: Text(
                              '${x.shotlist.length} Einstellungen, ${x.status.label}'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _oeffne('/shotlist', x),
                        ),
                    ]),
    );
  }
}
