import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/betrieb.dart';
import '../../models/profil.dart';
import '../../services/abgleich.dart';
import '../../services/edge_api.dart';
import '../../services/local_db.dart';
import '../../services/file_export.dart';
import '../../services/supabase_service.dart';
import '../einrichtung/einrichtung_view.dart';
import '../neues_passwort_view.dart';
import '../widgets/abgleich_karte.dart';
import '../widgets/zugaenge.dart';

const _functionsBase =
    '${String.fromEnvironment('SUPABASE_URL')}/functions/v1/api';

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

  String? _v(String k) =>
      _c[k]!.text.trim().isEmpty ? null : _c[k]!.text.trim();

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
    final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
        withData: true);
    final bytes = res?.files.single.bytes;
    if (bytes == null || !mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sicherung einlesen?'),
        content: const Text(
            'Einträge aus der Datei werden hinzugefügt. Bereits vorhandene mit gleicher Kennung werden durch den Stand der Datei ersetzt.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Einlesen')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final n = await LocalDb.instance.importJson(utf8.decode(bytes));
      EinrichtungsGate.fertigFuer = null;
      _msg('$n Einträge eingelesen');
      await _load();
    } catch (e) {
      _msg(e
          .toString()
          .replaceFirst(RegExp(r'^(Exception|FormatException): '), ''));
    }
  }

  Future<void> _exportData() async {
    try {
      final text = Betrieb.lokal
          ? await LocalDb.instance.exportJson()
          : const JsonEncoder.withIndent('  ')
              .convert(await EdgeApi.accountExport());
      await FileExport.text('personal-dashboard-export.json', text);
      _msg('Export erstellt');
    } catch (e) {
      _msg('Export fehlgeschlagen: $e');
    }
  }

  Future<void> _deleteAccount() async {
    final ctrl = TextEditingController();
    final mitAbgleich =
        Betrieb.lokal && Abgleich.instance.einstellung.art != 'aus';
    var ueberall = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(Betrieb.lokal
              ? 'Alle Daten löschen?'
              : 'Konto endgültig löschen?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(Betrieb.lokal
                  ? 'Kunden, Projekte, Rechnungen, Verträge, Ihr Profil und die Abgleich-Einstellung werden '
                      'unwiderruflich gelöscht. Exportieren Sie vorher Ihre Daten.'
                  : 'Alle Ihre Daten (Kunden, Projekte, Rechnungen, Verträge, Chats …) werden '
                      'unwiderruflich gelöscht und Verbindungen zu Google getrennt. '
                      'Exportieren Sie vorher Ihre Daten.'),
              if (mitAbgleich)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: ueberall,
                  onChanged: (v) => setD(() => ueberall = v ?? false),
                  title: const Text(
                      'Auch auf allen abgeglichenen Geräten löschen'),
                  subtitle: const Text(
                      'Ohne Haken bleiben die Daten auf den anderen Geräten und in der Abgleich-Datei.'),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                onChanged: (_) => setD(() {}),
                decoration: const InputDecoration(
                    labelText: 'Zur Bestätigung LÖSCHEN eintippen'),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Abbrechen')),
            FilledButton(
              onPressed: ctrl.text.trim() == 'LÖSCHEN'
                  ? () => Navigator.pop(ctx, true)
                  : null,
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
        EinrichtungsGate.fertigFuer = null;
      } else {
        await EdgeApi.accountDelete();
      }
      await SupabaseService.signOut();
      if (mounted)
        Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
    } catch (e) {
      _msg('Löschen fehlgeschlagen: $e');
    }
  }

  String get _feedUrl => '$_functionsBase?feed=$_feedToken';

  Widget _field(String key, String label,
          {TextInputType? type, int maxLines = 1}) =>
      Padding(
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
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(titel,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w500)),
            const SizedBox(height: 16),
            ...kinder,
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Einstellungen'), actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: FilledButton(
              onPressed: _loading || _saving ? null : _save,
              child: const Text('Speichern')),
        ),
      ]),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _abschnitt('Persönlich', [
                      if ((SupabaseService.currentUser?.email ?? '').isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                              'Angemeldet als ${SupabaseService.currentUser!.email}'),
                        ),
                      _field('vorname', 'Vorname'),
                      _field('nachname', 'Nachname'),
                    ]),
                    _abschnitt('Angaben für Angebote und Rechnungen', [
                      _field('firmenname', 'Firmenname'),
                      _field('inhaber', 'Inhaber/in'),
                      _field('adresse', 'Straße und Hausnummer'),
                      _field('plz_ort', 'PLZ und Ort'),
                      _field('email', 'E-Mail',
                          type: TextInputType.emailAddress),
                      _field('telefon', 'Telefon', type: TextInputType.phone),
                      _field('steuernummer', 'Steuernummer'),
                      _field('ust_id', 'USt-IdNr.'),
                      _field('iban', 'IBAN'),
                      _field('bic', 'BIC'),
                      _field('prefix', 'Rechnungs-Präfix (z. B. R)'),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Kleinunternehmer (§ 19 UStG)'),
                        subtitle:
                            const Text('Keine Umsatzsteuer auf Rechnungen'),
                        value: _klein,
                        onChanged: (v) => setState(() => _klein = v),
                      ),
                    ]),
                    if (!Betrieb.lokal)
                      _abschnitt('Kalender-Abo (Google, Apple, Outlook)', [
                        const Text(
                            'Abonnieren Sie diesen Link in Ihrem Kalender. Termine, Aufgaben und '
                            'Projekt-Deadlines erscheinen dort automatisch und aktualisieren sich '
                            'stündlich. Der Link ist geheim: Wer ihn kennt, sieht Ihre Termine.'),
                        const SizedBox(height: 8),
                        SelectableText(_feedUrl,
                            style: const TextStyle(
                                fontFamily: 'monospace', fontSize: 12)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.tonalIcon(
                              icon: const Icon(Icons.copy),
                              label: const Text('Link kopieren'),
                              onPressed: () async {
                                await Clipboard.setData(
                                    ClipboardData(text: _feedUrl));
                                _msg('Link kopiert');
                              },
                            ),
                            FilledButton.tonalIcon(
                              icon: const Icon(Icons.apple),
                              label: const Text('In Apple Kalender'),
                              onPressed: () => launchUrl(Uri.parse(_feedUrl
                                  .replaceFirst('https://', 'webcal://'))),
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
                                final t = await SupabaseService.getFeedToken(
                                    renew: true);
                                setState(() => _feedToken = t);
                                _msg('Neuer Link erzeugt, alter ungültig');
                              },
                            ),
                          ],
                        ),
                      ]),
                    if (Betrieb.lokal) _abschnitt('Zugänge', const [Zugaenge()]),
                    if (Betrieb.lokal)
                      _abschnitt('Synchronisierung', const [AbgleichKarte()]),
                    _abschnitt('Konto und Daten', [
                      Text(Betrieb.lokal
                          ? 'Sie können alle Ihre Daten als Datei sichern oder vollständig löschen.'
                          : 'Sie können alle Ihre Daten als Datei herunterladen oder Ihr Konto samt aller Daten endgültig löschen.'),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (!Betrieb.lokal)
                            OutlinedButton.icon(
                              icon: const Icon(Icons.lock_reset),
                              label: const Text('Passwort ändern'),
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        NeuesPasswortView(onFertig: () {})),
                              ),
                            ),
                          if (Betrieb.lokal)
                            OutlinedButton.icon(
                              icon: const Icon(Icons.upload_file),
                              label: const Text('Daten importieren'),
                              onPressed: _importData,
                            ),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.download),
                            label: const Text('Daten exportieren'),
                            onPressed: _exportData,
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                                foregroundColor:
                                    Theme.of(context).colorScheme.error),
                            icon: const Icon(Icons.delete_forever_outlined),
                            label: Text(Betrieb.lokal
                                ? 'Alle Daten löschen'
                                : 'Konto löschen'),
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
                            child: Text(l.key,
                                style: Theme.of(context).textTheme.bodySmall),
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
    );
  }
}
