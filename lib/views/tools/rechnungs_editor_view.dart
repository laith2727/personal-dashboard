import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/customer.dart';
import '../../models/dokument.dart';
import '../../models/profil.dart';
import '../../models/rechnungs_layout.dart';
import '../../services/unterschriften.dart';
import '../../services/rechnungs_design.dart';
import '../../services/supabase_service.dart';
import '../widgets/confirm.dart';
import '../widgets/logo_feld.dart';
import '../widgets/unterschrift_feld.dart';
import '../widgets/teilen_dialog.dart';

const _farben = [0xFF1B1B1D, 0xFF5D5B58, 0xFF9A6620, 0xFF1F4E79, 0xFF2E6B4F, 0xFF8C2F2F];
const _akzente = [0xFFE9E9E7, 0xFFF6E3C2, 0xFFD9E6F2, 0xFFDDEBE2, 0xFFF1DADA, 0xFFFFFFFF];

/// Rechnung wie auf einer Arbeitsfläche gestalten: Bausteine antippen, ziehen und anpassen.
class RechnungsEditorView extends StatefulWidget {
  const RechnungsEditorView({super.key});

  @override
  State<RechnungsEditorView> createState() => _RechnungsEditorViewState();
}

class _RechnungsEditorViewState extends State<RechnungsEditorView> {
  RechnungsLayout? _l;
  Profil _profil = Profil(userId: '');
  Uint8List? _logo, _unterschrift;
  String? _wahl;
  bool _geaendert = false;
  int _textStand = 0; // erneuert das Textfeld nach „Standardtext wiederherstellen“
  // genaue Lage während des Ziehens; angezeigt wird sie im 4er-Raster
  double _zx = 0, _zy = 0;

  final _kunde = Customer(name: 'Erika Beispiel', unternehmen: 'Beispiel GmbH', adresse: 'Musterweg 1', plzOrt: '12345 Musterstadt');
  final _muster = Dokument(
    typ: 'rechnung',
    nummer: 'R-2026-001',
    datum: DateTime.now(),
    faelligAm: DateTime.now().add(const Duration(days: 14)),
    positionen: [
      Position(beschreibung: 'Fotoshooting, halber Tag', einzelpreis: 450),
      Position(beschreibung: 'Bearbeitete Bilder', menge: 20, einzelpreis: 8)
    ],
    ustSatz: 19,
  );

  @override
  void initState() {
    super.initState();
    _laden();
  }

