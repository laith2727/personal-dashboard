import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';

/// Öffnet ein Unterschriftsfeld und liefert ein transparentes PNG als Base64.
/// Auf dem Handy füllt es den Bildschirm im Querformat, auch wenn die Drehsperre an ist.
Future<String?> showSignatureDialog(BuildContext context, String title) {
  if (MediaQuery.sizeOf(context).shortestSide < 600) {
    return Navigator.push<String>(context,
        MaterialPageRoute(fullscreenDialog: true, builder: (_) => _Unterschrift(title: title, vollbild: true)));
  }
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _Unterschrift(title: title),
  );
}

class _Unterschrift extends StatefulWidget {
  final String title;
  final bool vollbild;
  const _Unterschrift({required this.title, this.vollbild = false});

  @override
  State<_Unterschrift> createState() => _UnterschriftState();
}

class _UnterschriftState extends State<_Unterschrift> {
  final List<List<Offset>> _strokes = [];

  Future<void> _done() async {
    if (_strokes.isEmpty) return;
    // auf die Schrift zuschneiden, damit sie im PDF groß genug erscheint
    var feld = Rect.fromPoints(_strokes.first.first, _strokes.first.first);
    for (final s in _strokes) {
      for (final o in s) {
        feld = feld.expandToInclude(Rect.fromPoints(o, o));
      }
    }
    feld = feld.inflate(8);
    const scale = 2.0;
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec)
      ..scale(scale)
      ..translate(-feld.left, -feld.top);
    _male(canvas, _strokes);
    final img = await rec.endRecording().toImage((feld.width * scale).round(), (feld.height * scale).round());
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    if (!mounted || data == null) return;
    Navigator.pop(context, base64Encode(data.buffer.asUint8List()));
  }

  Widget get _flaeche => ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: ColoredBox(
          color: Colors.white,
          child: GestureDetector(
            key: const Key('unterschriftsfeld'),
            dragStartBehavior: DragStartBehavior.down,
            onPanStart: (d) => setState(() => _strokes.add([d.localPosition])),
            onPanUpdate: (d) => setState(() => _strokes.last.add(d.localPosition)),
            child: CustomPaint(size: Size.infinite, painter: _Painter(_strokes)),
          ),
        ),
      );

  List<Widget> get _knoepfe => [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
        TextButton(onPressed: () => setState(_strokes.clear), child: const Text('Löschen')),
        FilledButton(onPressed: _done, child: const Text('Übernehmen')),
      ];

  @override
  Widget build(BuildContext context) {
    if (!widget.vollbild) {
      return AlertDialog(
        title: Text(widget.title),
        content: SizedBox(
          width: 520,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Unterschreiben Sie mit dem Finger oder der Maus.'),
            const SizedBox(height: 12),
            AspectRatio(aspectRatio: 2.4, child: _flaeche),
          ]),
        ),
        actions: _knoepfe,
      );
    }
    final hochkant = MediaQuery.orientationOf(context) == Orientation.portrait;
    return Scaffold(
      body: SafeArea(
        child: RotatedBox(
          quarterTurns: hochkant ? 1 : 0,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(widget.title,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Expanded(child: _flaeche),
              const SizedBox(height: 8),
              Wrap(alignment: WrapAlignment.end, spacing: 8, children: _knoepfe),
            ]),
          ),
        ),
      ),
    );
  }
}

void _male(Canvas canvas, List<List<Offset>> strokes) {
  final paint = Paint()
    ..color = Colors.black
    ..strokeWidth = 2.6
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;
  for (final s in strokes) {
    if (s.length == 1) {
      canvas.drawCircle(s.first, 1.3, Paint()..color = Colors.black);
      continue;
    }
    final path = Path()..moveTo(s.first.dx, s.first.dy);
    for (final o in s.skip(1)) {
      path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(path, paint);
  }
}

class _Painter extends CustomPainter {
  final List<List<Offset>> strokes;
  _Painter(this.strokes);

  @override
  void paint(Canvas canvas, Size size) => _male(canvas, strokes);

  @override
  bool shouldRepaint(covariant _Painter old) => true;
}
