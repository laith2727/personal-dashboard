import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/calendar.dart';
import '../../models/customer.dart';
import '../../models/dokument.dart';
import '../../models/equipment.dart';
import '../../models/profil.dart';
import '../../models/project.dart';
import '../../models/vertrag.dart';
import '../../models/zeit.dart';
import '../../services/abrechnung.dart';
import '../../services/supabase_service.dart';
import '../tools/calendar_edit_view.dart';
import '../tools/dokumente_view.dart';

/// Alles, was an einem Projekt hängt: Termine, Zeiten, Angebote und Rechnungen, Verträge.
class ProjektBezug extends StatefulWidget {
  const ProjektBezug(
      {super.key,
      required this.projekt,
      required this.onPackliste,
      required this.onGeaendert});

  final Project projekt;
  final ValueChanged<List<String>> onPackliste;
  final VoidCallback onGeaendert;

  @override
  State<ProjektBezug> createState() => _ProjektBezugState();
}

class _ProjektBezugState extends State<ProjektBezug> {
  static final _geld = NumberFormat.currency(locale: 'de_DE', symbol: '€');
  static final _tag = DateFormat('dd.MM.yyyy');

  List<CalendarItem> _termine = [];
  List<Zeit> _zeiten = [];
  List<Dokument> _dokumente = [];
  List<Vertrag> _vertraege = [];
  List<Customer> _kunden = [];
  List<Project> _projekte = [];
  List<Equipment> _equipment = [];
  Profil _profil = Profil();
  bool _arbeitet = false;

  String get _id => widget.projekt.id;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  void _melde(String t) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _laden() async {
    try {
      final r = await Future.wait([
        SupabaseService.getCalendarItems(),
        SupabaseService.getZeiten(),
        SupabaseService.getDokumente(),
        SupabaseService.getVertraege(),
        SupabaseService.getCustomers(),
        SupabaseService.getProjects(),
        SupabaseService.getEquipment(),
        SupabaseService.getProfil(),
      ]);
      if (!mounted) return;
      setState(() {
        _termine = (r[0] as List<CalendarItem>)
            .where((x) => x.projektId == _id)
            .toList();
        _zeiten =
            (r[1] as List<Zeit>).where((x) => x.projektId == _id).toList();
        _dokumente =
            (r[2] as List<Dokument>).where((x) => x.projektId == _id).toList();
        _vertraege =
            (r[3] as List<Vertrag>).where((x) => x.projektId == _id).toList();
        _kunden = r[4] as List<Customer>;
        _projekte = r[5] as List<Project>;
        _equipment = r[6] as List<Equipment>;
        _profil = r[7] as Profil;
      });
      widget.onGeaendert();
    } catch (e) {
      _melde('Laden fehlgeschlagen: $e');
    }
  }

