import 'dart:convert';

import 'package:flutter/material.dart';

import '../../services/abgleich.dart';
import '../../services/unterschriften.dart';
import 'confirm.dart';
import 'signature_dialog.dart';

/// Die eigene Unterschrift: einmal festlegen, dann steht sie auf jedem Angebot und jeder Rechnung.
class UnterschriftFeld extends StatefulWidget {
  const UnterschriftFeld({super.key, this.onGeaendert});

  final VoidCallback? onGeaendert;

  @override
  State<UnterschriftFeld> createState() => _UnterschriftFeldState();
}

class _UnterschriftFeldState extends State<UnterschriftFeld> {
  String? _bild;

  @override
  void initState() {
    super.initState();
    Abgleich.instance.status.addListener(_laden);
    _laden();
  }

  @override
  void dispose() {
    Abgleich.instance.status.removeListener(_laden);
    super.dispose();
  }

  Future<void> _laden() async {
    try {
      final b = await Unterschriften.meine();
      if (mounted) setState(() => _bild = b);
    } catch (_) {} // ohne Daten bleibt das Feld leer
  }

  Future<void> _speichere(String? b64) async {
    try {
      await Unterschriften.speichereMeine(b64);
      await _laden();
      widget.onGeaendert?.call();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Fehler: $e')));
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (_bild != null)
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(8),
            margin: const EdgeInsets.only(bottom: 8),
            child: Image.memory(base64Decode(_bild!), height: 56, fit: BoxFit.contain, semanticLabel: 'Ihre Unterschrift', gaplessPlayback: true),
          ),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.draw_outlined),
            label: Text(_bild == null ? 'Meine Unterschrift hinzufügen' : 'Meine Unterschrift ersetzen'),
            onPressed: () async {
              final b = await showSignatureDialog(context, 'Meine Unterschrift');
              if (b != null) await _speichere(b);
            },
          ),
          if (_bild != null)
            TextButton(
              onPressed: () async {
                if (await confirmDelete(context, 'Unterschrift entfernen?')) await _speichere(null);
              },
              child: const Text('Entfernen'),
            ),
        ]),
        const SizedBox(height: 4),
        Text('Erscheint auf Angeboten und Rechnungen.', style: Theme.of(context).textTheme.bodySmall),
      ]);
}
