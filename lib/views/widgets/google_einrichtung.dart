import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'confirm.dart';
import '../../config/betrieb.dart';
import '../../services/google_direkt.dart';
import '../../services/konto_sitzung.dart';
import '../../services/zugang.dart';

/// Der eigene Google-Zugang: einmal Schritt für Schritt anlegen, danach auf jedem Gerät nur noch anmelden.
class GoogleEinrichtung extends StatefulWidget {
  const GoogleEinrichtung({super.key, this.mitAnmeldung = true, this.onGeaendert});

  /// false, wo ein anderer Knopf schon die Anmeldung auslöst.
  final bool mitAnmeldung;
  final VoidCallback? onGeaendert;

  @override
  State<GoogleEinrichtung> createState() => _GoogleEinrichtungState();
}

class _GoogleEinrichtungState extends State<GoogleEinrichtung> {
  final _id = TextEditingController();
  final _geheimnis = TextEditingController();
  Zugang? _z;
  List<String> _hinweise = const [];
  bool _aendern = false, _arbeitet = false;

  String get _web => kIsWeb ? Uri.base.origin : Betrieb.webAdresse;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  @override
  void dispose() {
    _id.dispose();
    _geheimnis.dispose();
    super.dispose();
  }

  /// Zurück zum Google-Zugang des Betreibers, etwa wenn der eigene gelöscht wurde.
  Future<void> _entferne() async {
    if (!await confirmDelete(context, 'Eigenen Google-Zugang entfernen?', hint: 'Danach melden Sie sich mit „Mit Google anmelden“ neu an. Auf weiteren Geräten entfernen Sie ihn ebenso.')) return;
    await _tue(() async {
      await GoogleDirekt.trennen();
      await Zugang.speichern((await Zugang.laden()).mit({'google_id': '', 'google_geheimnis': '', 'google_web_id': ''}));
      await KontoSitzung.sichern();
    });
  }

  Future<void> _laden() async {
    final z = await Zugang.laden();
    if (!mounted) return;
    setState(() {
      _z = z;
      // der Zugang des Betreibers wird nicht angezeigt
      _id.text = z.werte['google_id'] ?? '';
      _geheimnis.text = z.werte['google_geheimnis'] ?? '';
    });
  }

