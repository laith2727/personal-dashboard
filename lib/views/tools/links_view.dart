import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/supabase_service.dart';
import '../widgets/confirm.dart';
import '../widgets/leer.dart';
import '../widgets/wischbar.dart';

class Link {
  const Link(this.name, this.url);
  final String name;
  final String url;

  Map<String, dynamic> toJson() => {'name': name, 'url': url};

  /// Ergänzt https:// und lässt nur Web-Adressen zu; null, wenn die Eingabe keine ist.
  static String? adresse(String eingabe) {
    var t = eingabe.trim();
    if (t.isEmpty || t.contains(' ')) return null;
    if (!t.contains('://')) t = 'https://$t';
    final u = Uri.tryParse(t);
    return u != null &&
            (u.scheme == 'https' || u.scheme == 'http') &&
            u.host.contains('.')
        ? t
        : null;
  }
}

/// Die selbst angelegten Verknüpfungen. Gibt auch die Kennung der Liste zurück.
Future<(List<Link>, String)> ladeLinks() async {
  final e = (await SupabaseService.getExtras('links')).lastOrNull;
  return (
    [for (final l in e?.daten['liste'] as List? ?? const []) Link('${(l as Map)['name']}', '${l['url']}')],
    e?.id ?? '',
  );
}

class LinksView extends StatefulWidget {
  const LinksView({super.key});

  @override
  State<LinksView> createState() => _LinksViewState();
}

class _LinksViewState extends State<LinksView> {
  List<Link>? _links;
  String _id = '';

  @override
  void initState() {
    super.initState();
    _laden();
  }

  void _melde(String t) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _laden() async {
    try {
      final (liste, id) = await ladeLinks();
      if (!mounted) return;
      setState(() {
        _id = id;
        _links = liste;
      });
    } catch (e) {
      if (mounted) setState(() => _links = []);
      _melde('Links konnten nicht geladen werden: $e');
    }
  }

  Future<void> _speichern(List<Link> neu) async {
    setState(() => _links = neu);
    try {
      await SupabaseService.saveExtra(
          'links',
          {
            'liste': [for (final l in neu) l.toJson()]
          },
          id: _id);
      await _laden();
    } catch (e) {
      _melde('Speichern fehlgeschlagen: $e');
    }
  }

  Future<void> _bearbeiten([int? i]) async {
    final name = TextEditingController(text: i == null ? '' : _links![i].name);
    final url = TextEditingController(text: i == null ? '' : _links![i].url);
    String? fehler;
    final neu = await showDialog<Link>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(i == null ? 'Neuer Link' : 'Link bearbeiten'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: name,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Name')),
            const SizedBox(height: 12),
            TextField(
                controller: url,
                keyboardType: TextInputType.url,
                decoration:
                    InputDecoration(labelText: 'Adresse', errorText: fehler)),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Abbrechen')),
            FilledButton(
              onPressed: () {
                final a = Link.adresse(url.text);
                if (a == null)
                  return setD(() => fehler = 'Bitte eine Web-Adresse eingeben');
                Navigator.pop(
                    ctx,
                    Link(
                        name.text.trim().isEmpty
                            ? Uri.parse(a).host
                            : name.text.trim(),
                        a));
              },
              child: const Text('Speichern'),
            ),
          ],
        ),
      ),
    );
    if (neu == null) return;
    final l = [..._links!];
    i == null ? l.add(neu) : l[i] = neu;
    await _speichern(l);
  }

  Future<void> _oeffnen(Link l) async {
    final a = Link.adresse(l.url);
    try {
      if (a == null ||
          !await launchUrl(Uri.parse(a),
              mode: LaunchMode.externalApplication)) {
        _melde('${l.name} konnte nicht geöffnet werden.');
      }
    } catch (_) {
      _melde('${l.name} konnte nicht geöffnet werden.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final links = _links;
    return Scaffold(
      appBar: AppBar(title: const Text('Verknüpfungen'), actions: [
        IconButton(
          tooltip: 'Standardliste wiederherstellen',
          icon: const Icon(Icons.restore),
          onPressed: _id.isEmpty
              ? null
              : () async {
                  if (!await confirmDelete(
                      context, 'Standardliste wiederherstellen?',
                      hint: 'Ihre eigenen Links werden entfernt.')) return;
                  await SupabaseService.deleteExtra(_id);
                  await _laden();
                },
        ),
      ]),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: links == null ? null : _bearbeiten,
          icon: const Icon(Icons.add),
          label: const Text('Link')),
      body: links == null
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    children: [
                      if (links.isEmpty)
                        LeerZustand(
                            icon: Icons.link,
                            titel: 'Noch keine Verknüpfungen',
                            text: 'Sammeln Sie hier Seiten, die Sie oft brauchen, zum Beispiel Ihr Portfolio oder den Cloud-Speicher.',
                            aktion: 'Link hinzufügen',
                            onAktion: _bearbeiten),
                      for (var i = 0; i < links.length; i++)
                        Wischbar(key: ValueKey('l$i${links[i].url}'), rand: const EdgeInsets.only(bottom: 8), aktionen: [WischAktion('Bearbeiten', Icons.edit_outlined, () => _bearbeiten(i)), WischAktion.loeschen(() async {
                          if (await confirmDelete(context, '„${links[i].name}“ löschen?')) await _speichern([...links]..removeAt(i));
                        })], child: Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: const Icon(Icons.link),
                            title: Text(links[i].name),
                            subtitle: Text(Uri.tryParse(links[i].url)?.host ??
                                links[i].url),
                            onTap: () => _oeffnen(links[i]),
                            trailing: PopupMenuButton<String>(
                              tooltip: 'Mehr',
                              onSelected: (v) async {
                                if (v == 'edit') return _bearbeiten(i);
                                if (await confirmDelete(
                                    context, '„${links[i].name}“ löschen?')) {
                                  await _speichern([...links]..removeAt(i));
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                    value: 'edit', child: Text('Bearbeiten')),
                                PopupMenuItem(
                                    value: 'del', child: Text('Löschen')),
                              ],
                            ),
                          ),
                        )),
                    ]),
              ),
            ),
    );
  }
}
