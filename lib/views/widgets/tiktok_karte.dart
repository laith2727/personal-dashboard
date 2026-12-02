import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/tiktok.dart';
import '../../services/zugang.dart';

/// TikTok mit der eigenen Entwickler-App verbinden und abrufen (nur in den Apps).
class TikTokKarte extends StatefulWidget {
  const TikTokKarte({super.key, this.onGeaendert});
  final VoidCallback? onGeaendert;

  @override
  State<TikTokKarte> createState() => _TikTokKarteState();
}

class _TikTokKarteState extends State<TikTokKarte> {
  final _key = TextEditingController();
  final _geheim = TextEditingController();
  Zugang _z = Zugang();
  bool _laeuft = false;

  @override
  void initState() {
    super.initState();
    Zugang.laden().then((z) {
      if (!mounted) return;
      setState(() => _z = z);
      _key.text = z.tiktokKey;
      _geheim.text = z.tiktokGeheimnis;
    });
  }

  @override
  void dispose() {
    _key.dispose();
    _geheim.dispose();
    super.dispose();
  }

  Future<void> _tu(Future<String> Function() f) async {
    setState(() => _laeuft = true);
    final bote = ScaffoldMessenger.of(context);
    try {
      final t = await f();
      bote.showSnackBar(SnackBar(content: Text(t)));
      widget.onGeaendert?.call();
    } catch (e) {
      bote.showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      final z = await Zugang.laden();
      if (mounted)
        setState(() {
          _z = z;
          _laeuft = false;
        });
    }
  }

  Future<String> _verbinden() async {
    await Zugang.speichern(
        (await Zugang.laden()).mit({'tiktok_key': _key.text.trim(), 'tiktok_geheimnis': _geheim.text.trim()}));
    await TikTok.verbinden();
    return 'TikTok verbunden: ${await TikTok.abrufen()} Videos abgerufen.';
  }

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('TikTok', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            const Text(
                'Mit Ihrer eigenen TikTok-Entwickler-App (Login Kit für Desktop, Display API). Rechte: user.info.basic, '
                'user.info.stats, video.list, video.publish. Als Weiterleitung tragen Sie ${TikTok.weiterleitung} ein.'),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('TikTok for Developers öffnen'),
                  onPressed: () => launchUrl(Uri.parse('https://developers.tiktok.com/apps/'),
                      mode: LaunchMode.externalApplication)),
            ),
            if (_z.tiktokRefresh.isEmpty) ...[
              TextField(controller: _key, decoration: const InputDecoration(labelText: 'Client Key')),
              const SizedBox(height: 12),
              TextField(
                  controller: _geheim,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Client Secret')),
              const SizedBox(height: 12),
            ],
            Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (_z.tiktokRefresh.isEmpty)
                FilledButton.tonal(
                    onPressed: _laeuft ? null : () => _tu(_verbinden), child: const Text('Mit TikTok verbinden'))
              else ...[
                Text(_z.tiktokName.isEmpty ? 'Verbunden' : 'Verbunden: ${_z.tiktokName}'),
                FilledButton.tonal(
                    onPressed: _laeuft
                        ? null
                        : () => _tu(() async => 'TikTok aktualisiert: ${await TikTok.abrufen()} Videos.'),
                    child: const Text('TikTok abrufen')),
                TextButton(
                    onPressed: _laeuft
                        ? null
                        : () => _tu(() async {
                              await TikTok.trennen();
                              return 'TikTok getrennt';
                            }),
                    child: const Text('Trennen')),
              ],
              if (_laeuft) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
            ]),
          ]),
        ),
      );
}
