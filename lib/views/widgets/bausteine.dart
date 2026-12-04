import 'package:flutter/material.dart';

import '../../models/extra.dart';
import '../../services/supabase_service.dart';
import 'confirm.dart';
import 'wischbar.dart';

/// Hängt [neu] an [alt] an; vorhandene Hashtags werden nicht doppelt eingefügt.
String fuegeEin(String alt, String neu, {required bool hashtags}) {
  final a = alt.trimRight();
  if (!hashtags) return a.isEmpty ? neu : '$a\n\n$neu';
  final alle = <String>{
    ...a.split(RegExp(r'\s+')),
    ...neu.split(RegExp(r'\s+'))
  }..remove('');
  return alle.join(' ');
}

/// Gespeicherte Hashtag-Sets oder Caption-Vorlagen einfügen, anlegen, ändern, löschen.
Future<void> zeigeBausteine(BuildContext context, TextEditingController ziel,
        {required bool hashtags}) =>
    showDialog<void>(
        context: context, builder: (_) => _Bausteine(ziel, hashtags));

class _Bausteine extends StatefulWidget {
  const _Bausteine(this.ziel, this.hashtags);
  final TextEditingController ziel;
  final bool hashtags;

  @override
  State<_Bausteine> createState() => _BausteineState();
}

class _BausteineState extends State<_Bausteine> {
  List<Extra>? _alle;
  String? _fehler;

  String get _art => widget.hashtags ? 'hashtags' : 'caption';
  String get _titel => widget.hashtags ? 'Hashtag-Sets' : 'Caption-Vorlagen';

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    try {
      final a = await SupabaseService.getExtras(_art);
      if (mounted) setState(() => _alle = a);
    } catch (e) {
      if (mounted) setState(() => _fehler = '$e');
    }
  }

  Future<void> _bearbeiten([Extra? e]) async {
    final name = TextEditingController(text: e?.text('name') ?? '');
    final text =
        TextEditingController(text: e?.text('text') ?? widget.ziel.text);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(e == null ? 'Neue Vorlage' : 'Vorlage bearbeiten'),
        content: SizedBox(
          width: 360,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: name,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Name')),
            const SizedBox(height: 12),
            TextField(
                controller: text,
                minLines: 3,
                maxLines: 8,
                decoration: const InputDecoration(labelText: 'Text')),
          ]),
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
    );
    if (ok != true || text.text.trim().isEmpty) return;
    await SupabaseService.saveExtra(
        _art,
        {
          'name': name.text.trim().isEmpty ? 'Ohne Namen' : name.text.trim(),
          'text': text.text.trim()
        },
        id: e?.id ?? '');
    await _laden();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(_titel),
        content: SizedBox(
          width: 400,
          child: _fehler != null
              ? Text(_fehler!)
              : _alle == null
                  ? const LinearProgressIndicator()
                  : _alle!.isEmpty
                      ? const Text(
                          'Noch nichts gespeichert. „Neu“ übernimmt den Text aus dem Feld.')
                      : ListView(shrinkWrap: true, children: [
                          for (final e in _alle!)
                            Wischbar(key: ValueKey(e.id), aktionen: [WischAktion('Bearbeiten', Icons.edit_outlined, () => _bearbeiten(e)), WischAktion.loeschen(() async {
                              if (await confirmDelete(context, '„${e.text('name')}“ löschen?')) {
                                await SupabaseService.deleteExtra(e.id);
                                await _laden();
                              }
                            })], child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(e.text('name')),
                              subtitle: Text(e.text('text'),
                                  maxLines: 2, overflow: TextOverflow.ellipsis),
                              onTap: () {
                                widget.ziel.text = fuegeEin(
                                    widget.ziel.text, e.text('text'),
                                    hashtags: widget.hashtags);
                                Navigator.pop(context);
                              },
                              trailing: PopupMenuButton<String>(
                                tooltip: 'Mehr',
                                onSelected: (v) async {
                                  if (v == 'edit') return _bearbeiten(e);
                                  if (await confirmDelete(context,
                                      '„${e.text('name')}“ löschen?')) {
                                    await SupabaseService.deleteExtra(e.id);
                                    await _laden();
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                      value: 'edit', child: Text('Bearbeiten')),
                                  PopupMenuItem(
                                      value: 'del', child: Text('Löschen')),
                                ],
                              ),
                            )),
                        ]),
        ),
        actions: [
          TextButton(onPressed: _bearbeiten, child: const Text('Neu')),
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Schließen')),
        ],
      );
}
