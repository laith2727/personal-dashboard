import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/betrieb.dart';
import '../../models/content_plan.dart';
import '../../services/supabase_service.dart';

const _ziele = {
  'instagram': ('Instagram', 'https://www.instagram.com/'),
  'tiktok': ('TikTok', 'https://www.tiktok.com/upload'),
  'youtube': ('YouTube', 'https://www.youtube.com/upload'),
};

const _video = {
  'mp4': 'video/mp4',
  'mov': 'video/quicktime',
  'm4v': 'video/x-m4v',
  'webm': 'video/webm'
};
const _bild = {
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'heic': 'image/heic'
};

String _endung(String name) => name.split('.').last.toLowerCase();

/// Je gewählter Plattform ein Eintrag im Content-Planer.
List<ContentPlanItem> postenEintraege({
  required String text,
  required String hashtags,
  required String? datei,
  required Set<String> plattformen,
  required Set<String> erledigt,
  required DateTime jetzt,
}) {
  final zeile = text.trim().split('\n').first;
  final titel = zeile.isNotEmpty
      ? (zeile.length > 60 ? '${zeile.substring(0, 60)}…' : zeile)
      : (datei ?? 'Beitrag');
  final istBild = datei != null && _bild.containsKey(_endung(datei));
  return [
    for (final p in _ziele.keys.where(plattformen.contains))
      ContentPlanItem(
        titel: titel,
        plattform: p,
        format: istBild ? 'foto' : (p == 'youtube' ? 'video' : 'reel'),
        status: erledigt.contains(p) ? 'veroeffentlicht' : 'produziert',
        geplantFuer: erledigt.contains(p) ? jetzt : null,
        caption: text.trim().isEmpty ? null : text.trim(),
        hashtags: hashtags.trim().isEmpty ? null : hashtags.trim(),
      ),
  ];
}

/// Ein Beitrag, ein Text, nacheinander an alle Plattformen übergeben.
/// shortcut: kein Hochladen über die Schnittstellen; TikTok und YouTube geben das erst nach Prüfung der App frei.
class PostenView extends StatefulWidget {
  const PostenView({super.key});

  @override
  State<PostenView> createState() => _PostenViewState();
}

class _PostenViewState extends State<PostenView> {
  final _text = TextEditingController();
  final _hashtags = TextEditingController();
  PlatformFile? _datei;
  final _gewaehlt = {..._ziele.keys};
  final _erledigt = <String>{};
  bool _speichert = false;

  static bool get _teilbar =>
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.android;

  @override
  void dispose() {
    _text.dispose();
    _hashtags.dispose();
    super.dispose();
  }

  void _melde(String t) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _waehlen() async {
    final r = await FilePicker.platform
        .pickFiles(type: FileType.media, withData: kIsWeb);
    if (r != null && mounted) {
      setState(() {
        _datei = r.files.single;
        _erledigt.clear();
      });
    }
  }

  String get _beitragstext => [_text.text.trim(), _hashtags.text.trim()]
      .where((s) => s.isNotEmpty)
      .join('\n\n');

  Future<void> _uebergeben(String p) async {
    final text = _beitragstext;
    // nicht abwarten: der Browser erlaubt das Teilen nur direkt nach dem Tippen
    if (text.isNotEmpty)
      unawaited(Clipboard.setData(ClipboardData(text: text)));
    final d = _datei;
    try {
      if (_teilbar && d != null) {
        final typ = _video[_endung(d.name)] ?? _bild[_endung(d.name)];
        final x = kIsWeb
            ? XFile.fromData(d.bytes!, name: d.name, mimeType: typ)
            : XFile(d.path!, mimeType: typ);
        await Share.shareXFiles([x], text: text.isEmpty ? null : text);
      } else {
        await launchUrl(Uri.parse(_ziele[p]!.$2),
            mode: LaunchMode.externalApplication);
        if (text.isNotEmpty)
          _melde('Text kopiert. Fügen Sie ihn bei ${_ziele[p]!.$1} ein.');
      }
    } catch (e) {
      _melde('Übergeben nicht möglich: $e');
    }
  }

  Future<void> _speichern() async {
    setState(() => _speichert = true);
    try {
      for (final c in postenEintraege(
          text: _text.text,
          hashtags: _hashtags.text,
          datei: _datei?.name,
          plattformen: _gewaehlt,
          erledigt: _erledigt,
          jetzt: DateTime.now())) {
        await SupabaseService.saveContentPlan(c);
      }
      if (!mounted) return;
      setState(() {
        _text.clear();
        _hashtags.clear();
        _datei = null;
        _erledigt.clear();
      });
      _melde('Im Content-Planer gespeichert');
    } catch (e) {
      _melde('Speichern fehlgeschlagen: $e');
    } finally {
      if (mounted) setState(() => _speichert = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final leise = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    final leer = _datei == null && _text.text.trim().isEmpty;
    Widget titel(String t) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 12),
        child: Text(t, style: theme.textTheme.titleMedium));
    return Scaffold(
      appBar: AppBar(title: const Text('Posten')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                      'Einmal vorbereiten, dann nacheinander an jede Plattform übergeben.',
                      style: leise),
                  titel('Video oder Foto'),
                  OutlinedButton.icon(
                      icon: Icon(_datei == null
                          ? Icons.upload_file_outlined
                          : Icons.movie_outlined),
                      label: Text(_datei?.name ?? 'Datei wählen',
                          overflow: TextOverflow.ellipsis),
                      onPressed: _waehlen),
                  titel('Text'),
                  TextField(
                      controller: _text,
                      minLines: 3,
                      maxLines: 8,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                          labelText: 'Beschreibung', alignLabelWithHint: true)),
                  const SizedBox(height: 12),
                  TextField(
                      controller: _hashtags,
                      decoration: const InputDecoration(labelText: 'Hashtags')),
                  titel('Plattformen'),
                  for (final z in _ziele.entries) ...[
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(z.value.$1),
                      value: _gewaehlt.contains(z.key),
                      onChanged: (v) => setState(() => v == true
                          ? _gewaehlt.add(z.key)
                          : _gewaehlt.remove(z.key)),
                    ),
                    if (_gewaehlt.contains(z.key))
                      Padding(
                        padding: const EdgeInsets.only(left: 48, bottom: 8),
                        child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              FilledButton.tonal(
                                  onPressed:
                                      leer ? null : () => _uebergeben(z.key),
                                  child: Text(_teilbar && _datei != null
                                      ? 'Teilen'
                                      : 'Öffnen')),
                              FilterChip(
                                  label: const Text('Veröffentlicht'),
                                  selected: _erledigt.contains(z.key),
                                  onSelected: (v) => setState(() => v
                                      ? _erledigt.add(z.key)
                                      : _erledigt.remove(z.key))),
                            ]),
                      ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                      _teilbar
                          ? '„Teilen“ gibt die Datei an die gewählte App weiter und kopiert Ihren Text.'
                          : '„Öffnen“ zeigt die Upload-Seite und kopiert Ihren Text. Die Datei wählen Sie dort aus.',
                      style: leise),
                  if (!Betrieb.lokal)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                          'Instagram kann auch automatisch zum Termin veröffentlichen: im Content-Planer.',
                          style: leise),
                    ),
                  const SizedBox(height: 24),
                  FilledButton(
                      onPressed: leer || _gewaehlt.isEmpty || _speichert
                          ? null
                          : _speichern,
                      child: const Text('Im Content-Planer speichern')),
                ]),
          ),
        ),
      ]),
    );
  }
}
