import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

class WischAktion {
  const WischAktion(this.name, this.icon, this.tue, {this.gefahr = false});
  const WischAktion.loeschen(this.tue)
      : name = 'Löschen',
        icon = Icons.delete_outline,
        gefahr = true;

  final String name;
  final IconData icon;
  final VoidCallback tue;
  final bool gefahr;
}

/// Eine Zeile, die sich nach links wischen lässt und dahinter Knöpfe zeigt. Ganz durchgewischt
/// löst sie die letzte Aktion aus, wenn das „Löschen“ ist; die Aktion fragt selbst nach.
class Wischbar extends StatefulWidget {
  const Wischbar({super.key, required this.aktionen, required this.child, this.rand = EdgeInsets.zero});

  final List<WischAktion> aktionen;
  final Widget child;

  /// Außenabstand der Zeile, damit die Knöpfe genauso hoch sind wie sie.
  final EdgeInsets rand;

  @override
  State<Wischbar> createState() => _WischbarState();
}

class _WischbarState extends State<Wischbar> {
  static const _knopf = 80.0;

  /// Es ist immer höchstens eine Zeile offen.
  static final _offene = ValueNotifier<Object?>(null);

  double _x = 0;
  bool _zieht = false;

  double get _offen => -_knopf * widget.aktionen.length;

  @override
  void initState() {
    super.initState();
    _offene.addListener(_andere);
  }

  @override
  void dispose() {
    _offene.removeListener(_andere);
    super.dispose();
  }

  void _andere() {
    if (_offene.value != this && _x != 0 && mounted) setState(() => _x = 0);
  }

  void _zu() => setState(() => _x = 0);

  void _los(WischAktion a) {
    _zu();
    a.tue();
  }

  void _ende(DragEndDetails d) {
    final tempo = d.primaryVelocity ?? 0;
    final breite = context.size?.width ?? 0;
    _zieht = false;
    if (widget.aktionen.isEmpty) return;
    final letzte = widget.aktionen.last;
    if (letzte.gefahr && -_x > breite * .65 && -_x > -_offen) return _los(letzte);
    setState(() => _x = tempo < -500 || (tempo < 500 && _x < _offen * .4) ? _offen : 0);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      customSemanticsActions: {for (final a in widget.aktionen) CustomSemanticsAction(label: a.name): a.tue},
      child: GestureDetector(
        onHorizontalDragStart: (_) {
          _zieht = true;
          _offene.value = this;
        },
        onHorizontalDragUpdate: (d) =>
            setState(() => _x = (_x + (d.primaryDelta ?? 0)).clamp(-(context.size?.width ?? 0), 0)),
        onHorizontalDragEnd: _ende,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: _x),
          duration: _zieht ? Duration.zero : const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          builder: (context, x, child) => Stack(children: [
            if (x < 0)
              Positioned(
                right: widget.rand.right,
                top: widget.rand.top,
                bottom: widget.rand.bottom,
                width: (-x - widget.rand.right).clamp(0, double.infinity),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (final a in widget.aktionen)
                      Expanded(
                        child: Material(
                          color: a.gefahr ? scheme.error : scheme.surfaceContainerHighest,
                          child: InkWell(
                            onTap: () => _los(a),
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                                    Icon(a.icon, size: 20, color: a.gefahr ? scheme.onError : scheme.onSurface),
                                    Text(a.name, style: TextStyle(fontSize: 12, color: a.gefahr ? scheme.onError : scheme.onSurface)),
                                  ]),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ]),
                ),
              ),
            Transform.translate(offset: Offset(x, 0), child: child),
          ]),
          child: GestureDetector(
            behavior: _x == 0 ? null : HitTestBehavior.opaque,
            onTap: _x == 0 ? null : _zu,
            child: IgnorePointer(ignoring: _x != 0, child: widget.child),
          ),
        ),
      ),
    );
  }
}
