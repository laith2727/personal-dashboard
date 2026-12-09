import 'package:flutter/material.dart';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/logo_feld.dart';
import '../widgets/unterschrift_feld.dart';
import '../../config/betrieb.dart';
import '../../models/profil.dart';
import '../../services/abgleich.dart';
import '../../services/darstellung.dart';
import '../../services/edge_api.dart';
import '../../services/erinnerungen.dart';
import '../../services/file_export.dart';
import '../../services/supabase_service.dart';
import '../../services/zugang.dart';
import '../einrichtung/einrichtung_view.dart';
import '../neues_passwort_view.dart';
import '../shell/app_shell.dart';
import '../widgets/abgleich_karte.dart';
import '../widgets/papierkorb.dart';
import '../widgets/vorgaben_karte.dart';
import '../widgets/erinnerung_schalter.dart';
import '../widgets/kalkulation_formular.dart';
import '../widgets/sicherung_dialoge.dart';
import '../widgets/zugaenge.dart';

const _functionsBase = '${String.fromEnvironment('SUPABASE_URL')}/functions/v1/api';

class ProfilView extends StatefulWidget {
  const ProfilView({super.key});

  @override
  State<ProfilView> createState() => _ProfilViewState();
}

class _ProfilViewState extends State<ProfilView> {
  Profil? _p;
  String? _feedToken;
  bool _loading = true;
  bool _saving = false;
  bool _klein = true;

