import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/content_plan.dart';
import '../../services/hochladen.dart';
import '../../services/supabase_service.dart';
import '../../services/zugang.dart';

const _ziele = {
  'instagram': ('Instagram', 'https://www.instagram.com/'),
  'tiktok': ('TikTok', 'https://www.tiktok.com/upload'),
  'youtube': ('YouTube', 'https://www.youtube.com/upload'),
};

const _video = {'mp4': 'video/mp4', 'mov': 'video/quicktime', 'm4v': 'video/x-m4v', 'webm': 'video/webm'};
const _bild = {'jpg': 'image/jpeg', 'jpeg': 'image/jpeg', 'png': 'image/png', 'heic': 'image/heic'};

String _endung(String name) => name.split('.').last.toLowerCase();

/// Je gewählter Plattform ein Eintrag im Content-Planer.
List<ContentPlanItem> postenEintraege({
  required String text,
  required String hashtags,
  required String? datei,
  required Set<String> plattformen,
  required Set<String> erledigt,
  required DateTime jetzt,
  Map<String, String> links = const {},
}) {
  final zeile = text.trim().split('\n').first;
  final titel = zeile.isNotEmpty ? (zeile.length > 60 ? '${zeile.substring(0, 60)}…' : zeile) : (datei ?? 'Beitrag');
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
        postUrl: links[p],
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
  bool _laedtHoch = false;
  Zugang _z = Zugang();

  /// Stand je Plattform beim Hochladen: läuft, fertig (mit Link oder Hinweis) oder Fehler.
  final _stand = <String, ({bool laeuft, String? text, String? link, bool fehler})>{};
  final _links = <String, String>{};

  @override
  void initState() {
    super.initState();
    Zugang.laden().then((z) {
      if (mounted) setState(() => _z = z);
    });
  }

  bool get _istVideo => _datei != null && _video.containsKey(_endung(_datei!.name));

  /// Kann die App selbst auf diese Plattform hochladen? Sonst bleibt das Übergeben von Hand.
  String? _automatisch(String p) {
    if (!_istVideo) return 'Fotos übergeben Sie von Hand; die Schnittstellen laden nur Videos direkt.';
    return switch (p) {
      'youtube' => _z.googleYouTube ? null : 'Für YouTube bei Google anmelden (Zugänge).',
      'instagram' => kIsWeb
          ? 'Instagram lädt nur aus der App hoch.'
          : (_z.instagram.isEmpty ? 'Instagram-Token fehlt (Zugänge).' : null),
      'tiktok' => kIsWeb
          ? 'TikTok lädt nur aus der App hoch.'
          : (_z.tiktokRefresh.isEmpty ? 'TikTok verbinden (Statistik, Konto).' : null),
      _ => null,
    };
  }

  XFile _xfile() {
    final d = _datei!;
    final typ = _video[_endung(d.name)] ?? _bild[_endung(d.name)];
    return kIsWeb ? XFile.fromData(d.bytes!, name: d.name, mimeType: typ) : XFile(d.path!, mimeType: typ);
  }

  Future<void> _hochladen() async {
    final ziele = [
      for (final p in _ziele.keys)
        if (_gewaehlt.contains(p) && _automatisch(p) == null && !_erledigt.contains(p)) p
    ];
    if (ziele.isEmpty) return;
    setState(() {
      _laedtHoch = true;
      for (final p in ziele) {
        _stand[p] = (laeuft: true, text: 'Wird hochgeladen …', link: null, fehler: false);
      }
    });
    final datei = _xfile();
    final text = _beitragstext;
    final erste = _text.text.trim().split('\n').first;
    final titel = (erste.isEmpty ? _datei!.name : erste).characters.take(100).toString();
    final tags = [
      for (final w in _hashtags.text.split(RegExp(r'\s+')))
        if (w.startsWith('#')) w
    ];
    final h = Hochladen();
    // nacheinander: große Videos nicht dreimal gleichzeitig senden
    for (final p in ziele) {
      try {
        final r = switch (p) {
          'youtube' => await h.youtube(datei, titel, text, tags),
          'instagram' => await h.instagram(datei, text),
          _ => await h.tiktok(datei, text),
        };
        if (r.link != null) _links[p] = r.link!;
        _erledigt.add(p);
        if (mounted)
          setState(() => _stand[p] = (laeuft: false, text: r.hinweis ?? 'Veröffentlicht', link: r.link, fehler: false));
      } catch (e) {
        if (mounted) {
          setState(() => _stand[p] =
              (laeuft: false, text: e.toString().replaceFirst('Exception: ', ''), link: null, fehler: true));
        }
      }
    }
    if (mounted) setState(() => _laedtHoch = false);
  }

  static bool get _teilbar =>
      defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android;

  @override
  void dispose() {
    _text.dispose();
    _hashtags.dispose();
    super.dispose();
  }

  void _melde(String t) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _waehlen() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.media, withData: kIsWeb);
    if (r != null && mounted) {
      setState(() {
        _datei = r.files.single;
        _erledigt.clear();
        _stand.clear();
        _links.clear();
      });
    }
  }

  String get _beitragstext => [_text.text.trim(), _hashtags.text.trim()].where((s) => s.isNotEmpty).join('\n\n');

  Future<void> _uebergeben(String p) async {
    final text = _beitragstext;
    // nicht abwarten: der Browser erlaubt das Teilen nur direkt nach dem Tippen
    final kopiert = text.isEmpty
        ? Future.value(false)
        : Clipboard.setData(ClipboardData(text: text)).then((_) => true, onError: (_) => false);
    final d = _datei;
    try {
      if (_teilbar && d != null) {
        final typ = _video[_endung(d.name)] ?? _bild[_endung(d.name)];
        final x = kIsWeb ? XFile.fromData(d.bytes!, name: d.name, mimeType: typ) : XFile(d.path!, mimeType: typ);
        await Share.shareXFiles([x], text: text.isEmpty ? null : text);
      } else {
        await launchUrl(Uri.parse(_ziele[p]!.$2), mode: LaunchMode.externalApplication);
        if (text.isNotEmpty) {
          _melde(await kopiert
              ? 'Text kopiert. Fügen Sie ihn bei ${_ziele[p]!.$1} ein.'
              : 'Der Text ließ sich nicht kopieren. Bitte kopieren Sie ihn selbst.');
        }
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
          links: _links,
          jetzt: DateTime.now())) {
        await SupabaseService.saveContentPlan(c);
      }
      if (!mounted) return;
      setState(() {
        _text.clear();
        _hashtags.clear();
        _datei = null;
        _erledigt.clear();
        _stand.clear();
        _links.clear();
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
        padding: const EdgeInsets.only(top: 24, bottom: 12), child: Text(t, style: theme.textTheme.titleMedium));
    return Scaffold(
      appBar: AppBar(title: const Text('Posten')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Video wählen, Text schreiben, Plattformen ankreuzen und hochladen.', style: leise),
              titel('Video oder Foto'),
              OutlinedButton.icon(
                  icon: Icon(_datei == null ? Icons.upload_file_outlined : Icons.movie_outlined),
                  label: Text(_datei?.name ?? 'Datei wählen', overflow: TextOverflow.ellipsis),
                  onPressed: _waehlen),
              titel('Text'),
              TextField(
                  controller: _text,
                  minLines: 3,
                  maxLines: 8,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(labelText: 'Beschreibung', alignLabelWithHint: true)),
              const SizedBox(height: 12),
              TextField(controller: _hashtags, decoration: const InputDecoration(labelText: 'Hashtags')),
              titel('Plattformen'),
              for (final z in _ziele.entries) ...[
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(z.value.$1),
                  subtitle: Text(
                      _stand[z.key]?.text ??
                          (_datei == null
                              ? 'Wählen Sie oben ein Video.'
                              : _automatisch(z.key) ?? 'Wird direkt hochgeladen'),
                      style: TextStyle(color: _stand[z.key]?.fehler == true ? theme.colorScheme.error : leise.color)),
                  secondary: _stand[z.key]?.laeuft == true
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : _erledigt.contains(z.key)
                          ? Icon(Icons.check_circle, color: theme.colorScheme.primary)
                          : null,
                  value: _gewaehlt.contains(z.key),
                  onChanged: _laedtHoch
                      ? null
                      : (v) => setState(() => v == true ? _gewaehlt.add(z.key) : _gewaehlt.remove(z.key)),
                ),
                if (_gewaehlt.contains(z.key) &&
                    (_stand[z.key]?.link != null || (_automatisch(z.key) != null && !leer)))
                  Padding(
                    padding: const EdgeInsets.only(left: 48, bottom: 8),
                    child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      if (_stand[z.key]?.link != null)
                        TextButton.icon(
                            icon: const Icon(Icons.open_in_new, size: 16),
                            label: const Text('Ansehen'),
                            onPressed: () =>
                                launchUrl(Uri.parse(_stand[z.key]!.link!), mode: LaunchMode.externalApplication)),
                      if (_automatisch(z.key) != null && !leer) ...[
                        OutlinedButton(
                            onPressed: () => _uebergeben(z.key),
                            child: Text(_teilbar && _datei != null ? 'Von Hand teilen' : 'Von Hand öffnen')),
                        FilterChip(
                            label: const Text('Veröffentlicht'),
                            selected: _erledigt.contains(z.key),
                            onSelected: (v) => setState(() => v ? _erledigt.add(z.key) : _erledigt.remove(z.key))),
                      ],
                    ]),
                  ),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(
                icon: const Icon(Icons.cloud_upload_outlined),
                label: const Text('Hochladen'),
                onPressed: _laedtHoch ||
                        !_istVideo ||
                        !_ziele.keys
                            .any((p) => _gewaehlt.contains(p) && _automatisch(p) == null && !_erledigt.contains(p))
                    ? null
                    : _hochladen,
              ),
              const SizedBox(height: 8),
              Text(
                  'Mit Ihren eigenen Zugängen lädt die App das Video selbst auf alle gewählten Plattformen. '
                  'Was keinen Zugang hat, übergeben Sie von Hand.',
                  style: leise),
              const SizedBox(height: 16),
              OutlinedButton(
                  onPressed: leer || _gewaehlt.isEmpty || _speichert || _laedtHoch ? null : _speichern,
                  child: const Text('Im Content-Planer speichern')),
            ]),
          ),
        ),
      ]),
    );
  }
}
