import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/betrieb.dart';
import '../services/aktualisierung.dart';

/// Fehler und Wünsche an den Betreiber. Ohne Konto bleibt der Weg über die Projektseite.
class MeldenView extends StatefulWidget {
  const MeldenView({super.key, this.senden, this.mitKonto = Betrieb.konto || !Betrieb.lokal});

  /// Für Tests; sonst geht die Meldung an die Funktion `melden`.
  final Future<void> Function(Map<String, String>)? senden;
  final bool mitKonto;

  @override
  State<MeldenView> createState() => _MeldenViewState();
}

class _MeldenViewState extends State<MeldenView> {
  final _text = TextEditingController();
  String _art = 'fehler';
  bool _laeuft = false;
  String? _hinweis;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  static Future<void> _anServer(Map<String, String> m) async {
    try {
      await Supabase.instance.client.functions.invoke('melden', body: m);
    } on FunctionException catch (e) {
      final d = e.details;
      throw Exception(d is Map && d['error'] != null ? d['error'] : 'Das Senden ist fehlgeschlagen (${e.status}).');
    }
  }

  Future<void> _abschicken() async {
    final text = _text.text.trim();
    if (text.length < 10) return setState(() => _hinweis = 'Bitte beschreiben Sie es etwas genauer.');
    setState(() {
      _laeuft = true;
      _hinweis = null;
    });
    String hinweis;
    try {
      await (widget.senden ?? _anServer)({
        'art': _art,
        'text': text,
        'version': Aktualisierung.version,
        'geraet': kIsWeb ? 'Web (${defaultTargetPlatform.name})' : defaultTargetPlatform.name,
      });
      _text.clear();
      hinweis = 'Danke, Ihre Meldung ist angekommen.';
    } catch (e) {
      // der Text bleibt stehen und lässt sich erneut senden
      hinweis = e.toString().replaceFirst('Exception: ', '');
    }
    if (mounted) {
      setState(() {
        _laeuft = false;
        _hinweis = hinweis;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Fehler melden')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(padding: const EdgeInsets.all(16), children: [
              if (!widget.mitKonto) ...[
                const Text('Ohne Konto beschreiben Sie Fehler und Wünsche auf der Projektseite.'),
                const SizedBox(height: 16),
                FilledButton(
                    onPressed: () => launchUrl(Uri.parse('https://github.com/laith2727/personal-dashboard/issues'),
                        mode: LaunchMode.externalApplication),
                    child: const Text('Projektseite öffnen')),
              ] else ...[
                SegmentedButton<String>(
                  segments: const [ButtonSegment(value: 'fehler', label: Text('Fehler')), ButtonSegment(value: 'wunsch', label: Text('Wunsch'))],
                  selected: {_art},
                  onSelectionChanged: (v) => setState(() => _art = v.first),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _text,
                  enabled: !_laeuft,
                  minLines: 6,
                  maxLines: 14,
                  maxLength: 4000,
                  decoration: InputDecoration(
                      alignLabelWithHint: true,
                      labelText: _art == 'fehler' ? 'Was ist passiert, und wobei?' : 'Was wünschen Sie sich?'),
                ),
                const SizedBox(height: 8),
                Text(
                    'Mitgeschickt werden Ihre E-Mail-Adresse für Rückfragen, die Version und die Art des Geräts. Bitte keine Passwörter oder Schlüssel hineinschreiben.',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                const SizedBox(height: 16),
                FilledButton(onPressed: _laeuft ? null : _abschicken, child: Text(_laeuft ? 'Wird gesendet …' : 'Senden')),
                if (_hinweis != null) Padding(padding: const EdgeInsets.only(top: 16), child: Text(_hinweis!)),
              ],
            ]),
          ),
        ),
      );
}