  final _c = {
    for (final k in [
      'firmenname',
      'inhaber',
      'adresse',
      'plz_ort',
      'steuernummer',
      'ust_id',
      'iban',
      'bic',
      'email',
      'telefon',
      'prefix',
      'vorname',
      'nachname',
    ])
      k: TextEditingController()
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _msg(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _load() async {
    try {
      final p = await SupabaseService.getProfil();
      final t = Betrieb.lokal ? '' : await SupabaseService.getFeedToken();
      if (!mounted) return;
      setState(() {
        _p = p;
        _feedToken = t;
        _klein = p.kleinunternehmer;
        _c['vorname']!.text = p.vorname ?? '';
        _c['nachname']!.text = p.nachname ?? '';
        _c['firmenname']!.text = p.firmenname ?? '';
        _c['inhaber']!.text = p.inhaber ?? '';
        _c['adresse']!.text = p.adresse ?? '';
        _c['plz_ort']!.text = p.plzOrt ?? '';
        _c['steuernummer']!.text = p.steuernummer ?? '';
        _c['ust_id']!.text = p.ustId ?? '';
        _c['iban']!.text = p.iban ?? '';
        _c['bic']!.text = p.bic ?? '';
        _c['email']!.text = p.email ?? '';
        _c['telefon']!.text = p.telefon ?? '';
        _c['prefix']!.text = p.rechnungsPrefix;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      _msg('Fehler: $e');
    }
  }

  String? _v(String k) => _c[k]!.text.trim().isEmpty ? null : _c[k]!.text.trim();

  Future<void> _save() async {
    final p = _p;
    if (p == null) return;
    setState(() => _saving = true);
    try {
      await SupabaseService.saveProfil(Profil(
        userId: p.userId,
        plan: p.plan,
        firmenname: _v('firmenname'),
        inhaber: _v('inhaber'),
        adresse: _v('adresse'),
        plzOrt: _v('plz_ort'),
        steuernummer: _v('steuernummer'),
        ustId: _v('ust_id'),
        iban: _v('iban'),
        bic: _v('bic'),
        email: _v('email'),
        telefon: _v('telefon'),
        kleinunternehmer: _klein,
        rechnungsPrefix: _v('prefix') ?? 'R',
        vorname: _v('vorname'),
        nachname: _v('nachname'),
        taetigkeit: p.taetigkeit,
        eingerichtet: p.eingerichtet,
      ));
      _msg('Gespeichert');
    } catch (e) {
      _msg('Fehler: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _importData() async {
    if (await sicherungEinlesen(context)) {
      EinrichtungsGate.fertigFuer = null;
      await _load();
    }
  }

  Future<void> _exportData() async {
    if (Betrieb.lokal) return sicherungErstellen(context);
    try {
      final data = await EdgeApi.accountExport();
      await FileExport.text('personal-dashboard-export.json', const JsonEncoder.withIndent('  ').convert(data));
      _msg('Export erstellt');
    } catch (e) {
      _msg('Export fehlgeschlagen: $e');
    }
  }

  Future<void> _deleteAccount() async {
    final ctrl = TextEditingController();
    final mitAbgleich = Betrieb.lokal && Abgleich.instance.einstellung.art != 'aus';
    var ueberall = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(Betrieb.lokal && !Betrieb.konto ? 'Alle Daten löschen?' : 'Konto endgültig löschen?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(Betrieb.lokal
                  ? 'Kunden, Projekte, Rechnungen, Verträge, Ihr Profil, alle Zugänge und Schlüssel sowie die Abgleich-Einstellung werden '
                      'unwiderruflich gelöscht${Betrieb.konto ? ', ebenso Ihr Konto' : ''}. Exportieren Sie vorher Ihre Daten.'
                  : 'Alle Ihre Daten (Kunden, Projekte, Rechnungen, Verträge, Chats …) werden '
                      'unwiderruflich gelöscht und Verbindungen zu Google getrennt. '
                      'Exportieren Sie vorher Ihre Daten.'),
              if (mitAbgleich)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: ueberall,
                  onChanged: (v) => setD(() => ueberall = v ?? false),
                  title: const Text('Auch auf allen abgeglichenen Geräten löschen'),
                  subtitle:
                      const Text('Ohne Haken bleiben die Daten auf den anderen Geräten und in der Abgleich-Datei.'),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                onChanged: (_) => setD(() {}),
                decoration: const InputDecoration(labelText: 'Zur Bestätigung LÖSCHEN eintippen'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
            FilledButton(
              onPressed: ctrl.text.trim() == 'LÖSCHEN' ? () => Navigator.pop(ctx, true) : null,
              child: const Text('Endgültig löschen'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    if (ok != true) return;
    try {
      if (Betrieb.lokal) {
        await Abgleich.instance.kontoLoeschen(ueberall: ueberall);
        // zuletzt das Konto selbst: Anmeldung und gespeicherte Einstellungen
        if (Betrieb.konto) await EdgeApi.accountDelete();
        EinrichtungsGate.fertigFuer = null;
      } else {
        await EdgeApi.accountDelete();
        await Zugang.loeschen();
      }
      await SupabaseService.signOut();
      if (mounted) Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
    } catch (e) {
      _msg('Löschen fehlgeschlagen: $e');
    }
  }

  String get _feedUrl => '$_functionsBase?feed=$_feedToken';

  Widget _field(String key, String label, {TextInputType? type, int maxLines = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: _c[key],
          keyboardType: type,
          maxLines: maxLines,
          decoration: InputDecoration(labelText: label),
        ),
      );

  Widget _abschnitt(String titel, List<Widget> kinder) => Card(
        margin: const EdgeInsets.only(bottom: 16),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(titel, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w500)),
            const SizedBox(height: 16),
            ...kinder,
          ]),
        ),
      );

  Widget _seite(List<Widget> kinder) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(padding: const EdgeInsets.all(16), children: kinder),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final reiter = <(String, List<Widget> Function())>[
      (
        'Profil',
        () => [
              _abschnitt('Darstellung', [
                ValueListenableBuilder<ThemeMode>(
                  valueListenable: Darstellung.modus,
                  builder: (_, m, __) => SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_outlined), label: Text('Hell')),
                      ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_outlined), label: Text('Dunkel')),
                      ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.contrast), label: Text('Gerät')),
                    ],
                    selected: {m},
                    onSelectionChanged: (s) => Darstellung.setze(s.first),
                  ),
                ),
              ]),
              if (Erinnerungen.moeglich) _abschnitt('Erinnerungen', const [ErinnerungSchalter()]),
              _abschnitt('Persönlich', [
                if ((SupabaseService.currentUser?.email ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text('Angemeldet als ${SupabaseService.currentUser!.email}'),
                  ),
                _field('vorname', 'Vorname'),
                _field('nachname', 'Nachname'),
              ]),
              _abschnitt('Angaben für Angebote und Rechnungen', [
                const LogoFeld(),
                const SizedBox(height: 12),
                const UnterschriftFeld(),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                      icon: const Icon(Icons.design_services_outlined),
                      label: const Text('Rechnung gestalten'),
                      onPressed: () => Navigator.pushNamed(context, '/rechnungsdesign')),
                ),
                const SizedBox(height: 12),
                _field('firmenname', 'Firmenname'),
                _field('inhaber', 'Inhaber/in'),
                _field('adresse', 'Straße und Hausnummer'),
                _field('plz_ort', 'PLZ und Ort'),
                _field('email', 'E-Mail', type: TextInputType.emailAddress),
                _field('telefon', 'Telefon', type: TextInputType.phone),
                _field('steuernummer', 'Steuernummer'),
                _field('ust_id', 'USt-IdNr.'),
                _field('iban', 'IBAN'),
                _field('bic', 'BIC'),
                _field('prefix', 'Rechnungs-Präfix (z. B. R)'),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Kleinunternehmer (§ 19 UStG)'),
                  subtitle: const Text('Keine Umsatzsteuer auf Rechnungen'),
                  value: _klein,
                  onChanged: (v) => setState(() => _klein = v),
                ),
              ]),
              _abschnitt('Vorgaben und Startseite', const [VorgabenKarte()]),
              _abschnitt('Kosten und Preise', [
                const Text('Ihre Ausgaben, Zeiten und Ziele ergeben den nötigen Tages- und Stundensatz.'),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  FilledButton.tonalIcon(
                      icon: const Icon(Icons.calculate_outlined),
                      label: const Text('Kalkulation öffnen'),
                      onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const KalkulationView()))),
                  TextButton(
                    onPressed: () async {
                      final p = await SupabaseService.getProfil();
                      if (!context.mounted) return;
                      await Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                              builder: (ctx) => EinrichtungView(profil: p, onFertig: () => Navigator.pop(ctx), onNeuPruefen: () {})));
                      await _load();
                    },
                    child: const Text('Einrichtung noch einmal durchgehen'),
                  ),
                ]),
              ]),
              _abschnitt('Menü', [
                const Text('Blenden Sie Bereiche aus, die Sie nicht nutzen. Ihre Daten bleiben erhalten.'),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                      icon: const Icon(Icons.tune), label: const Text('Menü anpassen'), onPressed: () => menueAnpassen(context)),
                ),
              ]),
            ]
      ),
      (
          'Zugänge',
          () => [
                _abschnitt('Zugänge', const [Zugaenge()])
              ]
        ),
      if (Betrieb.lokal)
        (
          'Abgleich',
          () => [
                const Card(child: Padding(padding: EdgeInsets.all(20), child: AbgleichKarte()))
              ]
        ),
      if (!Betrieb.lokal)
        (
          'Kalender-Abo',
          () => [
                _abschnitt('Kalender-Abo (Google, Apple, Outlook)', [
                  const Text('Abonnieren Sie diesen Link in Ihrem Kalender. Termine, Aufgaben und '
                      'Projekt-Deadlines erscheinen dort automatisch und aktualisieren sich '
                      'stündlich. Der Link ist geheim: Wer ihn kennt, sieht Ihre Termine.'),
                  const SizedBox(height: 8),
                  SelectableText(_feedUrl, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        icon: const Icon(Icons.copy),
                        label: const Text('Link kopieren'),
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: _feedUrl));
                          _msg('Link kopiert');
                        },
                      ),
                      FilledButton.tonalIcon(
                        icon: const Icon(Icons.apple),
                        label: const Text('In Apple Kalender'),
                        onPressed: () => launchUrl(Uri.parse(_feedUrl.replaceFirst('https://', 'webcal://'))),
                      ),
                      FilledButton.tonalIcon(
                        icon: const Icon(Icons.calendar_month),
                        label: const Text('In Google Kalender'),
                        onPressed: () => launchUrl(
                          Uri.parse(
                              'https://calendar.google.com/calendar/r?cid=${Uri.encodeComponent(_feedUrl.replaceFirst('https://', 'webcal://'))}'),
                          mode: LaunchMode.externalApplication,
                        ),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.refresh),
                        label: const Text('Neuen Link erzeugen'),
                        onPressed: () async {
                          final t = await SupabaseService.getFeedToken(renew: true);
                          if (mounted) setState(() => _feedToken = t);
                          _msg('Neuer Link erzeugt, alter ungültig');
                        },
                      ),
                    ],
                  ),
                ]),
              ]
        ),
      (
        'Daten',
        () => [
              _abschnitt('Papierkorb', const [Papierkorb()]),
              _abschnitt('Konto und Daten', [
                Text(Betrieb.lokal
                    ? 'Sichern Sie alle Daten als Datei, holen Sie eine Sicherung zurück oder löschen Sie alles endgültig: Daten, Zugänge, Abgleich-Einstellung und auf Wunsch auch auf allen abgeglichenen Geräten.'
                    : 'Sie können alle Ihre Daten als Datei herunterladen oder Ihr Konto samt aller Daten endgültig löschen.'),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (!Betrieb.lokal || Betrieb.konto)
                      OutlinedButton.icon(
                        icon: const Icon(Icons.lock_reset),
                        label: const Text('Passwort ändern'),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => NeuesPasswortView(onFertig: () {})),
                        ),
                      ),
                    if (Betrieb.lokal)
                      OutlinedButton.icon(
                        icon: const Icon(Icons.upload_file),
                        label: const Text('Wiederherstellen'),
                        onPressed: _importData,
                      ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.download),
                      label: Text(Betrieb.lokal ? 'Sicherung erstellen' : 'Daten exportieren'),
                      onPressed: _exportData,
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                      icon: const Icon(Icons.delete_forever_outlined),
                      label: Text(Betrieb.lokal && !Betrieb.konto ? 'Alles endgültig löschen' : 'Konto endgültig löschen'),
                      onPressed: _deleteAccount,
                    ),
                  ],
                ),
              ]),
              const SizedBox(height: 16),
              Wrap(
                spacing: 16,
                children: [
                  for (final l in const {
                    'Impressum': '/impressum',
                    'Datenschutz': '/datenschutz',
                    'Nutzungsbedingungen': '/agb',
                  }.entries)
                    InkWell(
                      onTap: () => Navigator.pushNamed(context, l.value),
                      child: Text(l.key, style: Theme.of(context).textTheme.bodySmall),
                    ),
                ],
              ),
            ]
      ),
    ];
    return DefaultTabController(
      length: reiter.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Einstellungen'),
          actions: [
            // speichert nur das Profil; „Zugänge“ und „Abgleich“ haben eigene Knöpfe
            Builder(builder: (context) {
              final c = DefaultTabController.of(context);
              return AnimatedBuilder(
                animation: c,
                builder: (context, _) => c.index != 0
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: FilledButton(onPressed: _loading || _saving ? null : _save, child: const Text('Speichern')),
                      ),
              );
            }),
          ],
          bottom: TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [for (final r in reiter) Tab(text: r.$1)]),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            // IndexedStack statt TabBarView: halb eingetippte Zugänge bleiben beim Wechsel stehen
            : Builder(builder: (context) {
                final c = DefaultTabController.of(context);
                return AnimatedBuilder(
                  animation: c,
                  builder: (context, _) =>
                      IndexedStack(index: c.index, children: [for (final r in reiter) _seite(r.$2())]),
                );
              }),
      ),
    );
  }
}