  Future<void> _seite(Widget w) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    await _laden();
  }

  Future<void> _gehe(String route) async {
    await Navigator.pushNamed(context, route);
    await _laden();
  }

  Widget _dokumentSeite(String typ, [Dokument? d]) => DokumentEditView(
      dokument: d,
      typ: typ,
      customers: _kunden,
      projects: _projekte,
      profil: _profil,
      vorProjekt: _id,
      vorKunde: widget.projekt.kundeId);

  Future<void> _zeitNachtragen() async {
    final stunden = TextEditingController();
    final was = TextEditingController();
    final letzter =
        _zeiten.where((z) => z.stundensatz != null).firstOrNull?.stundensatz;
    final satz = TextEditingController(
        text: letzter == null ? '' : '$letzter'.replaceAll('.', ','));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Zeit nachtragen'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: stunden,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Stunden (heute)')),
          const SizedBox(height: 12),
          TextField(
              controller: was,
              decoration: const InputDecoration(labelText: 'Tätigkeit')),
          const SizedBox(height: 12),
          TextField(
              controller: satz,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Stundensatz (€)')),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Speichern')),
        ],
      ),
    );
    if (ok != true) return;
    final h = double.tryParse(stunden.text.trim().replaceAll(',', '.'));
    if (h == null || h <= 0 || h > 24)
      return _melde('Bitte Stunden zwischen 0 und 24 eingeben.');
    final ende = DateTime.now();
    try {
      await SupabaseService.saveZeit(Zeit(
        projektId: _id,
        beschreibung: was.text.trim().isEmpty ? null : was.text.trim(),
        start: ende.subtract(Duration(minutes: (h * 60).round())),
        ende: ende,
        stundensatz: double.tryParse(satz.text.trim().replaceAll(',', '.')),
      ));
      await _laden();
    } catch (e) {
      _melde('Speichern fehlgeschlagen: $e');
    }
  }

  Future<void> _abrechnen() async {
    if (_arbeitet) return;
    final offen = abrechenbar(_zeiten);
    final positionen = positionenAusZeiten(_zeiten);
    if (positionen.isEmpty)
      return _melde('Keine offenen Zeiten mit Stundensatz.');
    setState(() => _arbeitet = true);
    try {
      final nr = await SupabaseService.nextDokumentNummer(
          'rechnung', _profil.rechnungsPrefix);
      await SupabaseService.saveDokument(Dokument(
        typ: 'rechnung',
        nummer: nr,
        kundeId: widget.projekt.kundeId,
        projektId: _id,
        datum: DateTime.now(),
        faelligAm: DateTime.now().add(const Duration(days: 14)),
        positionen: positionen,
        ustSatz: _profil.kleinunternehmer ? 0 : 19,
      ));
      for (final z in offen) {
        await SupabaseService.saveZeit(z.copyWith(abgerechnet: nr));
      }
      _melde('Rechnung $nr als Entwurf angelegt.');
      await _laden();
    } catch (e) {
      _melde('Abrechnen fehlgeschlagen: $e');
    } finally {
      if (mounted) setState(() => _arbeitet = false);
    }
  }

  Future<void> _packliste() async {
    if (_equipment.isEmpty)
      return _melde('Legen Sie zuerst Geräte unter „Equipment“ an.');
    final wahl = <String>{};
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Packliste'),
          content: SizedBox(
            width: 360,
            child: ListView(shrinkWrap: true, children: [
              for (final e in _equipment.where((e) => e.status != 'verkauft'))
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(e.name),
                  subtitle: e.status == 'verfuegbar'
                      ? null
                      : Text(Equipment.statusLabels[e.status] ?? e.status),
                  value: wahl.contains(e.name),
                  onChanged: (v) => setD(
                      () => v == true ? wahl.add(e.name) : wahl.remove(e.name)),
                ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Abbrechen')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Zur Checkliste')),
          ],
        ),
      ),
    );
    if (ok == true && wahl.isNotEmpty)
      widget.onPackliste([for (final n in wahl) 'Einpacken: $n']);
  }

  Widget _gruppe(
      String titel, List<Widget> aktionen, List<Widget> zeilen, String leer) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text(titel, style: theme.textTheme.titleMedium),
                Wrap(spacing: 4, children: aktionen)
              ]),
          if (zeilen.isEmpty)
            Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(leer,
                    style:
                        TextStyle(color: theme.colorScheme.onSurfaceVariant)))
          else
            ...zeilen,
        ]),
      ),
    );
  }

  Widget _zeile(String titel, String info, {VoidCallback? onTap}) => ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(titel),
      trailing: Text(info),
      onTap: onTap);

  @override
  Widget build(BuildContext context) {
    final offen = abrechenbar(_zeiten);
    final summe = offen.fold<double>(0, (s, z) => s + z.betrag);
    return Column(children: [
      _gruppe(
        'Termine',
        [
          TextButton(
              onPressed: () => _seite(CalendarEditView(
                  customers: _kunden,
                  projects: _projekte,
                  vorProjekt: _id,
                  vorKunde: widget.projekt.kundeId)),
              child: const Text('Neuer Termin'))
        ],
        [
          for (final t in _termine.reversed.take(6))
            _zeile(t.titel, _tag.format(t.datumZeit),
                onTap: () => _gehe('/calendar'))
        ],
        'Noch kein Termin.',
      ),
      _gruppe(
        'Zeiten',
        [
          TextButton(
              onPressed: _zeitNachtragen, child: const Text('Nachtragen')),
          if (offen.isNotEmpty)
            FilledButton.tonal(
                onPressed: _arbeitet ? null : _abrechnen,
                child: Text('${_geld.format(summe)} abrechnen')),
        ],
        [
          for (final z in _zeiten.take(6))
            _zeile(
                '${z.beschreibung ?? 'Arbeitszeit'}${(z.abgerechnet ?? '').isEmpty ? '' : ' (in ${z.abgerechnet})'}',
                '${(z.dauer.inMinutes / 60).toStringAsFixed(1).replaceAll('.', ',')} h',
                onTap: () => _gehe('/zeiten'))
        ],
        'Noch keine Zeiten.',
      ),
      _gruppe(
        'Angebote und Rechnungen',
        [
          TextButton(
              onPressed: () => _seite(_dokumentSeite('angebot')),
              child: const Text('Angebot')),
          TextButton(
              onPressed: () => _seite(_dokumentSeite('rechnung')),
              child: const Text('Rechnung')),
        ],
        [
          for (final d in _dokumente)
            _zeile(
                '${d.nummer}, ${Dokument.statusLabels[d.status] ?? d.status}',
                _geld.format(_profil.kleinunternehmer ? d.netto : d.brutto),
                onTap: () => _seite(_dokumentSeite(d.typ, d)))
        ],
        'Noch nichts erstellt.',
      ),
      _gruppe(
        'Verträge',
        [
          TextButton(
              onPressed: () => _gehe('/vertraege'), child: const Text('Öffnen'))
        ],
        [
          for (final v in _vertraege)
            _zeile(v.titel, Vertrag.statusLabels[v.status] ?? v.status,
                onTap: () => _gehe('/vertraege'))
        ],
        'Kein Vertrag zu diesem Projekt.',
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
            icon: const Icon(Icons.backpack_outlined),
            label: const Text('Packliste aus Equipment'),
            onPressed: _packliste),
      ),
    ]);
  }
}
