import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/betrieb.dart';
import '../models/calendar.dart';
import '../models/social.dart';
import '../models/customer.dart';
import '../models/dokument.dart';
import '../models/extra.dart';
import '../services/abgleich.dart';
import '../services/ziele.dart';
import 'widgets/abgleich_hinweis.dart';
import 'widgets/update_hinweis.dart';
import 'widgets/ziel_dialog.dart';
import '../services/serien.dart';
import '../models/finanz.dart';
import '../models/profil.dart';
import '../models/project.dart';
import '../services/edge_api.dart';
import '../services/erinnerungen.dart';
import '../services/supabase_service.dart';
import '../services/uebersicht.dart';
import '../services/vorgaben.dart';
import 'tools/links_view.dart';
import 'widgets/vorgaben_karte.dart';

class DashboardView extends StatefulWidget {
  const DashboardView({super.key});

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  static final _geld = NumberFormat.currency(locale: 'de_DE', symbol: '€');
  static final _tag = DateFormat('E, d. MMM', 'de_DE');

  Profil? _profil;
  List<CalendarItem> _kalender = [];
  List<Project> _projekte = [];
  List<FinanzEintrag> _finanzen = [];
  List<Dokument> _dokumente = [];
  List<Customer> _kunden = [];
  List<SocialPost> _posts = [];
  List<SocialTag> _tage = [];
  List<Extra> _serien = [];
  List<Extra> _ziele = [];
  List<Link> _links = [];
  bool _laedt = true;
  String? _fehler;

  @override
  void initState() {
    super.initState();
    _laden();
    // hält die Zahlen für Analyse und Assistent frisch
    EdgeApi.instagramAktuell().then((_) {
      if (mounted) _laden();
    });
  }

