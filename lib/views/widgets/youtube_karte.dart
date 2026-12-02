import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/youtube.dart';
import '../../services/zugang.dart';

/// YouTube verbinden und abrufen (eigener API-Schlüssel, nur in der lokalen App).
class YouTubeKarte extends StatefulWidget {
  const YouTubeKarte({super.key, this.onGeaendert});
  final VoidCallback? onGeaendert;

  @override
  State<YouTubeKarte> createState() => _YouTubeKarteState();
}

class _YouTubeKarteState extends State<YouTubeKarte> {
  final _schluessel = TextEditingController();
  final _kanal = TextEditingController();
  bool _laeuft = false;

  @override
  void initState() {
    super.initState();
    Zugang.laden().then((z) {
      if (!mounted) return;
      _schluessel.text = z.youtubeSchluessel;
      _kanal.text = z.youtubeKanal;
    });
  }

  @override
  void dispose() {
    _schluessel.dispose();
    _kanal.dispose();
    super.dispose();
  }

  void _melde(Object e) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', ''))));
  }

  Future<void> _abrufen() async {
    setState(() => _laeuft = true);
    try {
      final s = _schluessel.text.trim(), k = _kanal.text.trim();
      final n = await YouTube.abrufen(s, k);
      // erst nach erfolgreichem Abruf merken
      await Zugang.speichern((await Zugang.laden())
          .mit({'youtube_schluessel': s, 'youtube_kanal': k}));
      _melde('YouTube aktualisiert: $n Videos.');
      widget.onGeaendert?.call();
    } catch (e) {
      _melde(e);
    } finally {
      if (mounted) setState(() => _laeuft = false);
    }
  }

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('YouTube', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            const Text(
                'Mit einem kostenlosen API-Schlüssel aus der Google Cloud („YouTube Data API v3“). Abgerufen werden Abonnenten und Videos mit Aufrufen, Likes und Kommentaren.'),
            const SizedBox(height: 12),
            TextField(
                controller: _kanal,
                decoration: const InputDecoration(
                    labelText: 'Kanal', hintText: '@meinkanal')),
            const SizedBox(height: 12),
            TextField(
                controller: _schluessel,
                obscureText: true,
                decoration:
                    const InputDecoration(labelText: 'YouTube-API-Schlüssel')),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.icon(
                  onPressed: _laeuft ? null : _abrufen,
                  icon: const Icon(Icons.sync),
                  label: Text(_laeuft ? 'Bitte warten …' : 'YouTube abrufen')),
              TextButton.icon(
                icon: const Icon(Icons.open_in_new, size: 16),
                label: const Text('Schlüssel erstellen'),
                onPressed: () => launchUrl(
                    Uri.parse(
                        'https://console.cloud.google.com/apis/library/youtube.googleapis.com'),
                    mode: LaunchMode.externalApplication),
              ),
            ]),
          ]),
        ),
      );
}