  void _melde(Object e) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(GoogleDirekt.fehlertext(e))));
    }
  }

  Future<void> _tue(Future<void> Function() f) async {
    setState(() => _arbeitet = true);
    try {
      await f();
    } catch (e) {
      _melde(e);
    }
    await _laden();
    widget.onGeaendert?.call();
    if (mounted) setState(() => _arbeitet = false);
  }

  Future<void> _uebernimm(String id, String geheimnis) async {
    await GoogleDirekt.setzeZugang(id, geheimnis);
    try {
      await KontoSitzung.sichern(); // weitere Geräte bekommen den Zugang über das Konto
    } catch (_) {} // ohne Netz bleibt er auf diesem Gerät
    _aendern = false;
  }

  Future<void> _datei() => _tue(() async {
        final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['json'], withData: true);
        final bytes = r?.files.single.bytes;
        if (bytes == null) return;
        final d = GoogleDirekt.liesDatei(utf8.decode(bytes, allowMalformed: true), _web);
        await _uebernimm(d.id, d.geheimnis);
        _hinweise = d.hinweise;
        _melde('Google-Zugang übernommen');
      });

  Widget _kopie(String name, String wert) => Padding(
        padding: const EdgeInsets.only(left: 36, bottom: 4),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              Text(wert),
            ]),
          ),
          IconButton(
            tooltip: '$name kopieren',
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: wert));
              _melde('Kopiert');
            },
          ),
        ]),
      );

  Widget _schritt(int nr, String text, {String? knopf, String? seite, List<Widget> mehr = const []}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 36, child: Text('$nr.', style: TextStyle(color: Theme.of(context).colorScheme.primary))),
            Expanded(child: Text(text)),
          ]),
          ...mehr,
          if (knopf != null)
            Padding(
              padding: const EdgeInsets.only(left: 24),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: Text(knopf),
                  onPressed: () => launchUrl(Uri.parse(seite!), mode: LaunchMode.externalApplication),
                ),
              ),
            ),
        ]),
      );

  List<Widget> _anleitung() => [
        const Text('Google verlangt, dass Sie sich einmal selbst einen Zugang anlegen. Das dauert etwa zehn Minuten, am '
            'besten am Rechner. Weitere Geräte bekommen ihn über Ihr Konto.'),
        const SizedBox(height: 12),
        _schritt(1, 'Legen Sie ein Projekt an. Der Name ist egal.',
            knopf: 'Projekt anlegen', seite: 'https://console.cloud.google.com/projectcreate'),
        _schritt(2, 'Schalten Sie Kalender, Gmail und Drive ein: oben das neue Projekt wählen, dann „Aktivieren“.',
            knopf: 'Schnittstellen öffnen',
            seite:
                'https://console.cloud.google.com/apis/enableflow?apiid=calendar-json.googleapis.com,gmail.googleapis.com,drive.googleapis.com'),
        _schritt(
            3, 'Richten Sie die Zustimmung ein: „Erste Schritte“, Name „Personal Dashboard“, „Extern“, Ihre E-Mail-Adresse, „Erstellen“.',
            knopf: 'Zustimmung öffnen', seite: 'https://console.cloud.google.com/auth/overview'),
        _schritt(4,
            'Tragen Sie unter „Branding“ diese Adressen ein, speichern Sie, und tippen Sie unter „Zielgruppe“ auf „App veröffentlichen“. Sonst endet die Anmeldung nach sieben Tagen.',
            knopf: 'Branding öffnen',
            seite: 'https://console.cloud.google.com/auth/branding',
            mehr: [
              _kopie('Startseite', '$_web/'),
              _kopie('Datenschutzerklärung', '$_web/datenschutz.html'),
              _kopie('Nutzungsbedingungen', '$_web/nutzungsbedingungen.html'),
              _kopie('Autorisierte Domain', Uri.parse(_web).host),
            ]),
        _schritt(5, 'Legen Sie einen Client vom Typ „Webanwendung“ an. Er gilt für alle Ihre Geräte. Tragen Sie diese Adressen ein.',
            knopf: 'Client anlegen',
            seite: 'https://console.cloud.google.com/auth/clients/create',
            mehr: [
              _kopie('Autorisierter JavaScript-Ursprung', _web),
              _kopie('Weiterleitungs-URI für die Apps', GoogleDirekt.weiterleitungApp),
              _kopie('Weiterleitungs-URI für iPhone und Browser', '$_web/oauth/token.html'),
            ]),
        _schritt(6, 'Tippen Sie nach „Erstellen“ auf „JSON herunterladen“ und wählen Sie die Datei hier aus. Löschen Sie sie danach.'),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
              icon: const Icon(Icons.file_open_outlined),
              label: const Text('Google-Datei auswählen'),
              onPressed: _arbeitet ? null : _datei),
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(top: 8),
          title: const Text('Werte von Hand eintragen'),
          children: [
            TextField(controller: _id, autocorrect: false, decoration: const InputDecoration(labelText: 'Client-ID')),
            const SizedBox(height: 12),
            TextField(controller: _geheimnis, obscureText: true, decoration: const InputDecoration(labelText: 'Clientschlüssel')),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: _arbeitet ? null : () => _tue(() => _uebernimm(_id.text.trim(), _geheimnis.text.trim())),
                child: const Text('Übernehmen'),
              ),
            ),
          ],
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final z = _z;
    if (z == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final da = z.googleId.isNotEmpty || z.googleWebId.isNotEmpty;
    final verbunden = z.googleToken.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!da || _aendern)
          ..._anleitung()
        else
          Text(verbunden
              ? 'Verbunden: ${z.googleMail.isEmpty ? 'Google' : z.googleMail}'
              : z.eigenerGoogle
                  ? 'Ihr Google-Zugang ist eingerichtet. Melden Sie sich auf diesem Gerät an.'
                  : 'Melden Sie sich auf diesem Gerät mit Google an.'),
        for (final h in _hinweise)
          Padding(padding: const EdgeInsets.only(top: 8), child: Text(h, style: TextStyle(color: theme.colorScheme.error))),
        if (da) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (widget.mitAnmeldung && (!verbunden || kIsWeb))
              FilledButton.icon(
                  icon: const Icon(Icons.login),
                  label: Text(verbunden ? 'Neu anmelden' : 'Mit Google anmelden'),
                  onPressed: _arbeitet ? null : () => _tue(GoogleDirekt.anmelden)),
            if (widget.mitAnmeldung && verbunden)
              OutlinedButton(onPressed: _arbeitet ? null : () => _tue(GoogleDirekt.trennen), child: const Text('Trennen')),
            if (z.eigenerGoogle && Zugang.betreiberGoogle.id.isNotEmpty)
              TextButton(onPressed: _arbeitet ? null : _entferne, child: const Text('Eigenen Zugang entfernen')),
            TextButton(
                onPressed: () => setState(() => _aendern = !_aendern), child: Text(_aendern ? 'Anleitung schließen' : z.eigenerGoogle ? 'Zugang ändern' : 'Eigenen Google-Zugang verwenden')),
          ]),
        ],
        if (kIsWeb && da)
          const Padding(
              padding: EdgeInsets.only(top: 8), child: Text('Im Browser und auf dem iPhone gilt die Anmeldung etwa eine Stunde.')),
      ]),
    );
  }
}
