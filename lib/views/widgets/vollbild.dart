import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

import '../../models/extra.dart';
import 'teilen_dialog.dart';

/// Öffnet einen Anhang (Bild oder PDF) bildschirmfüllend zum Zoomen.
Future<void> zeigeAnhang(BuildContext context, Extra a) =>
    zeigeVollbild(context, base64Decode(a.text('daten')), a.text('name'), pdf: a.text('mime') == 'application/pdf');

Future<void> zeigeVollbild(BuildContext context, Uint8List bytes, String name, {bool pdf = false}) =>
    Navigator.of(context, rootNavigator: true)
        .push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => _Vollbild(bytes, name, pdf)));

class _Vollbild extends StatefulWidget {
  const _Vollbild(this.bytes, this.name, this.pdf);

  final Uint8List bytes;
  final String name;
  final bool pdf;

  @override
  State<_Vollbild> createState() => _VollbildState();
}

class _VollbildState extends State<_Vollbild> {
  late final Future<List<Uint8List>> _seiten = widget.pdf ? _raster() : Future.value([widget.bytes]);
  final _zoom = TransformationController();
  Offset _tipp = Offset.zero;

  Future<List<Uint8List>> _raster() async {
    final seiten = <Uint8List>[];
    await for (final s in Printing.raster(widget.bytes, dpi: 200)) {
      seiten.add(await s.toPng());
    }
    return seiten;
  }

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  /// Doppeltippen: auf die getippte Stelle vergrößern und zurück.
  void _umschalten() {
    _zoom.value = _zoom.value.isIdentity()
        ? (Matrix4.identity()
          ..translate(-_tipp.dx * 1.5, -_tipp.dy * 1.5)
          ..scale(2.5))
        : Matrix4.identity();
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.pop(context)},
        child: Focus(
          autofocus: true,
          child: Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
              leading: IconButton(tooltip: 'Schließen', icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
              title: Text(widget.name, overflow: TextOverflow.ellipsis),
              actions: [
                IconButton(
                    tooltip: 'Weitergeben, speichern oder drucken',
                    icon: const Icon(Icons.ios_share),
                    onPressed: () => teile(widget.bytes, widget.name)),
              ],
            ),
            body: FutureBuilder<List<Uint8List>>(
              future: _seiten,
              builder: (context, s) {
                if (s.hasError) {
                  return const Center(
                      child: Text('Die Datei lässt sich hier nicht anzeigen. Geben Sie sie oben rechts weiter.',
                          style: TextStyle(color: Colors.white), textAlign: TextAlign.center));
                }
                if (!s.hasData) return const Center(child: CircularProgressIndicator());
                return LayoutBuilder(
                  builder: (context, c) => GestureDetector(
                    onDoubleTapDown: (d) => _tipp = d.localPosition,
                    onDoubleTap: _umschalten,
                    child: InteractiveViewer(
                      transformationController: _zoom,
                      maxScale: 8,
                      constrained: !widget.pdf,
                      child: widget.pdf
                          ? SizedBox(
                              width: c.maxWidth,
                              child: Column(children: [
                                for (final b in s.data!) Padding(padding: const EdgeInsets.only(bottom: 8), child: Image.memory(b, width: c.maxWidth)),
                              ]))
                          : SizedBox.expand(child: Image.memory(s.data!.first, fit: BoxFit.contain, semanticLabel: widget.name)),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
}
