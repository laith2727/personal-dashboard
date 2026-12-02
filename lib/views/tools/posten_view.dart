import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/hochladen.dart';
import '../../services/zugang.dart';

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

/// Ein Reel oder Foto auf Instagram: direkt hochladen oder von Hand übergeben.
class PostenView extends StatefulWidget {
  const PostenView({super.key});

  @override
  State<PostenView> createState() => _PostenViewState();
}

class _PostenViewState extends State<PostenView> {
  final _text = TextEditingController();
  PlatformFile? _datei;
  Zugang _z = Zugang();
  bool _laeuft = false;
  String? _stand, _link;

  static bool get _teilbar =>
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.android;

  bool get _istVideo =>
      _datei != null && _video.containsKey(_endung(_datei!.name));

  /// Warum die App nicht selbst hochladen kann; null, wenn sie es kann.
  String? get _grund {
    if (kIsWeb)
      return 'Direkt hochladen geht in der App für Mac, Windows oder Android.';
    if (_z.instagram.isEmpty)
      return 'Verbinden Sie zuerst Instagram unter „Einstellungen“, „Zugänge“.';
    if (!_istVideo)
      return 'Wählen Sie ein Video. Fotos geben Sie von Hand weiter.';
    return null;
  }

  @override
  void initState() {
    super.initState();
    Zugang.laden().then((z) {
      if (mounted) setState(() => _z = z);
    });
  }

  @override
  void dispose() {
    _text.dispose();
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
        _stand = null;
        _link = null;
      });
    }
  }

  XFile _xfile() {
    final d = _datei!;
    final typ = _video[_endung(d.name)] ?? _bild[_endung(d.name)];
    return kIsWeb
        ? XFile.fromData(d.bytes!, name: d.name, mimeType: typ)
        : XFile(d.path!, mimeType: typ);
  }

  Future<void> _hochladen() async {
    setState(() {
      _laeuft = true;
      _stand = 'Wird hochgeladen …';
    });
    try {
      final r = await Hochladen().instagram(_xfile(), _text.text.trim());
      if (mounted) {
        setState(() {
          _stand = 'Veröffentlicht';
          _link = r.link;
        });
      }
    } catch (e) {
      if (mounted)
        setState(() => _stand = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _laeuft = false);
    }
  }

  Future<void> _vonHand() async {
    final text = _text.text.trim();
    // nicht abwarten: der Browser erlaubt das Teilen nur direkt nach dem Tippen
    final kopiert = text.isEmpty
        ? Future.value(false)
        : Clipboard.setData(ClipboardData(text: text))
            .then((_) => true, onError: (_) => false);
    try {
      if (_teilbar && _datei != null) {
        await Share.shareXFiles([_xfile()], text: text.isEmpty ? null : text);
      } else {
        await launchUrl(Uri.parse('https://www.instagram.com/'),
            mode: LaunchMode.externalApplication);
        if (text.isNotEmpty) {
          _melde(await kopiert
              ? 'Text kopiert. Fügen Sie ihn bei Instagram ein.'
              : 'Der Text ließ sich nicht kopieren. Bitte kopieren Sie ihn selbst.');
        }
      }
    } catch (e) {
      _melde('Übergeben nicht möglich: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final leise =
        TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final leer = _datei == null && _text.text.trim().isEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Auf Instagram posten')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                      icon: Icon(_datei == null
                          ? Icons.upload_file_outlined
                          : Icons.movie_outlined),
                      label: Text(_datei?.name ?? 'Video oder Foto wählen',
                          overflow: TextOverflow.ellipsis),
                      onPressed: _waehlen),
                  const SizedBox(height: 12),
                  TextField(
                      controller: _text,
                      minLines: 3,
                      maxLines: 8,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                          labelText: 'Text und Hashtags',
                          alignLabelWithHint: true)),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                      icon: _laeuft
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.cloud_upload_outlined),
                      label: const Text('Hochladen'),
                      onPressed: _laeuft || _grund != null ? null : _hochladen),
                  const SizedBox(height: 8),
                  Text(
                      _stand ??
                          _grund ??
                          'Das Video geht als Reel auf Ihr Konto.',
                      style: leise),
                  if (_link != null)
                    TextButton(
                        onPressed: () => launchUrl(Uri.parse(_link!),
                            mode: LaunchMode.externalApplication),
                        child: const Text('Ansehen')),
                  const SizedBox(height: 8),
                  OutlinedButton(
                      onPressed: leer ? null : _vonHand,
                      child: Text(_teilbar && _datei != null
                          ? 'Von Hand teilen'
                          : 'Instagram öffnen')),
                ]),
          ),
        ),
      ]),
    );
  }
}
