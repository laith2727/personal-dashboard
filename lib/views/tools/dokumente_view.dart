import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../widgets/leer.dart';
import '../../models/customer.dart';
import '../../models/dokument.dart';
import '../../models/finanz.dart';
import '../../models/profil.dart';
import '../../models/project.dart';
import '../../models/extra.dart';
import '../../services/erechnung.dart';
import '../../services/file_export.dart';
import '../../services/pdf_helper.dart';
import '../../services/unterschriften.dart';
import '../widgets/signature_dialog.dart';
import '../widgets/link_dialog.dart';
import '../../services/kundenlink.dart';
import 'package:printing/printing.dart';
import '../../services/serien.dart';
import '../widgets/confirm.dart';
import '../widgets/preisrechner.dart';
import '../../services/plan.dart';
import '../../services/supabase_service.dart';
import '../../services/vorgaben.dart';
import '../widgets/wischbar.dart';

final _money = NumberFormat.currency(locale: 'de_DE', symbol: '€');
final _date = DateFormat('dd.MM.yyyy');

class DokumenteView extends StatefulWidget {
  const DokumenteView({super.key});

  @override
  State<DokumenteView> createState() => _DokumenteViewState();
}

class _DokumenteViewState extends State<DokumenteView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  List<Dokument> _docs = [];
  List<Customer> _customers = [];
  List<Project> _projects = [];
  Profil _profil = Profil(userId: '');
  List<Extra> _serien = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabs.addListener(() => setState(() {}));
    _load();
    Kundenlink.neu.addListener(_load);
    Kundenlink.abholen();
  }

  @override
  void dispose() {
    Kundenlink.neu.removeListener(_load);
    _tabs.dispose();
    super.dispose();
  }

  void _msg(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        SupabaseService.getDokumente(),
        SupabaseService.getCustomers(),
        SupabaseService.getProjects(),
        SupabaseService.getProfil(),
        SupabaseService.getExtras('serie'),
        SupabaseService.getExtras('doksignatur'),
      ]);
      if (!mounted) return;
      setState(() {
        _docs = r[0] as List<Dokument>;
        _customers = r[1] as List<Customer>;
        _projects = r[2] as List<Project>;
        _profil = r[3] as Profil;
        _serien = r[4] as List<Extra>;
        _signaturen = {for (final e in r[5] as List<Extra>) e.bezug ?? '': e};
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      _msg('Fehler: $e');
    }
  }

  String get _typ => _tabs.index == 0 ? 'angebot' : 'rechnung';

  Customer? _kunde(String? id) {
    for (final c in _customers) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<void> _open([Dokument? d, String? typ]) async {
    if (d == null) {
      final monat = _docs
          .where((x) =>
              x.datum.year == DateTime.now().year &&
              x.datum.month == DateTime.now().month)
          .length;
      if (!Plan.erlaubt(_profil, 'dokumente_pro_monat', monat)) {
        _msg(Plan.hinweis('dokumente_pro_monat'));
        return;
      }
    }
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => DokumentEditView(
          dokument: d,
          typ: typ ?? _typ,
          customers: _customers,
          projects: _projects,
          profil: _profil,
        ),
      ),
    );
    if (changed == true) _load();
  }

  Future<void> _rechner() async {
    final positionen = await preisrechner(context);
    if (positionen == null) return;
    try {
      final nr = await SupabaseService.nextDokumentNummer('angebot', _profil.rechnungsPrefix);
      await SupabaseService.saveDokument(Dokument(
        typ: 'angebot',
        nummer: nr,
        datum: DateTime.now(),
        faelligAm: DateTime.now().add(Duration(days: Vorgaben.aktuell.angebotGueltig)),
        positionen: positionen,
        ustSatz: _profil.kleinunternehmer ? 0 : Vorgaben.aktuell.ustSatz,
      ));
      await _load();
      _tabs.animateTo(0);
      final neu = _docs.where((d) => d.nummer == nr).firstOrNull;
      if (neu != null && mounted) await _open(neu, 'angebot');
    } catch (e) {
      _msg('Fehler: $e');
    }
  }

  Future<void> _toInvoice(Dokument a) async {
    try {
      final nr = await SupabaseService.nextDokumentNummer(
          'rechnung', _profil.rechnungsPrefix);
      await SupabaseService.saveDokument(Dokument(
        typ: 'rechnung',
        nummer: nr,
        kundeId: a.kundeId,
        projektId: a.projektId,
        datum: DateTime.now(),
        faelligAm: DateTime.now().add(Duration(days: Vorgaben.aktuell.zahlungsziel)),
        positionen: a.positionen,
        ustSatz: a.ustSatz,
        notizen: a.notizen,
      ));
      await SupabaseService.saveDokument(a.copyWith(status: 'angenommen'));
      _msg('Rechnung $nr erstellt');
      _tabs.animateTo(1);
      _load();
    } catch (e) {
      _msg('Fehler: $e');
    }
  }

  Future<void> _paid(Dokument r) async {
    try {
      await SupabaseService.saveDokument(r.copyWith(status: 'bezahlt'));
      await SupabaseService.saveFinanz(FinanzEintrag(
        typ: 'einnahme',
        betrag: _profil.kleinunternehmer ? r.netto : r.brutto,
        kategorie: 'Auftrag',
        beschreibung: 'Rechnung ${r.nummer}',
        datum: DateTime.now(),
        projektId: r.projektId,
        kundeId: r.kundeId,
      ));
      _msg('Als bezahlt markiert und als Einnahme gebucht');
      _load();
    } catch (e) {
      _msg('Fehler: $e');
    }
  }

  /// Unterschriften der Kunden je Dokument.
  Map<String, Extra> _signaturen = {};

  Future<void> _unterschreiben(Dokument d) async {
    final betrag = _money.format(_profil.kleinunternehmer ? d.netto : d.brutto);
    final b64 = await showSignatureDialog(context,
        '${d.typ == 'rechnung' ? 'Rechnung' : 'Angebot'} ${d.nummer} über $betrag · ${_kunde(d.kundeId)?.name ?? 'Kunde'}');
    if (b64 == null) return;
    try {
      await Unterschriften.speichereKunde(d, b64);
      await _load();
      await _pdf(d); // gleich zum Weitergeben
    } catch (e) {
      _msg('Fehler: $e');
    }
  }

  Future<void> _unterschriftEntfernen(Dokument d) async {
    if (!await confirmDelete(context, 'Unterschrift des Kunden entfernen?')) return;
    try {
      await Unterschriften.speichereKunde(d, null);
      await _load();
    } catch (e) {
      _msg('Fehler: $e');
    }
  }

  String _signaturText(Dokument d) {
    final e = _signaturen[d.id];
    if (e == null) return '';
    return Unterschriften.gueltig(e, d) ? ' · unterschrieben' : ' · Unterschrift veraltet';
  }

  /// Das fertige Dokument mit beiden Unterschriften, mit Drucken und Weitergeben.
  Future<void> _ansehen(Dokument d) => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: AppBar(title: Text(d.nummer)),
            body: PdfPreview(
              build: (_) => PdfHelper.build(d, _profil, _kunde(d.kundeId)),
              pdfFileName: '${d.nummer}.pdf',
              canChangeOrientation: false,
              canChangePageFormat: false,
              canDebug: false,
            ),
          ),
        ),
      );

  Future<void> _unterschriftLink(Dokument d) async {
    try {
      // ohne eigene Unterschrift fehlt dem fertigen Dokument eine; Abbrechen sendet trotzdem
      if (await Unterschriften.meine() == null && mounted) {
        final b64 = await showSignatureDialog(context, 'Zuerst Ihre eigene Unterschrift');
        if (b64 != null) await Unterschriften.speichereMeine(b64);
      }
      _msg('Der Link wird erstellt');
      final k = _kunde(d.kundeId);
      final link = await Kundenlink.rechnung(d, _profil, k);
      if (!mounted) return;
      await zeigeKundenlink(context,
          link: link,
          betreff: '${d.typ == 'rechnung' ? 'Rechnung' : 'Angebot'} ${d.nummer} zum Unterschreiben',
          an: k?.email ?? '',
          telefon: k?.telefon ?? '',
          zurueck: () => Kundenlink.zurueckziehen('rechnung', d.id));
    } catch (e) {
      _msg('Fehler: ${e.toString().replaceFirst('Exception: ', '')}');
    }
  }

  Future<void> _pdf(Dokument d) async {
    try {
      await PdfHelper.share(d, _profil, _kunde(d.kundeId));
    } catch (e) {
      _msg('PDF-Fehler: $e');
    }
  }

  Future<void> _eRechnung(Dokument d) async {
    final k = _kunde(d.kundeId);
    final fehlt = ERechnung.fehlend(d, _profil, k);
    if (fehlt.isNotEmpty) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Für die E-Rechnung fehlt noch'),
          content: Text(fehlt.map((f) => '• $f').join('\n')),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Schließen'))],
        ),
      );
      return;
    }
    try {
      if (await FileExport.text('${d.nummer}.xml', ERechnung.xml(d, _profil, k!))) _msg('XRechnung gespeichert. Prüfen Sie die erste Datei vor dem Versand.');
    } catch (e) {
      _msg('Fehler: $e');
    }
  }

  Future<void> _mahnen(Dokument d) async {
    final stufe = (d.mahnstufe + 1).clamp(1, 3);
    final frist = DateTime.now().add(const Duration(days: 7));
    try {
      await PdfHelper.shareMahnung(d, _profil, _kunde(d.kundeId), stufe, frist);
      await SupabaseService.saveDokument(d.copyWith(mahnstufe: stufe));
      _msg('${PdfHelper.mahnTitel[stufe - 1]} erstellt');
      _load();
    } catch (e) {
      _msg('Fehler: $e');
    }
  }

  Future<void> _wiederholen(Dokument d) async {
    final monate = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Rechnung wiederholen'),
        children: [for (final e in intervallLabels.entries) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, e.key), child: Text(e.value))],
      ),
    );
    if (monate == null) return;
    try {
      await Serien.anlegen(d, monate);
      _msg('Wiederholung angelegt. Zum Termin erscheint sie hier als Vorschlag.');
      _load();
    } catch (e) {
      _msg('Fehler: $e');
    }
  }

  List<Widget> _serienKarten() => [
        for (final s in _serien)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: const Icon(Icons.repeat),
              title: Text('Wiederholung ${intervallLabels[s.zahl('monate').toInt()] ?? ''}: ${(s.daten['vorlage'] as Map?)?['nummer'] ?? ''}'),
              subtitle: Text('${_kunde((s.daten['vorlage'] as Map?)?['kunde_id'] as String?)?.name ?? 'Ohne Kunde'} · nächste am ${_date.format(serienTermin(s))}'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (serieFaellig(s, DateTime.now()))
                  FilledButton.tonal(
                    onPressed: _erzeugt
                        ? null
                        : () async {
                            setState(() => _erzeugt = true);
                            try {
                              _msg('Entwurf ${await Serien.erzeugen(s, _profil.rechnungsPrefix)} angelegt');
                              await _load();
                            } catch (e) {
                              _msg('Fehler: $e');
                            } finally {
                              if (mounted) setState(() => _erzeugt = false);
                            }
                          },
                    child: const Text('Anlegen'),
                  ),
                IconButton(
                  tooltip: 'Wiederholung löschen',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (!await confirmDelete(context, 'Wiederholung löschen?', hint: 'Bereits angelegte Rechnungen bleiben.')) return;
                    await SupabaseService.deleteExtra(s.id);
                    await _load();
                  },
                ),
              ]),
            ),
          ),
      ];

  bool _erzeugt = false;

  Future<void> _setzeStatus(Dokument d, String status, String meldung) async {
    try {
      await SupabaseService.saveDokument(d.copyWith(status: status));
      if (status == 'storniert') await SupabaseService.zeitenFreigeben(d.nummer);
      _msg(meldung);
      await _load();
    } catch (e) {
      _msg('Fehler: $e');
    }
  }

  Future<void> _delete(Dokument d) async {
    final verschickt = d.typ == 'rechnung' && d.status != 'entwurf' && d.status != 'storniert';
    final wahl = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${d.nummer} löschen?'),
        content: verschickt
            ? const Text('Diese Rechnung wurde schon verschickt oder bezahlt. In der Buchhaltung wird sie storniert und nicht gelöscht. '
                'Eine bereits gebuchte Einnahme korrigieren Sie in den Finanzen.')
            : const Text('Sie finden den Eintrag 30 Tage lang im Papierkorb. Die Nummer wird nicht neu vergeben.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
          if (verschickt) TextButton(onPressed: () => Navigator.pop(ctx, 'loeschen'), child: const Text('Trotzdem löschen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, verschickt ? 'storno' : 'loeschen'), child: Text(verschickt ? 'Stornieren' : 'Löschen')),
        ],
      ),
    );
    if (wahl == null) return;
    if (wahl == 'storno') return _setzeStatus(d, 'storniert', 'Rechnung ${d.nummer} storniert');
    try {
      await SupabaseService.deleteDokument(d.id);
      _load();
    } catch (e) {
      _msg('Fehler: $e');
    }
  }

  String _status = 'alle';

  bool _ueberfaellig(Dokument d) {
    final heute = DateTime.now();
    return d.offen &&
        d.faelligAm != null &&
        d.faelligAm!.isBefore(DateTime(heute.year, heute.month, heute.day));
  }

  Widget _summe(String name, double wert, {Color? farbe}) {
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(name, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
      const SizedBox(height: 4),
      Text(_money.format(wert),
          style: theme.textTheme.titleLarge?.copyWith(color: farbe, fontWeight: FontWeight.w500)),
    ]);
  }

  Widget _list(String typ) {
    final alle = _docs.where((d) => d.typ == typ).toList()..sort((a, b) => b.datum.compareTo(a.datum));
    if (alle.isEmpty && !(typ == 'rechnung' && _serien.isNotEmpty)) {
      final angebot = typ == 'angebot';
      return LeerZustand(
        icon: Icons.receipt_long_outlined,
        titel: angebot ? 'Noch keine Angebote' : 'Noch keine Rechnungen',
        text: angebot
            ? 'Erstellen Sie ein Angebot als PDF und machen Sie daraus später eine Rechnung.'
            : 'Schreiben Sie Ihre erste Rechnung. Anschrift und Bankverbindung kommen aus den Einstellungen.',
        aktion: angebot ? 'Angebot erstellen' : 'Rechnung schreiben',
        onAktion: () => _open(null, typ),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    double summe(Iterable<Dokument> l) => l.fold(0, (s, d) => s + d.brutto);
    final jahr = DateTime.now().year;
    final vorhanden = alle.map((d) => d.status).toSet();
    final filter = vorhanden.contains(_status) ? _status : 'alle';
    final items = filter == 'alle' ? alle : alle.where((d) => d.status == filter).toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          if (typ == 'rechnung') ...[
            ..._serienKarten(),
            Wrap(spacing: 40, runSpacing: 16, children: [
              _summe('Offen', summe(alle.where((d) => d.offen))),
              _summe('Entwürfe', summe(alle.where((d) => d.status == 'entwurf'))),
              _summe('Überfällig', summe(alle.where(_ueberfaellig)),
                  farbe: alle.any(_ueberfaellig) ? scheme.error : null),
              _summe('Bezahlt $jahr', summe(alle.where((d) => d.status == 'bezahlt' && d.datum.year == jahr))),
            ]),
            const SizedBox(height: 16),
          ],
          Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(label: const Text('Alle'), selected: filter == 'alle', onSelected: (_) => setState(() => _status = 'alle')),
            for (final e in Dokument.statusLabels.entries)
              if (vorhanden.contains(e.key))
                ChoiceChip(label: Text(e.value), selected: filter == e.key, onSelected: (_) => setState(() => _status = e.key)),
          ]),
          const SizedBox(height: 8),
          for (final d in items) ...[
            Wischbar(key: ValueKey(d.id), aktionen: [WischAktion('PDF', Icons.picture_as_pdf_outlined, () => _pdf(d)), WischAktion('Bearbeiten', Icons.edit_outlined, () => _open(d)), WischAktion.loeschen(() => _delete(d))], child: ListTile(
              onTap: () => _open(d),
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: Text(_kunde(d.kundeId)?.name ?? 'Ohne Kunde'),
              subtitle: Text.rich(TextSpan(children: [
                TextSpan(text: '${d.nummer} · ${_date.format(d.datum)} · '),
                TextSpan(
                  text: _ueberfaellig(d) ? 'Überfällig' : Dokument.statusLabels[d.status] ?? d.status,
                  style: TextStyle(
                      color: _ueberfaellig(d)
                          ? scheme.error
                          : d.status == 'bezahlt' || d.status == 'angenommen'
                              ? const Color(0xFF4CC38A)
                              : null),
                ),
                TextSpan(text: _signaturText(d)),
              ])),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(_money.format(d.brutto), style: Theme.of(context).textTheme.bodyLarge),
                PopupMenuButton<String>(
                  tooltip: 'Aktionen',
                  onSelected: (v) {
                    if (v == 'pdf') _pdf(d);
                    if (v == 'sign') _unterschreiben(d);
                    if (v == 'ansehen') _ansehen(d);
                    if (v == 'link') _unterschriftLink(d);
                    if (v == 'unsign') _unterschriftEntfernen(d);
                    if (v == 'xml') _eRechnung(d);
                    if (v == 'mahnen') _mahnen(d);
                    if (v == 'serie') _wiederholen(d);
                    if (v == 'edit') _open(d);
                    if (v == 'invoice') _toInvoice(d);
                    if (v == 'paid') _paid(d);
                    if (v == 'del') _delete(d);
                    if (v == 'gesendet') _setzeStatus(d, 'gesendet', 'Als gesendet markiert');
                    if (v == 'storno') _setzeStatus(d, 'storniert', 'Rechnung ${d.nummer} storniert');
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'pdf', child: Text('PDF exportieren')),
                    const PopupMenuItem(value: 'ansehen', child: Text('Ansehen und drucken')),
                    if (d.status != 'storniert') const PopupMenuItem(value: 'sign', child: Text('Kunde unterschreibt')),
                    if (d.status != 'storniert' && Kundenlink.moeglich)
                      const PopupMenuItem(value: 'link', child: Text('Per Link unterschreiben lassen')),
                    if (_signaturen.containsKey(d.id)) const PopupMenuItem(value: 'unsign', child: Text('Unterschrift des Kunden entfernen')),
                    if (d.typ == 'rechnung') const PopupMenuItem(value: 'xml', child: Text('E-Rechnung (XRechnung)')),
                    if (_ueberfaellig(d)) PopupMenuItem(value: 'mahnen', child: Text('${PdfHelper.mahnTitel[d.mahnstufe.clamp(0, 2)]} als PDF')),
                    if (d.typ == 'rechnung') const PopupMenuItem(value: 'serie', child: Text('Wiederholen …')),
                    const PopupMenuItem(value: 'edit', child: Text('Bearbeiten')),
                    if (d.typ == 'angebot') const PopupMenuItem(value: 'invoice', child: Text('In Rechnung umwandeln')),
                    if (d.typ == 'rechnung' && d.status != 'bezahlt' && d.status != 'storniert')
                      const PopupMenuItem(value: 'paid', child: Text('Bezahlt und Einnahme buchen')),
                    if (d.status == 'entwurf') const PopupMenuItem(value: 'gesendet', child: Text('Als gesendet markieren')),
                    if (d.offen) const PopupMenuItem(value: 'storno', child: Text('Stornieren')),
                    const PopupMenuItem(value: 'del', child: Text('Löschen')),
                  ],
                ),
              ]),
            )),
            const Divider(height: 1),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const FittedBox(fit: BoxFit.scaleDown, child: Text('Angebote und Rechnungen')),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [Tab(text: 'Angebote'), Tab(text: 'Rechnungen')],
        ),
        actions: [
          IconButton(
              tooltip: 'Rechnung gestalten',
              icon: const Icon(Icons.design_services_outlined),
              onPressed: () => Navigator.pushNamed(context, '/rechnungsdesign')),
          IconButton(tooltip: 'Preisrechner', icon: const Icon(Icons.calculate_outlined), onPressed: _loading ? null : _rechner),
          IconButton(
            tooltip: 'Firmendaten',
            icon: const Icon(Icons.business),
            onPressed: () async {
              await Navigator.pushNamed(context, '/profil');
              _load();
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(onPressed: _loading ? null : () => _open(), icon: const Icon(Icons.add), label: Text(_tabs.index == 0 ? 'Angebot' : 'Rechnung')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: TabBarView(
                  controller: _tabs,
                  children: [_list('angebot'), _list('rechnung')],
                ),
              ),
            ),
    );
  }
}

