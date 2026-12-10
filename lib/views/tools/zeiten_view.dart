import 'dart:async';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/customer.dart';
import '../../models/project.dart';
import '../../models/zeit.dart';
import '../../services/erinnerungen.dart';
import '../../services/kundenlink.dart';
import '../../services/nachweis.dart';
import '../../services/supabase_service.dart';
import '../widgets/confirm.dart';
import '../widgets/nachweise.dart';
import '../widgets/wischbar.dart';

final _eur = NumberFormat.currency(locale: 'de_DE', symbol: '€');
final _zahl = NumberFormat('#,##0.0', 'de_DE');
final _uhr = DateFormat('HH:mm');
final _dtFmt = DateFormat('dd.MM.yyyy HH:mm');

String? _opt(TextEditingController c) {
  final t = c.text.trim();
  return t.isEmpty ? null : t;
}

String? _parseSatzText(String t) {
  final s = t.trim().replaceAll(',', '.');
  return s.isEmpty ? null : s;
}

double? _parseSatz(String t) {
  final s = _parseSatzText(t);
  return s == null ? null : double.tryParse(s);
}

String _satzText(double? v) => v == null ? '' : v.toStringAsFixed(2).replaceAll('.', ',');

/// Kunde ist Pflicht, das Projekt empfohlen; ein gewähltes Projekt bringt seinen Kunden mit.
List<Widget> _kundeProjekt(List<Customer> kunden, List<Project> projekte, String? kundeId, String? projektId,
        void Function(String? kunde, String? projekt) onChanged) =>
    [
      DropdownButtonFormField<String?>(
        key: ValueKey('kunde $kundeId'),
        initialValue: kunden.any((c) => c.id == kundeId) ? kundeId : null,
        isExpanded: true,
        decoration: InputDecoration(
            labelText: 'Kunde', helperText: kunden.isEmpty ? 'Legen Sie zuerst unter „Kunden“ einen Kunden an.' : null),
        items: [for (final c in kunden) DropdownMenuItem(value: c.id, child: Text(c.name, overflow: TextOverflow.ellipsis))],
        onChanged: (v) =>
            onChanged(v, projekte.any((p) => p.id == projektId && p.kundeId == v) ? projektId : null),
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<String?>(
        key: ValueKey('projekt $kundeId $projektId'),
        initialValue: projektId,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Projekt (empfohlen)'),
        items: [
          const DropdownMenuItem<String?>(value: null, child: Text('– kein Projekt –')),
          for (final p in projekte.where((p) => kundeId == null || p.kundeId == null || p.kundeId == kundeId || p.id == projektId))
            DropdownMenuItem<String?>(value: p.id, child: Text(p.titel, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (v) => onChanged(projekte.where((p) => p.id == v).firstOrNull?.kundeId ?? kundeId, v),
      ),
    ];

Widget _begrenzt(Widget child) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: child,
      ),
    );

String _hms(Duration d) {
  String zwei(int n) => n.toString().padLeft(2, '0');
  return '${zwei(d.inHours)}:${zwei(d.inMinutes % 60)}:${zwei(d.inSeconds % 60)}';
}

String _stunden(Duration d) => '${_zahl.format(d.inSeconds / 3600)} h';

String _tagLabel(DateTime d) {
  try {
    return DateFormat('EEEE, dd.MM.yyyy', 'de_DE').format(d);
  } catch (_) {
    return DateFormat('dd.MM.yyyy').format(d);
  }
}

Future<DateTime?> _dateTimePicker(BuildContext context, DateTime initial) async {
  final d = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(2000),
    lastDate: DateTime(2100),
  );
  if (d == null || !context.mounted) return null;
  final t = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  if (t == null) return null;
  return DateTime(d.year, d.month, d.day, t.hour, t.minute);
}

class ZeitenView extends StatefulWidget {
  const ZeitenView({super.key});

  @override
  State<ZeitenView> createState() => _ZeitenViewState();
}

class _ZeitenViewState extends State<ZeitenView> {
  List<Zeit> _zeiten = [];
  List<Project> _projekte = [];
  List<Customer> _kunden = [];
  List<Nachweis> _nachweise = [];
  bool _loading = true;
  String? _kundeId;
  String? _projektId;
  final _beschreibungCtrl = TextEditingController();
  final _satzCtrl = TextEditingController();
  Timer? _ticker;
  Set<String> _pausen = {};
  bool _satzVorbelegt = false;
  double? _standardSatz;

  @override
  void initState() {
    super.initState();
    Erinnerungen.zeitenGeaendert.addListener(_load);
    Kundenlink.neu.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    Erinnerungen.zeitenGeaendert.removeListener(_load);
    Kundenlink.neu.removeListener(_load);
    _ticker?.cancel();
    _beschreibungCtrl.dispose();
    _satzCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    unawaited(Erinnerungen.timer()); // nach Start, Stopp, Löschen und Nachtragen
    try {
      final zeiten = List<Zeit>.of(await SupabaseService.getZeiten())
        ..sort((a, b) => b.start.compareTo(a.start));
      final projekte = await SupabaseService.getProjects();
      final pausen = await SupabaseService.pausierteZeiten();
      final kunden = await SupabaseService.getCustomers();
      final nachweise = await Nachweis.alle();
      // den berechneten Stundensatz einmal vorschlagen; was Sie ändern, bleibt stehen
      final satz = ((await SupabaseService.getExtras('preise')).lastOrNull?.daten['stundensatz'] as num?)?.toDouble();
      if (!mounted) return;
      if (!_satzVorbelegt && satz != null && satz > 0 && _satzCtrl.text.isEmpty) {
        _satzCtrl.text = _satzText(satz);
        _satzVorbelegt = true;
      }
      _standardSatz = satz;
      setState(() {
        _pausen = pausen;
        _zeiten = zeiten;
        _projekte = projekte;
        _kunden = kunden;
        _nachweise = nachweise;
        _loading = false;
      });
      _syncTicker();
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      _showError(e);
    }
  }

  void _showError(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Fehler: ${e.toString().replaceFirst('Exception: ', '')}')),
    );
  }

  void _syncTicker() {
    final laeuft = _laufend != null;
    if (laeuft && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!laeuft && _ticker != null) {
      _ticker!.cancel();
      _ticker = null;
    }
  }

  Zeit? get _laufend {
    for (final z in _zeiten) {
      if (z.laeuft) return z;
    }
    return null;
  }

  /// Die angehaltene Zeit, falls gerade keine läuft.
  Zeit? get _pausiert => _laufend != null
      ? null
      : _zeiten.where((z) => !z.laeuft && _pausen.contains(z.id) && (z.abgerechnet ?? '').isEmpty).firstOrNull;

  Duration _dauerVon(Zeit z) => z.laeuft ? DateTime.now().difference(z.start) : z.dauer;

  Duration get _monatDauer {
    final now = DateTime.now();
    var sum = Duration.zero;
    for (final z in _zeiten) {
      if (z.start.year == now.year && z.start.month == now.month) {
        sum += _dauerVon(z);
      }
    }
    return sum;
  }

  Map<DateTime, List<Zeit>> get _gruppen {
    final map = <DateTime, List<Zeit>>{};
    for (final z in _zeiten.where((z) => !z.laeuft && z.id != _pausiert?.id)) {
      final tag = DateTime(z.start.year, z.start.month, z.start.day);
      map.putIfAbsent(tag, () => []).add(z);
    }
    return map;
  }

  String? _projektName(String? id) {
    for (final p in _projekte) {
      if (p.id == id) return p.titel;
    }
    return null;
  }

  /// Alte Einträge ohne Kunden gehören zum Kunden ihres Projekts.
  String? _kundeVon(Zeit z) => z.kundeId ?? _projekte.where((p) => p.id == z.projektId).firstOrNull?.kundeId;

  Customer? _kunde(String? id) => _kunden.where((c) => c.id == id).firstOrNull;

  /// Fertige Zeiten, die noch auf keinem Nachweis stehen.
  List<Zeit> _offen(String kundeId) {
    final belegt = {for (final n in _nachweise) ...n.zeitIds};
    return [
      for (final z in _zeiten)
        if (!z.laeuft && z.id != _pausiert?.id && !belegt.contains(z.id) && _kundeVon(z) == kundeId) z
    ];
  }

  Future<void> _nachweis([String? kundeId]) async {
    final moegliche = [for (final c in _kunden) if (_offen(c.id).isNotEmpty) c];
    if (kundeId == null) {
      if (moegliche.isEmpty) {
        _melde('Es gibt keine Zeiten mit Kunden, die noch auf keinem Nachweis stehen.');
        return;
      }
      kundeId = moegliche.length == 1
          ? moegliche.single.id
          : await showDialog<String>(
              context: context,
              builder: (ctx) => SimpleDialog(title: const Text('Nachweis für welchen Kunden?'), children: [
                for (final c in moegliche)
                  SimpleDialogOption(onPressed: () => Navigator.pop(ctx, c.id), child: Text(c.name)),
              ]),
            );
    }
    if (kundeId == null || !mounted) return;
    final zeiten = _offen(kundeId);
    if (zeiten.isEmpty) return;
    try {
      final ich = await eigeneUnterschrift(context);
      final tage = [for (final z in zeiten) z.start]..sort();
      final d = DateFormat('dd.MM.yyyy');
      final zeitraum = d.format(tage.first) == d.format(tage.last)
          ? d.format(tage.first)
          : '${d.format(tage.first)} bis ${d.format(tage.last)}';
      await Nachweis.aus(kundeId, 'Stundennachweis $zeitraum', zeiten, ich: ich, (z) {
        final teile = [_projektName(z.projektId), z.beschreibung?.trim()].where((t) => (t ?? '').isNotEmpty);
        return teile.isEmpty ? 'Arbeitszeit' : teile.join(': ');
      }).speichern();
      await _load();
      if (!mounted || _nachweise.isEmpty) return;
      await zeigeNachweis(context, _nachweise.first, _kunde(kundeId));
      await _load();
    } catch (e) {
      _showError(e);
    }
  }

  void _melde(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _start() async {
    if (_kundeId == null) return _melde('Bitte wählen Sie zuerst einen Kunden.');
    try {
      await SupabaseService.startZeit(
        kundeId: _kundeId,
        projektId: _projektId,
        beschreibung: _opt(_beschreibungCtrl),
        stundensatz: _parseSatz(_satzCtrl.text),
      );
      _beschreibungCtrl.clear();
      await _load();
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _tue(Future<void> Function() f) async {
    try {
      await f();
      await _load();
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _stop() async {
    final l = _laufend, p = _pausiert;
    if (l != null) {
      await _tue(() async {
        await SupabaseService.stopZeit(l.id);
        await SupabaseService.pauseAufheben(l.id);
      });
    } else if (p != null) {
      await _tue(() => SupabaseService.pauseAufheben(p.id));
    }
    final beendet = l ?? p;
    final kundeId = beendet == null ? null : _kundeVon(beendet);
    if (kundeId == null || !mounted || _offen(kundeId).isEmpty) return;
    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Zeit beendet'),
        content: Text('Möchten Sie den Stundennachweis für ${_kunde(kundeId)?.name ?? 'den Kunden'} jetzt unterschreiben lassen?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Später')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Nachweis erstellen')),
        ],
      ),
    );
    if (ja == true) await _nachweis(kundeId);
  }

  Future<void> _manuell([Zeit? z]) async {
    final ergebnis = await showDialog<Zeit>(
      context: context,
      builder: (_) => _ZeitDialog(
          item: z,
          kundeId: z == null ? _kundeId : _kundeVon(z),
          kunden: _kunden,
          projekte: _projekte,
          standardSatz: _standardSatz),
    );
    if (ergebnis == null) return;
    try {
      await SupabaseService.saveZeit(ergebnis);
      await _load();
    } catch (e) {
      _showError(e);
    }
  }

  Future<bool> _loeschen(Zeit z) async {
    try {
      await SupabaseService.deleteZeit(z.id);
      return true;
    } catch (e) {
      _showError(e);
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Zeiterfassung'), actions: [
        IconButton(
            tooltip: 'Stundennachweis erstellen',
            icon: const Icon(Icons.draw_outlined),
            onPressed: _loading ? null : _nachweis),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _manuell(),
        icon: const Icon(Icons.add),
        label: const Text('Manuell hinzufügen'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _begrenzt(
              RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  children: [
                    Card(
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        leading: const Icon(Icons.schedule),
                        title: const Text('Diesen Monat'),
                        trailing: Text(
                          _stunden(_monatDauer),
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _timerKarte(theme, scheme),
                    const SizedBox(height: 8),
                    if (_nachweise.isNotEmpty) ...[
                      Padding(
                          padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
                          child: Text('Stundennachweise', style: theme.textTheme.titleSmall)),
                      for (final n in _nachweise)
                        Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: Icon(n.fertig ? Icons.verified_outlined : Icons.draw_outlined),
                            title: Text(_kunde(n.kundeId)?.name ?? 'Gelöschter Kunde'),
                            subtitle: Text(
                                '${n.titel.replaceFirst('Stundennachweis ', '')} · ${n.fertig ? 'Unterschrieben' : 'Unterschrift offen'}'),
                            trailing: Text(Nachweis.stunden(n.dauer)),
                            onTap: () async {
                              await zeigeNachweis(context, n, _kunde(n.kundeId));
                              await _load();
                            },
                          ),
                        ),
                    ],
                    ..._listenWidgets(theme, scheme),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _timerKarte(ThemeData theme, ColorScheme scheme) {
    final laufend = _laufend ?? _pausiert;
    if (laufend != null) {
      final pause = !laufend.laeuft;
      final projekt = _projektName(laufend.projektId);
      final kunde = _kunde(_kundeVon(laufend))?.name;
      final b = laufend.beschreibung?.trim();
      final info = [
        if (kunde != null) kunde,
        if (projekt != null) projekt,
        if (b != null && b.isNotEmpty) b,
      ].join(' · ');
      return Card(
        margin: EdgeInsets.zero,
        color: scheme.primaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                pause ? 'Pausiert' : 'Timer läuft seit ${_uhr.format(laufend.start)}',
                style: theme.textTheme.labelLarge,
              ),
              if (info.isNotEmpty) Text(info, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _hms(_dauerVon(laufend)),
                  style: theme.textTheme.displayLarge?.copyWith(
                    fontSize: 64,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: pause
                      ? FilledButton.icon(
                          onPressed: () => _tue(() => SupabaseService.fortsetzenZeit(laufend)),
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Fortsetzen'),
                        )
                      : FilledButton.icon(
                          onPressed: () => _tue(() => SupabaseService.pauseZeit(laufend.id)),
                          icon: const Icon(Icons.pause),
                          label: const Text('Pause'),
                        ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _stop,
                    icon: const Icon(Icons.stop),
                    label: const Text('Stopp'),
                  ),
                ),
              ]),
            ],
          ),
        ),
      );
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Timer', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            ..._kundeProjekt(_kunden, _projekte, _kundeId, _projektId, (k, p) => setState(() {
                  _kundeId = k;
                  _projektId = p;
                })),
            const SizedBox(height: 12),
            TextField(
              controller: _beschreibungCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Beschreibung'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _satzCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Stundensatz (optional)',
                suffixText: '€/h',
                helperText: _satzVorbelegt ? 'Vorgeschlagen aus Ihrer Berechnung im „Rechner“. Sie können ihn ändern.' : null,
                helperMaxLines: 2,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _start,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Start'),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _listenWidgets(ThemeData theme, ColorScheme scheme) {
    final gruppen = _gruppen;
    if (gruppen.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.all(24),
          child: Text('Noch keine Zeiten erfasst.', textAlign: TextAlign.center),
        ),
      ];
    }
    final widgets = <Widget>[];
    gruppen.forEach((tag, liste) {
      final dauer = liste.fold<Duration>(Duration.zero, (s, z) => s + z.dauer);
      final betrag = liste.fold<double>(0, (s, z) => s + z.betrag);
      widgets.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(_tagLabel(tag), style: theme.textTheme.titleSmall),
              ),
              Text(
                '${_stunden(dauer)} · ${_eur.format(betrag)}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      );
      for (final z in liste) {
        widgets.add(_eintrag(z, scheme));
      }
    });
    return widgets;
  }

  Future<void> _fragUndLoesche(Zeit z) async {
    if (!await confirmDelete(context, 'Zeiteintrag löschen?')) return;
    if (await _loeschen(z) && mounted) setState(() => _zeiten.removeWhere((x) => x.id == z.id));
  }

  Widget _eintrag(Zeit z, ColorScheme scheme) {
    final b = z.beschreibung?.trim();
    final projekt = _projektName(z.projektId);
    final hatBeschreibung = b != null && b.isNotEmpty;
    final titel = hatBeschreibung ? b : (projekt ?? 'Ohne Beschreibung');
    final untertitel = [
      _kunde(_kundeVon(z))?.name ?? 'Kunde fehlt',
      if (projekt != null && hatBeschreibung) projekt,
      '${_uhr.format(z.start)} – ${_uhr.format(z.ende ?? z.start)}',
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wischbar(
        key: ValueKey(z.id),
        aktionen: [WischAktion('Bearbeiten', Icons.edit_outlined, () => _manuell(z)), WischAktion.loeschen(() => _fragUndLoesche(z))],
        child: Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            onTap: () => _manuell(z),
            title: Text(titel, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(untertitel, maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(_hms(z.dauer)),
                    if (z.stundensatz != null)
                      Text(_eur.format(z.betrag),
                          style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
                PopupMenuButton<String>(
                  tooltip: 'Mehr',
                  onSelected: (v) async {
                    if (v == 'edit') _manuell(z);
                    if (v == 'del') _fragUndLoesche(z);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Bearbeiten')),
                    PopupMenuItem(value: 'del', child: Text('Löschen')),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ZeitDialog extends StatefulWidget {
  const _ZeitDialog({this.item, this.kundeId, required this.kunden, required this.projekte, this.standardSatz});

  final String? kundeId;
  final List<Customer> kunden;

  final double? standardSatz;

  final Zeit? item;
  final List<Project> projekte;

  @override
  State<_ZeitDialog> createState() => _ZeitDialogState();
}

class _ZeitDialogState extends State<_ZeitDialog> {
  late final _beschreibung = TextEditingController(text: widget.item?.beschreibung ?? '');
  late final _satz = TextEditingController(text: _satzText(widget.item == null ? widget.standardSatz : widget.item!.stundensatz));
  late DateTime _start = widget.item?.start ?? DateTime.now().subtract(const Duration(hours: 1));
  late DateTime _ende = widget.item?.ende ?? DateTime.now();
  late String? _projektId = widget.projekte.any((p) => p.id == widget.item?.projektId)
      ? widget.item?.projektId
      : null;
  late String? _kundeId = widget.kundeId;
  String? _fehler;

  @override
  void dispose() {
    _beschreibung.dispose();
    _satz.dispose();
    super.dispose();
  }

  void _speichern() {
    if (!_ende.isAfter(_start)) {
      setState(() => _fehler = 'Das Ende muss nach dem Start liegen.');
      return;
    }
    if (!widget.kunden.any((c) => c.id == _kundeId)) {
      setState(() => _fehler = 'Bitte wählen Sie einen Kunden.');
      return;
    }
    final base = widget.item;
    Navigator.pop(
      context,
      Zeit(
        id: base?.id ?? '',
        userId: base?.userId ?? SupabaseService.currentUser?.id ?? '',
        kundeId: _kundeId,
        projektId: _projektId,
        abgerechnet: base?.abgerechnet,
        beschreibung: _opt(_beschreibung),
        start: _start,
        ende: _ende,
        stundensatz: _parseSatz(_satz.text),
        createdAt: base?.createdAt ?? DateTime.now(),
      ),
    );
  }

  Widget _feld(String label, DateTime wert, ValueChanged<DateTime> onChanged) {
    return InkWell(
      onTap: () async {
        final d = await _dateTimePicker(context, wert);
        if (d != null) onChanged(d);
      },
      child: InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: Text(_dtFmt.format(wert)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(widget.item == null ? 'Zeit hinzufügen' : 'Zeit bearbeiten'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ..._kundeProjekt(widget.kunden, widget.projekte, _kundeId, _projektId, (k, p) => setState(() {
                  _kundeId = k;
                  _projektId = p;
                })),
            const SizedBox(height: 12),
            TextField(
              controller: _beschreibung,
              decoration: const InputDecoration(labelText: 'Beschreibung'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _satz,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Stundensatz (optional)',
                suffixText: '€/h',
              ),
            ),
            const SizedBox(height: 12),
            _feld('Start', _start, (d) => setState(() => _start = d)),
            const SizedBox(height: 12),
            _feld('Ende', _ende, (d) => setState(() => _ende = d)),
            if (_fehler != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_fehler!, style: TextStyle(color: scheme.error)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          onPressed: _speichern,
          child: const Text('Speichern'),
        ),
      ],
    );
  }
}
