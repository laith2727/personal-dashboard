import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/zugang.dart';

/// Eigene Schlüssel für KI und Instagram in der lokalen App.
class Zugaenge extends StatefulWidget {
  const Zugaenge({super.key});

  @override
  State<Zugaenge> createState() => _ZugaengeState();
}

class _ZugaengeState extends State<Zugaenge> {
  final _groq = TextEditingController();
  final _ig = TextEditingController();
  Zugang? _alt;

  @override
  void initState() {
    super.initState();
    Zugang.laden().then((z) {
      if (!mounted) return;
      setState(() {
        _alt = z;
        _groq.text = z.groq;
        _ig.text = z.instagram;
      });
    });
  }

  @override
  void dispose() {
    _groq.dispose();
    _ig.dispose();
    super.dispose();
  }

  Future<void> _speichern() async {
    final ig = _ig.text.trim();
    final z = Zugang(groq: _groq.text.trim(), instagram: ig, instagramAm: ig == _alt?.instagram ? _alt?.instagramAm : null);
    await Zugang.speichern(z);
    if (!mounted) return;
    setState(() => _alt = z);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Zugänge gespeichert')));
  }

  Widget _link(String text, String url) => Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          icon: const Icon(Icons.open_in_new, size: 16),
          label: Text(text),
          onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('Die App spricht damit direkt mit dem Anbieter. Die Schlüssel bleiben auf diesem Gerät und werden nicht abgeglichen.'),
      const SizedBox(height: 16),
      TextField(controller: _groq, obscureText: true, decoration: const InputDecoration(labelText: 'Groq-Schlüssel (KI-Assistent, kostenlos)')),
      _link('Schlüssel bei Groq erstellen', 'https://console.groq.com/keys'),
      const SizedBox(height: 8),
      TextField(controller: _ig, obscureText: true, decoration: const InputDecoration(labelText: 'Instagram-Token (Auswertung)')),
      const Text('In Ihrer Meta-App unter „Instagram API“ auf „Token generieren“ tippen. Nötig ist ein Business- oder Creator-Konto.'),
      _link('Meta-Entwicklerseite öffnen', 'https://developers.facebook.com/apps/'),
      const SizedBox(height: 8),
      Align(alignment: Alignment.centerLeft, child: OutlinedButton(onPressed: _speichern, child: const Text('Zugänge speichern'))),
    ]);
  }
}