class DokumentEditView extends StatefulWidget {
  final Dokument? dokument;
  final String typ;
  final List<Customer> customers;
  final List<Project> projects;
  final Profil profil;

  /// Vorbelegung bei einem neuen Dokument.
  final String? vorProjekt, vorKunde;

  const DokumentEditView({
    super.key,
    required this.dokument,
    required this.typ,
    required this.customers,
    required this.projects,
    required this.profil,
    this.vorProjekt,
    this.vorKunde,
  });

  @override
  State<DokumentEditView> createState() => _DokumentEditViewState();
}

class _PosCtrl {
  final TextEditingController text;
  final TextEditingController menge;
  final TextEditingController preis;
  _PosCtrl(Position p)
      : text = TextEditingController(text: p.beschreibung),
        menge = TextEditingController(text: _fmt(p.menge)),
        preis = TextEditingController(text: _fmt(p.einzelpreis));

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString().replaceAll('.', ',');

  static double parse(String s) =>
      double.tryParse(s.trim().replaceAll(',', '.')) ?? 0;

  Position toPosition() => Position(
      beschreibung: text.text.trim(),
      menge: parse(menge.text),
      einzelpreis: parse(preis.text));

  void dispose() {
    text.dispose();
    menge.dispose();
    preis.dispose();
  }
}

