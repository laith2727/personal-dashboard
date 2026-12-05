import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../services/abgleich.dart';
import '../../services/rechnungs_design.dart';
import 'confirm.dart';

/// Eigenes Logo für Angebote und Rechnungen; die Größe passt die App selbst an.
class LogoFeld extends StatefulWidget {
  const LogoFeld({super.key, this.onGeaendert});

  final VoidCallback? onGeaendert;

  @override
  State<LogoFeld> createState() => _LogoFeldState();
}

class _LogoFeldState extends State<LogoFeld> {
  Uint8List? _logo;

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
      final l = await RechnungsDesign.logo();
      if (mounted) setState(() => _logo = l);
    } catch (_) {} // ohne Daten bleibt das Feld leer
  }

  Future<void> _tue(Future<void> Function() f) async {
    try {
      await f();
      await _laden();
      widget.onGeaendert?.call();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('FormatException: ', '').replaceFirst('Exception: ', ''))));
      }
    }
  }

  Future<void> _waehle() => _tue(() async {
        final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['png', 'jpg', 'jpeg'], withData: true);
        final bytes = r?.files.single.bytes;
        if (bytes != null) await RechnungsDesign.speichereLogo(RechnungsDesign.logoAufbereiten(bytes));
      });

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (_logo != null)
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(8),
            margin: const EdgeInsets.only(bottom: 8),
            child: Image.memory(_logo!, height: 72, fit: BoxFit.contain, semanticLabel: 'Ihr Logo', gaplessPlayback: true),
          ),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(
              icon: const Icon(Icons.image_outlined), label: Text(_logo == null ? 'Logo hinzufügen' : 'Logo ersetzen'), onPressed: _waehle),
          if (_logo != null)
            TextButton(
              onPressed: () async {
                if (await confirmDelete(context, 'Logo entfernen?')) await _tue(() => RechnungsDesign.speichereLogo(null));
              },
              child: const Text('Entfernen'),
            ),
        ]),
        const SizedBox(height: 4),
        Text('PNG oder JPEG. Die App verkleinert es passend.', style: Theme.of(context).textTheme.bodySmall),
      ]);
}
