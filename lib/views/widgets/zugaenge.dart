import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/google_direkt.dart';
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
  final _gId = TextEditingController();
  final _gGeheim = TextEditingController();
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
        _gId.text = z.googleId;
        _gGeheim.text = z.googleGeheimnis;
      });
    });
  }

  @override
  void dispose() {
    _groq.dispose();
    _ig.dispose();
    _gId.dispose();
    _gGeheim.dispose();
    super.dispose();
  }

  Future<void> _speichern() async {
    final ig = _ig.text.trim();
    final z = (await Zugang.laden()).mit({
      'groq': _groq.text.trim(),
      'instagram': ig,
      if (ig != _alt?.instagram) 'instagram_am': '',
      'google_id': _gId.text.trim(),
      'google_geheimnis': _gGeheim.text.trim(),
    });
    await Zugang.speichern(z);
    if (!mounted) return;
    setState(() => _alt = z);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Zugänge gespeichert')));
  }

  Future<void> _google(bool verbinden) async {
    await _speichern();
    try {
      if (verbinden) {
        await GoogleDirekt.anmelden();
      } else {
        await GoogleDirekt.trennen();
      }
      final z = await Zugang.laden();
      if (mounted) setState(() => _alt = z);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
      }
    }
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
      if (!kIsWeb) ...[
        const SizedBox(height: 8),
        TextField(controller: _gId, decoration: const InputDecoration(labelText: 'Google Client-ID (Kalender und Gmail)')),
        const SizedBox(height: 12),
        TextField(controller: _gGeheim, obscureText: true, decoration: const InputDecoration(labelText: 'Google Clientschlüssel')),
        const Text('In der Google Cloud: Kalender- und Gmail-API aktivieren, OAuth-Client vom Typ „Desktop-App“ anlegen.'),
        _link('Google Cloud öffnen', 'https://console.cloud.google.com/apis/credentials'),
        Align(
          alignment: Alignment.centerLeft,
          child: (_alt?.googleToken ?? '').isEmpty
              ? OutlinedButton.icon(icon: const Icon(Icons.login), label: const Text('Mit Google verbinden'), onPressed: () => _google(true))
              : OutlinedButton.icon(icon: const Icon(Icons.link_off), label: Text('Google trennen (${_alt!.googleMail})'), onPressed: () => _google(false)),
        ),
      ],
      const SizedBox(height: 8),
      Align(alignment: Alignment.centerLeft, child: FilledButton.tonal(onPressed: _speichern, child: const Text('Zugänge speichern'))),
    ]);
  }
}