class _DokumentEditViewState extends State<DokumentEditView> {
  late String _nummer = widget.dokument?.nummer ?? '';
  late String? _kundeId = widget.dokument == null ? widget.vorKunde : widget.dokument!.kundeId;
  late String? _projektId = widget.dokument == null ? widget.vorProjekt : widget.dokument!.projektId;
  late String _status = widget.dokument?.status ?? 'entwurf';
  late DateTime _datum = widget.dokument?.datum ?? DateTime.now();
  late DateTime? _faellig = widget.dokument?.faelligAm ??
      (widget.dokument == null
          ? DateTime.now().add(Duration(
              days: widget.typ == 'rechnung' ? Vorgaben.aktuell.zahlungsziel : Vorgaben.aktuell.angebotGueltig))
          : null);
  late double _ust = widget.dokument?.ustSatz ??
      (widget.profil.kleinunternehmer ? 0 : Vorgaben.aktuell.ustSatz);
  late final TextEditingController _notizen =
      TextEditingController(text: widget.dokument?.notizen ?? '');
  late final List<_PosCtrl> _pos = (widget.dokument?.positionen.isNotEmpty ?? false)
      ? widget.dokument!.positionen.map(_PosCtrl.new).toList()
      : [_PosCtrl(Position())];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.dokument == null) {
      SupabaseService.nextDokumentNummer(widget.typ, widget.profil.rechnungsPrefix)
          .then((n) {
        if (mounted) setState(() => _nummer = n);
      }).catchError((_) {});
    }
  }

  @override
  void dispose() {
    for (final p in _pos) {
      p.dispose();
    }
    _notizen.dispose();
    super.dispose();
  }

  Dokument _build() => Dokument(
        id: widget.dokument?.id ?? '',
        userId: widget.dokument?.userId ?? '',
        typ: widget.typ,
        nummer: _nummer,
        kundeId: _kundeId,
        projektId: _projektId,
        status: _status,
        datum: _datum,
        faelligAm: _faellig,
        positionen: _pos
            .map((p) => p.toPosition())
            .where((p) => p.beschreibung.isNotEmpty || p.einzelpreis != 0)
            .toList(),
        ustSatz: _ust,
        notizen: _notizen.text.trim().isEmpty ? null : _notizen.text.trim(),
      );

  Future<void> _save() async {
    if (_nummer.isEmpty) return;
    setState(() => _saving = true);
    try {
      await SupabaseService.saveDokument(_build());
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Fehler: $e')));
    }
  }

  Future<DateTime?> _pick(DateTime initial) => showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
      );

  @override
  Widget build(BuildContext context) {
    final doc = _build();
    final istRechnung = widget.typ == 'rechnung';
    final statusOptions = istRechnung
        ? ['entwurf', 'gesendet', 'bezahlt', 'storniert']
        : ['entwurf', 'gesendet', 'angenommen', 'abgelehnt'];
    final status = statusOptions.contains(_status) ? _status : statusOptions.first;

    return Scaffold(
      appBar: AppBar(
        title: Text('${istRechnung ? 'Rechnung' : 'Angebot'} $_nummer'),
        actions: [
          IconButton(
            tooltip: 'PDF',
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: () async {
              try {
                Customer? k;
                for (final c in widget.customers) {
                  if (c.id == _kundeId) k = c;
                }
                await PdfHelper.share(doc, widget.profil, k);
              } catch (e) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text('PDF-Fehler: $e')));
              }
            },
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              DropdownButtonFormField<String?>(
                initialValue: widget.customers.any((c) => c.id == _kundeId) ? _kundeId : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Kunde'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('– kein Kunde –')),
                  ...widget.customers.map(
                      (c) => DropdownMenuItem(value: c.id, child: Text(c.name))),
                ],
                onChanged: (v) => setState(() => _kundeId = v),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: widget.projects.any((p) => p.id == _projektId) ? _projektId : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Projekt'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('– kein Projekt –')),
                  ...widget.projects.map(
                      (p) => DropdownMenuItem(value: p.id, child: Text(p.titel))),
                ],
                onChanged: (v) => setState(() => _projektId = v),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.event),
                    label: Text('Datum ${_date.format(_datum)}'),
                    onPressed: () async {
                      final d = await _pick(_datum);
                      if (d != null && mounted) setState(() => _datum = d);
                    },
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.event_available),
                    label: Text(
                        '${istRechnung ? 'Zahlbar bis' : 'Gültig bis'} ${_faellig == null ? '–' : _date.format(_faellig!)}'),
                    onPressed: () async {
                      final d = await _pick(_faellig ?? _datum);
                      if (d != null && mounted) setState(() => _faellig = d);
                    },
                  ),
                  SizedBox(
                    width: 200,
                    child: DropdownButtonFormField<String>(
                      initialValue: status,
                      decoration: const InputDecoration(labelText: 'Status'),
                      items: statusOptions
                          .map((s) => DropdownMenuItem(
                              value: s, child: Text(Dokument.statusLabels[s] ?? s)))
                          .toList(),
                      onChanged: (v) => setState(() => _status = v ?? _status),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text('Positionen', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              for (var i = 0; i < _pos.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 5,
                        child: TextField(
                          controller: _pos[i].text,
                          decoration: const InputDecoration(labelText: 'Beschreibung'),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 64,
                        child: TextField(
                          controller: _pos[i].menge,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Menge'),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 96,
                        child: TextField(
                          controller: _pos[i].preis,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Preis €'),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: _pos.length == 1
                            ? null
                            : () => setState(() => _pos.removeAt(i).dispose()),
                      ),
                    ],
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Position hinzufügen'),
                  onPressed: () => setState(() => _pos.add(_PosCtrl(Position()))),
                ),
              ),
              const Divider(),
              if (!widget.profil.kleinunternehmer)
                Row(
                  children: [
                    const Text('USt-Satz'),
                    const SizedBox(width: 12),
                    SegmentedButton<double>(
                      segments: const [
                        ButtonSegment(value: 0, label: Text('0 %')),
                        ButtonSegment(value: 7, label: Text('7 %')),
                        ButtonSegment(value: 19, label: Text('19 %')),
                      ],
                      selected: {_ust},
                      onSelectionChanged: (s) => setState(() => _ust = s.first),
                    ),
                  ],
                )
              else
                const Text('Kleinunternehmer (§ 19 UStG): keine Umsatzsteuer.'),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('Netto ${_money.format(doc.netto)}'),
                    if (!widget.profil.kleinunternehmer && _ust > 0)
                      Text('USt ${_money.format(doc.ust)}'),
                    Text(
                      'Gesamt ${_money.format(widget.profil.kleinunternehmer ? doc.netto : doc.brutto)}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notizen,
                minLines: 2,
                maxLines: 5,
                decoration: const InputDecoration(
                    labelText: 'Hinweise / Zahlungsbedingungen'),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Speichern'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