  void _melde(Object e) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))));
  }

  Future<void> _laden() async {
    try {
      final p = await SupabaseService.getProfil();
      final l = await RechnungsDesign.layout();
      final logo = await RechnungsDesign.logo();
      final meine = await Unterschriften.meine();
      if (mounted) {
        setState(() {
          _profil = p;
          _logo = logo;
          _unterschrift = meine == null ? null : base64Decode(meine);
          // beim Neuladen nach einem Logo-Wechsel bleiben ungespeicherte Änderungen
          _l ??= l ?? RechnungsLayout.standard();
          _gespeichert ??= _stand;
        });
      }
    } catch (e) {
      _melde(e);
    }
  }

  // Stände der Vorlage zum Zurücknehmen und Wiederholen
  final _zurueck = <String>[], _vor = <String>[];
  String? _gespeichert, _gruppe;
  DateTime _wann = DateTime(0);
  final _fokus = FocusNode();

  @override
  void dispose() {
    _fokus.dispose();
    super.dispose();
  }

  String get _stand => jsonEncode(_l!.toJson());

  /// Änderungen derselben [gruppe] (ein Zug, ein Regler, flüssiges Tippen) sind ein Schritt.
  void _aendere(VoidCallback f, [String? gruppe]) {
    final vorher = _stand;
    setState(f);
    if (_stand == vorher) return;
    final jetzt = DateTime.now();
    final weiter = gruppe != null && gruppe == _gruppe && (!gruppe.startsWith('text') || jetzt.difference(_wann).inMilliseconds < 1000);
    if (!weiter) _zurueck.add(vorher);
    _gruppe = gruppe;
    _wann = jetzt;
    _vor.clear();
    setState(() => _geaendert = true);
  }

  void _springe(List<String> von, List<String> nach) {
    if (_l == null || von.isEmpty) return;
    nach.add(_stand);
    final ziel = von.removeLast();
    setState(() {
      _l = RechnungsLayout.fromJson(jsonDecode(ziel) as Map<String, dynamic>);
      _gruppe = null;
      _geaendert = ziel != _gespeichert;
      _textStand++;
    });
  }

  void _rueckgaengig() => _springe(_zurueck, _vor);
  void _wiederholen() => _springe(_vor, _zurueck);

  void _waehle(String? id) {
    _fokus.requestFocus(); // aus einem Textfeld heraus, damit die Tastenkürzel wieder der Seite gelten
    setState(() => _wahl = id);
  }

  Future<void> _speichere() async {
    try {
      final stand = _stand;
      await RechnungsDesign.speichereLayout(_l);
      _gespeichert = stand;
      if (mounted) setState(() => _geaendert = _stand != stand);
      _melde('Vorlage gespeichert');
    } catch (e) {
      _melde(e);
    }
  }

  Future<void> _zuruecksetzen() async {
    if (!await confirmDelete(context, 'Eigene Vorlage verwerfen und die Standardvorlage verwenden?')) return;
    try {
      await RechnungsDesign.speichereLayout(null);
    } catch (e) {
      return _melde(e);
    }
    if (!mounted) return;
    setState(() {
      _l = RechnungsLayout.standard();
      _wahl = null;
      _geaendert = false;
      _textStand++;
      _zurueck.clear();
      _vor.clear();
      _gespeichert = _stand;
    });
  }

  Future<void> _vorschau() async {
    try {
      await teile(await gestaltetesPdf(_muster, _profil, _kunde, _l!, _logo, Unterschriften(ich: _unterschrift)), 'Vorschau-Rechnung.pdf');
    } catch (e) {
      _melde('Vorschau fehlgeschlagen: $e');
    }
  }

  void _neu(String art) => _aendere(() {
        final b = Baustein(
            id: '$art-${DateTime.now().microsecondsSinceEpoch}',
            art: art,
            x: 40,
            y: 640,
            w: art == 'linie' ? 515 : 240,
            h: art == 'linie' ? 2 : 32,
            text: art == 'text' ? 'Vielen Dank für Ihren Auftrag.' : '');
        _l!.bausteine.add(b);
        _wahl = b.id;
      });

  Widget _inhalt(Baustein b, double s) {
    final farbe = Color(b.farbe);
    TextStyle stil([bool fett = false]) =>
        TextStyle(fontSize: b.groesse * s, height: 1.25, color: farbe, fontWeight: fett || b.fett ? FontWeight.w700 : FontWeight.w400);
    final ausrichtung = b.ausrichtung == 'rechts' ? TextAlign.right : (b.ausrichtung == 'mitte' ? TextAlign.center : TextAlign.left);
    switch (b.art) {
      case 'linie':
        return ColoredBox(color: farbe);
      case 'logo':
        return _logo == null
            ? Center(child: Text('Logo', style: TextStyle(fontSize: 10 * s, color: Colors.black38)))
            : Image.memory(_logo!,
                fit: BoxFit.contain, alignment: b.ausrichtung == 'rechts' ? Alignment.topRight : Alignment.topLeft, gaplessPlayback: true);
      case 'unterschrift':
        return _unterschrift == null
            ? Center(child: Text('Noch keine Unterschrift hinterlegt', textAlign: TextAlign.center, style: TextStyle(fontSize: 9 * s, color: Colors.black38)))
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: Image.memory(_unterschrift!, fit: BoxFit.contain, alignment: b.ausrichtung == 'rechts' ? Alignment.topRight : Alignment.topLeft, gaplessPlayback: true)),
                Container(height: 1, color: Colors.black45),
                Text((_profil.inhaber ?? '').isNotEmpty ? _profil.inhaber! : _profil.firmenname ?? '', textAlign: ausrichtung, style: stil()),
              ]);
      case 'positionen':
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
              color: Color(_l!.akzent),
              padding: EdgeInsets.all(4 * s),
              child: Text(spalten(b).join(' · '), style: stil(true))),
          for (final p in _muster.positionen)
            Padding(
              padding: EdgeInsets.all(4 * s),
              child: Row(children: [
                Expanded(child: Text(p.beschreibung, style: stil())),
                Text('${p.summe.toStringAsFixed(2).replaceAll('.', ',')} €', style: stil())
              ]),
            ),
        ]);
      default:
        final zeilen = bausteinZeilen(b, _muster, _profil, _kunde);
        return Text(zeilen.isEmpty || zeilen.every((z) => z.isEmpty) ? Baustein.namen[b.art]! : zeilen.join('\n'),
            textAlign: ausrichtung, style: stil());
    }
  }

  Widget _flaeche(double breite) {
    final s = breite / seitenBreite;
    final akzent = Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: breite,
      height: seitenHoehe * s,
      child: ColoredBox(
        color: Colors.white,
        child: Stack(children: [
          Positioned.fill(child: GestureDetector(onTap: () => _waehle(null))),
          for (final b in _l!.bausteine.where((b) => b.sichtbar))
            Positioned(
              key: ValueKey(b.id),
              left: b.x * s,
              top: b.y * s,
              width: b.w * s,
              height: (b.art == 'linie' ? b.h.clamp(2, 40) : b.h) * s,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _waehle(b.id),
                onPanStart: (_) {
                  _zx = b.x;
                  _zy = b.y;
                  _gruppe = null;
                  _waehle(b.id);
                },
                onPanUpdate: (d) => b.gesperrt ? null : _aendere(() {
                  _zx += d.delta.dx / s;
                  _zy += d.delta.dy / s;
                  b.x = ((_zx / 4).round() * 4.0).clamp(0, seitenBreite - b.w);
                  b.y = ((_zy / 4).round() * 4.0).clamp(0, seitenHoehe - b.h);
                }, 'zug'),
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned.fill(
                      child: ClipRect(
                          child: OverflowBox(
                              alignment: Alignment.topLeft,
                              maxHeight: double.infinity,
                              child: SizedBox(
                                  width: b.w * s, height: const {'logo', 'linie', 'unterschrift'}.contains(b.art) ? b.h * s : null, child: _inhalt(b, s))))),
                  Positioned.fill(
                      child: IgnorePointer(
                          child: DecoratedBox(
                              decoration: BoxDecoration(
                                  border: Border.all(color: _wahl == b.id ? akzent : Colors.black12, width: _wahl == b.id ? 2 : 1))))),
                  if (b.gesperrt && _wahl == b.id)
                    Positioned(right: 0, bottom: 0, child: Container(color: akzent, padding: const EdgeInsets.all(4), child: const Icon(Icons.lock, size: 12, color: Colors.black))),
                  if (_wahl == b.id && !b.gesperrt)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onPanStart: (_) {
                          _zx = b.w;
                          _zy = b.h;
                          _gruppe = null;
                        },
                        onPanUpdate: (d) => _aendere(() {
                          _zx += d.delta.dx / s;
                          _zy += d.delta.dy / s;
                          b.w = ((_zx / 4).round() * 4.0).clamp(24, seitenBreite - b.x);
                          b.h = b.art == 'linie'
                              ? (_zy.roundToDouble()).clamp(1, 24)
                              : ((_zy / 4).round() * 4.0).clamp(12, seitenHoehe - b.y);
                        }, 'groesse'),
                        child: Semantics(
                            label: 'Größe ändern',
                            child: Container(
                                width: 20,
                                height: 20,
                                color: akzent,
                                child: const Icon(Icons.open_in_full, size: 12, color: Colors.black))),
                      ),
                    ),
                ]),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _farbwahl(List<int> farben, int jetzt, ValueChanged<int> setze) => Wrap(spacing: 8, children: [
        for (final f in farben)
          InkWell(
            onTap: () => _aendere(() => setze(f)),
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                  color: Color(f),
                  shape: BoxShape.circle,
                  border: Border.all(
                      width: jetzt == f ? 3 : 1,
                      color: jetzt == f ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.outline)),
            ),
          ),
      ]);

  /// Wortlaut, Schrift und Farbe des gewählten Bausteins.
  List<Widget> _einstellungen(Baustein b, bool eigen) {
    final l = _l!;
    final standard = Baustein.standardTexte[b.art];
    return [
      if (b.art == 'text' || standard != null) ...[
        const SizedBox(height: 8),
        TextFormField(
          key: ValueKey('t${b.id}$_textStand'),
          initialValue: b.art == 'text' ? b.text : b.wortlaut,
          minLines: 1,
          maxLines: 8,
          decoration: InputDecoration(
              labelText: b.art == 'positionen' ? 'Spaltenüberschriften, mit · getrennt' : 'Text'),
          onChanged: (v) => _aendere(() => b.text = v == standard ? '' : v, 'text ${b.id}'),
        ),
        if (standard != null && b.text.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
                onPressed: () => _aendere(() {
                      b.text = '';
                      _textStand++;
                    }),
                child: const Text('Standardtext wiederherstellen')),
          ),
        if (b.art != 'positionen')
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Platzhalter'),
            children: [
              Text(
                  'Die App setzt dafür die Angaben ein. Fehlt eine, fällt der Abschnitt weg.\n\n'
                  '${platzhalter(_muster, _profil, _kunde).keys.map((k) => '{$k}').join('  ')}',
                  style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 8),
            ],
          ),
      ],
      if (b.art != 'logo' && b.art != 'linie') ...[
        Row(children: [
          Text('Schrift ${b.groesse.round()}'),
          Expanded(
              child: Slider(
                  value: b.groesse, min: 6, max: 36, divisions: 30, onChangeStart: (_) => _gruppe = null, onChanged: (v) => _aendere(() => b.groesse = v, 'schrift'))),
        ]),
        if (b.art != 'positionen')
          SwitchListTile(
              contentPadding: EdgeInsets.zero, title: const Text('Fett'), value: b.fett, onChanged: (v) => _aendere(() => b.fett = v)),
      ],
      const SizedBox(height: 8),
      if (b.art != 'linie' && b.art != 'positionen')
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'links', icon: Icon(Icons.format_align_left)),
            ButtonSegment(value: 'mitte', icon: Icon(Icons.format_align_center)),
            ButtonSegment(value: 'rechts', icon: Icon(Icons.format_align_right)),
          ],
          selected: {b.ausrichtung},
          onSelectionChanged: (v) => _aendere(() => b.ausrichtung = v.first),
        ),
      if (b.art != 'logo') ...[const SizedBox(height: 12), _farbwahl(_farben, b.farbe, (f) => b.farbe = f)],
      if (b.art == 'logo') ...[const SizedBox(height: 12), LogoFeld(onGeaendert: _laden)],
      if (eigen)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.delete_outline),
            label: const Text('Löschen'),
            onPressed: () async {
              if (await confirmDelete(context, 'Baustein löschen?')) {
                _aendere(() {
                  l.bausteine.remove(b);
                  _wahl = null;
                });
              }
            },
          ),
        ),
    ];
  }

  Widget _eigenschaften() {
    final l = _l!;
    final b = l.bausteine.where((x) => x.id == _wahl).firstOrNull;
    final eigen = b != null && (b.art == 'text' || b.art == 'linie');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        IconButton(tooltip: 'Rückgängig', icon: const Icon(Icons.undo), onPressed: _zurueck.isEmpty ? null : _rueckgaengig),
        IconButton(tooltip: 'Wiederholen', icon: const Icon(Icons.redo), onPressed: _vor.isEmpty ? null : _wiederholen),
        OutlinedButton.icon(icon: const Icon(Icons.text_fields), label: const Text('Text'), onPressed: () => _neu('text')),
        OutlinedButton.icon(icon: const Icon(Icons.horizontal_rule), label: const Text('Linie'), onPressed: () => _neu('linie')),
      ]),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final x in l.bausteine)
          FilterChip(
            label: Text(x.art == 'text' ? (x.text.length > 16 ? '${x.text.substring(0, 16)}…' : x.text) : Baustein.namen[x.art]!),
            selected: x.sichtbar,
            onSelected: (v) => _aendere(() {
              x.sichtbar = v;
              _wahl = v ? x.id : null;
            }),
          ),
      ]),
      const SizedBox(height: 8),
      Wrap(spacing: 8, children: [
        TextButton.icon(
            icon: const Icon(Icons.lock_outline),
            label: const Text('Alle sperren'),
            onPressed: () => _aendere(() => l.bausteine.forEach((x) => x.gesperrt = true))),
        TextButton.icon(
            icon: const Icon(Icons.lock_open),
            label: const Text('Alle entsperren'),
            onPressed: () => _aendere(() => l.bausteine.forEach((x) => x.gesperrt = false))),
      ]),
      const Divider(height: 32),
      if (b == null) ...[
        const Text('Tippen Sie einen Baustein an, um ihn zu ziehen und anzupassen.'),
        const SizedBox(height: 12),
        const Text('Farbe der Tabellenüberschrift'),
        const SizedBox(height: 8),
        _farbwahl(_akzente, l.akzent, (f) => l.akzent = f),
        const SizedBox(height: 16),
        LogoFeld(onGeaendert: _laden),
        const SizedBox(height: 12),
        UnterschriftFeld(onGeaendert: _laden),
      ] else ...[
        Text(Baustein.namen[b.art]!, style: Theme.of(context).textTheme.titleMedium),
        SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: Icon(b.gesperrt ? Icons.lock : Icons.lock_open),
            title: const Text('Gesperrt'),
            subtitle: Text(b.gesperrt ? 'Zum Ändern entsperren.' : 'Gesperrt lässt sich nichts verrutschen.'),
            value: b.gesperrt,
            onChanged: (v) => _aendere(() => b.gesperrt = v)),
        if (b.art == 'unterschrift') ...[const SizedBox(height: 8), UnterschriftFeld(onGeaendert: _laden)],
        if (!b.gesperrt) ..._einstellungen(b, eigen),
      ],
      const SizedBox(height: 16),
      Text(
          'Eine Rechnung braucht Pflichtangaben wie Anschriften, Datum, Nummer, Leistung, Betrag und Steuerhinweis. Blenden Sie diese nicht aus.',
          style: Theme.of(context).textTheme.bodySmall),
    ]);
  }

  Future<void> _verlassen() async {
    final nav = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Änderungen verwerfen?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Weiter bearbeiten')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Verwerfen')),
        ],
      ),
    );
    if (ok == true) {
      setState(() => _geaendert = false);
      WidgetsBinding.instance.addPostFrameCallback((_) => nav.pop());
    }
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
        // in einem Textfeld gilt dessen eigenes Rückgängig
        bindings: {
          for (final mac in const [true, false]) ...{
            SingleActivator(LogicalKeyboardKey.keyZ, meta: mac, control: !mac): _rueckgaengig,
            SingleActivator(LogicalKeyboardKey.keyZ, meta: mac, control: !mac, shift: true): _wiederholen,
          },
          const SingleActivator(LogicalKeyboardKey.keyY, control: true): _wiederholen,
        },
        child: Focus(focusNode: _fokus, autofocus: true, child: PopScope(
        canPop: !_geaendert,
        onPopInvokedWithResult: (gegangen, _) {
          if (!gegangen) _verlassen();
        },
        child: Scaffold(
          appBar: AppBar(title: Text(MediaQuery.sizeOf(context).width < 500 ? 'Gestalten' : 'Rechnung gestalten'), actions: [
            IconButton(
                tooltip: 'Vorschau als PDF', icon: const Icon(Icons.picture_as_pdf_outlined), onPressed: _l == null ? null : _vorschau),
            IconButton(tooltip: 'Standardvorlage', icon: const Icon(Icons.restart_alt), onPressed: _l == null ? null : _zuruecksetzen),
            Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton(onPressed: _geaendert ? _speichere : null, child: const Text('Speichern'))),
          ]),
          body: _l == null
              ? const Center(child: CircularProgressIndicator())
              : LayoutBuilder(builder: (context, c) {
                  if (c.maxWidth >= 900) {
                    // die ganze Seite passt ins Fenster: kein Scrollen, das sich mit dem Ziehen streitet
                    final passt = (c.maxHeight - 32) * seitenBreite / seitenHoehe;
                    final breite = passt < c.maxWidth - 392 ? passt : c.maxWidth - 392;
                    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                          child: Align(
                              alignment: Alignment.topCenter, child: Padding(padding: const EdgeInsets.all(16), child: _flaeche(breite)))),
                      SizedBox(width: 360, child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: _eigenschaften())),
                    ]);
                  }
                  return Column(children: [
                    // auf dem Handy bleibt die Seite oben sichtbar, darunter die Einstellungen
                    SizedBox(
                      height: c.maxHeight * .58,
                      child: Center(
                          child: Padding(
                              padding: const EdgeInsets.all(8), child: _flaeche((c.maxHeight * .58 - 16) * seitenBreite / seitenHoehe))),
                    ),
                    const Divider(height: 1),
                    Expanded(child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: _eigenschaften())),
                  ]);
                }),
        ),
      )),
      );
}