  Future<void> _laden() async {
    try {
      final r = await Future.wait([
        SupabaseService.getProfil(),
        SupabaseService.getCalendarItems(),
        SupabaseService.getProjects(),
        SupabaseService.getFinanzen(),
        SupabaseService.getDokumente(),
        SupabaseService.getCustomers(),
        SupabaseService.getSocialPosts(),
        SupabaseService.getSocialTage(),
        SupabaseService.getExtras('serie'),
        SupabaseService.getExtras('ziel'),
        Vorgaben.laden(),
        ladeLinks().then((l) => l.$1),
      ]);
      if (!mounted) return;
      setState(() {
        _profil = r[0] as Profil;
        _kalender = r[1] as List<CalendarItem>;
        _projekte = r[2] as List<Project>;
        _finanzen = r[3] as List<FinanzEintrag>;
        _dokumente = r[4] as List<Dokument>;
        _kunden = r[5] as List<Customer>;
        _posts = r[6] as List<SocialPost>;
        _tage = r[7] as List<SocialTag>;
        _serien = r[8] as List<Extra>;
        _ziele = r[9] as List<Extra>;
        _links = r[11] as List<Link>;
        _fehler = null;
        _laedt = false;
      });
      Erinnerungen.planen();
      Erinnerungen.timer(); // auch wenn die Uhr auf einem anderen Gerät gestartet wurde
      // beim ersten Mal vollständig: ausblenden. Wer den Abschnitt danach wieder einschaltet, behält ihn.
      if (_schritteFertig && !Vorgaben.aktuell.schritteErledigt) {
        await Vorgaben.speichern(Vorgaben.aktuell.mit(schritteErledigt: true, startseiteAus: {...Vorgaben.aktuell.startseiteAus, 'Erste Schritte'}));
        if (mounted) setState(() {});
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _fehler = '$e';
        _laedt = false;
      });
    }
  }

  Future<void> _oeffnen(String route) async {
    await Navigator.pushNamed(context, route);
    _laden();
  }

  Widget _abschnitt(String titel, List<Widget> kinder, {String? route, String? leer, String? schluessel}) {
    if (Vorgaben.aktuell.startseiteAus.contains(schluessel ?? titel)) return const SizedBox.shrink();
    // ohne Inhalt und ohne Hinweistext verschwindet der Abschnitt
    if (kinder.isEmpty && leer == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 32),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(titel, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w500))),
          if (route != null) TextButton(onPressed: () => _oeffnen(route), child: const Text('Alle ansehen')),
        ]),
        const SizedBox(height: 4),
        Divider(height: 1, color: theme.colorScheme.outlineVariant),
        if (kinder.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(leer ?? '', style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
          )
        else
          ...kinder,
      ]),
    );
  }

  Widget _zeile(String links, String titel, {String? rechts, Color? farbe, String? route}) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: route == null ? null : () => _oeffnen(route),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          SizedBox(
            width: 96,
            child: Text(links,
                style: TextStyle(
                    color: farbe ?? theme.colorScheme.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()])),
          ),
          Expanded(child: Text(titel, overflow: TextOverflow.ellipsis)),
          if (rechts != null)
            Text(rechts, style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
        ]),
      ),
    );
  }

  Widget _betrag(String name, double wert, {Color? farbe, bool gross = false}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Expanded(child: Text(name, style: TextStyle(color: theme.colorScheme.onSurfaceVariant))),
        Text(_geld.format(wert),
            style: (gross ? theme.textTheme.headlineSmall : theme.textTheme.bodyLarge)
                ?.copyWith(color: farbe, fontFeatures: const [FontFeature.tabularFigures()])),
      ]),
    );
  }

  Widget _ziel(Extra z, DateTime jetzt, NumberFormat zahl) {
    final art = z.text('art');
    final stand = zielStand(art, jetzt, _posts, _tage, _finanzen);
    final wert = zielWert(z);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(zielLabels[art] ?? art)),
          Text('${stand == null ? '–' : zahl.format(stand.round())} von ${zahl.format(wert.round())}'),
        ]),
        const SizedBox(height: 6),
        LinearProgressIndicator(value: stand == null || wert <= 0 ? 0 : (stand / wert).clamp(0.0, 1.0)),
      ]),
    );
  }

  List<(bool, String, String)> get _pflicht => [
        (_kunden.isNotEmpty, 'Ersten Kunden anlegen', '/customers'),
        (_projekte.isNotEmpty, 'Erstes Projekt anlegen', '/pipeline'),
        (_kalender.isNotEmpty, 'Einen Termin eintragen', '/calendar'),
        // getrennt, damit sichtbar ist, was noch fehlt
        ((_profil?.adresse ?? '').isNotEmpty && (_profil?.plzOrt ?? '').isNotEmpty, 'Anschrift für Rechnungen ergänzen', '/profil'),
        ((_profil?.iban ?? '').isNotEmpty, 'Bankverbindung (IBAN) für Rechnungen ergänzen', '/profil'),
      ];

  bool get _schritteFertig => _pflicht.every((s) => s.$1);

  Widget _ersteSchritte() {
    final schritte = [
      ..._pflicht,
      if (Betrieb.lokal) (Abgleich.instance.einstellung.art != 'aus', 'Auf Wunsch Geräte abgleichen', '/profil'),
    ];
    final theme = Theme.of(context);
    return _abschnitt('Erste Schritte', [
      for (final s in schritte)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(s.$1 ? Icons.check_circle : Icons.circle_outlined,
              color: s.$1 ? theme.colorScheme.primary : theme.colorScheme.outline),
          title: Text(s.$2),
          trailing: s.$1 ? null : const Icon(Icons.chevron_right),
          onTap: () => _oeffnen(s.$3),
        ),
    ]);
  }

  Future<void> _anpassen() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Startseite anpassen'),
        content: const SizedBox(width: 420, child: SingleChildScrollView(child: StartseiteAuswahl())),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fertig'))],
      ),
    );
    _laden();
  }

  @override
  Widget build(BuildContext context) {
    if (_laedt) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final theme = Theme.of(context);
    final jetzt = DateTime.now();
    final u = Uebersicht.berechnen(jetzt, _kalender, _projekte, _finanzen, _dokumente);
    final name = _profil?.vorname;
    final rw = Reichweite.berechnen(jetzt, _posts, _tage);
    final zahl = NumberFormat.decimalPattern('de_DE');

    final links = <Widget>[
      _abschnitt('Heute', [
        for (final k in u.heute)
          _zeile(k.ganztaegig ? 'ganztägig' : DateFormat('HH:mm').format(k.datumZeit), k.titel, route: '/calendar'),
      ], route: '/calendar', leer: 'Heute steht nichts im Kalender.'),
      _ersteSchritte(),
      _abschnitt('Nächste sieben Tage', [
        for (final k in u.demnaechst.take(6)) _zeile(_tag.format(k.datumZeit), k.titel, route: '/calendar'),
      ]),
    ];
    final rechts = <Widget>[
      _abschnitt('Reichweite', [
        if (rw.follower != null)
          _zeile(zahl.format(rw.follower), 'Follower',
              rechts: rw.zuwachs == null ? null : '${rw.zuwachs! > 0 ? '+' : ''}${zahl.format(rw.zuwachs)} in 7 Tagen', route: '/social'),
        if (rw.reichweite7 != null) _zeile(zahl.format(rw.reichweite7), 'Reichweite in 7 Tagen', route: '/social'),
        if (rw.letzter != null)
          _zeile(DateFormat('d. MMM', 'de_DE').format(rw.letzter!.veroeffentlichtAm), 'Letzter Beitrag',
              rechts: rw.letzter!.views != null
                  ? '${zahl.format(rw.letzter!.views)} Aufrufe'
                  : rw.letzter!.reach != null
                      ? '${zahl.format(rw.letzter!.reach)} erreicht'
                      : null,
              route: '/social'),
      ], route: '/social'),
      _abschnitt('Ziele', [
        for (final z in _ziele) _ziel(z, jetzt, zahl),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
              onPressed: () async {
                await zeigeZiele(context, _ziele);
                _laden();
              },
              child: Text(_ziele.isEmpty ? 'Ziel setzen' : 'Ziele ändern')),
        ),
      ]),
      _abschnitt('Zu erledigen', [
        for (final d in u.ueberfaellig)
          _zeile('überfällig', d.nummer, rechts: _geld.format(d.brutto), farbe: theme.colorScheme.error, route: '/dokumente'),
        for (final _ in _serien.where((s) => serieFaellig(s, jetzt))) _zeile('fällig', 'Wiederkehrende Rechnung anlegen', route: '/dokumente'),
        for (final k in u.versaeumt.take(5)) _zeile('offen', k.titel, farbe: theme.colorScheme.error, route: '/calendar'),
        for (final p in u.deadlines) _zeile(_tag.format(p.deadline!), p.titel, route: '/pipeline'),
      ]),
      if (u.einnahmen != 0 || u.ausgaben != 0 || u.offen != 0)
      _abschnitt(schluessel: 'Zahlen des Monats', DateFormat('MMMM', 'de_DE').format(jetzt), [
        _betrag('Gewinn', u.einnahmen - u.ausgaben,
            gross: true, farbe: u.einnahmen - u.ausgaben < 0 ? theme.colorScheme.error : null),
        _betrag('Einnahmen', u.einnahmen),
        _betrag('Ausgaben', u.ausgaben),
        _betrag('Noch offene Rechnungen', u.offen),
      ], route: '/finanzen'),
      _abschnitt('Laufende Projekte', [
        for (final s in ProjektStatus.values.where((s) => s != ProjektStatus.erledigt))
          if ((u.jeStatus[s] ?? 0) > 0) _zeile('${u.jeStatus[s]}', s.label, route: '/pipeline'),
      ], route: '/pipeline'),
      _abschnitt(schluessel: 'Verknüpfungen', 'Verknüpfungen', [
        if (_links.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final l in _links.take(8))
              ActionChip(
                label: Text(l.name),
                onPressed: () {
                  final a = Link.adresse(l.url);
                  if (a != null) launchUrl(Uri.parse(a), mode: LaunchMode.externalApplication);
                },
              ),
          ]),
        ),
      ], route: '/links', leer: _links.isEmpty ? 'Legen Sie mit „Alle ansehen“ eigene Verknüpfungen an.' : null),
    ];

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _laden,
          child: LayoutBuilder(builder: (context, c) {
            final breit = c.maxWidth >= 840;
            return ListView(padding: EdgeInsets.symmetric(horizontal: breit ? 40 : 20, vertical: 32), children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1080),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const AbgleichHinweis(),
                    const UpdateHinweis(),
                    Row(children: [
                      Expanded(
                          child: Text(DateFormat('EEEE, d. MMMM', 'de_DE').format(jetzt),
                              style: TextStyle(color: theme.colorScheme.onSurfaceVariant))),
                      IconButton(tooltip: 'Startseite anpassen', onPressed: _anpassen, icon: const Icon(Icons.tune)),
                      if (MediaQuery.sizeOf(context).width < 1000)
                        IconButton(tooltip: 'Suche', onPressed: () => _oeffnen('/suche'), icon: const Icon(Icons.search)),
                      IconButton(tooltip: 'Wochenrückblick', onPressed: () => _oeffnen('/woche'), icon: const Icon(Icons.date_range_outlined)),
                    ]),
                    const SizedBox(height: 4),
                    Text(begruessung(jetzt, name),
                        style: theme.textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w500)),
                    const SizedBox(height: 8),
                    Text(_fehler ?? u.satz,
                        style: TextStyle(
                            color: _fehler != null ? theme.colorScheme.error : theme.colorScheme.onSurfaceVariant)),
                    const SizedBox(height: 20),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      FilledButton.icon(
                          onPressed: () => _oeffnen('/calendar'), icon: const Icon(Icons.add), label: const Text('Termin')),
                      OutlinedButton(onPressed: () => _oeffnen('/dokumente'), child: const Text('Rechnung schreiben')),
                      OutlinedButton(onPressed: () => _oeffnen('/rechner'), child: const Text('Rechner')),
                    ]),
                    const SizedBox(height: 40),
                    if (breit)
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(flex: 3, child: Column(children: links)),
                        const SizedBox(width: 48),
                        Expanded(flex: 2, child: Column(children: rechts)),
                      ])
                    else
                      ...[...links, ...rechts],
                  ]),
                ),
              ),
            ]);
          }),
        ),
      ),
    );
  }
}
