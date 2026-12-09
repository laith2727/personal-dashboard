import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/betrieb.dart';
import '../../models/customer.dart';
import '../../models/extra.dart';
import '../../models/profil.dart';
import '../../models/project.dart';
import '../../services/abgleich.dart';
import '../../services/galerie.dart';
import '../../services/google_direkt.dart';
import '../../services/google_drive.dart';
import '../../services/kundenlink.dart';
import '../../services/speicherziel.dart';
import '../../services/nextcloud.dart';
import '../../services/supabase_service.dart';
import '../../services/zugang.dart';
import '../widgets/confirm.dart';
import '../widgets/wischbar.dart';
import 'links_view.dart' show Link;

/// Galerielinks für Kunden: aus der eigenen Nextcloud erzeugt oder aus jeder anderen Cloud eingefügt.
/// Mit [kundeId] oder [projektId] zeigt die Liste nur deren Galerien und wird eingebettet.
class GalerieListe extends StatefulWidget {
  const GalerieListe({super.key, this.kundeId, this.projektId});

  final String? kundeId, projektId;

  @override
  State<GalerieListe> createState() => _GalerieListeState();
}

class _GalerieListeState extends State<GalerieListe> {
  static final _tag = DateFormat('dd.MM.yyyy');

  List<Extra>? _galerien;
  List<Customer> _kunden = [];
  List<Project> _projekte = [];
  Profil _profil = Profil();
  Zugang _zugang = Zugang();
  /// Kurze Links: null, solange noch nicht gewählt.
  bool? _kurz;

  /// Hochladen braucht direkten Zugriff auf die Cloud; im Browser verhindert das die Cloud selbst.
  bool get _kannLaden => !kIsWeb;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  void _melde(Object e) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', ''))));
  }

  Future<void> _laden() async {
    try {
      final r = await Future.wait([
        SupabaseService.getExtras('galerie'),
        SupabaseService.getCustomers(),
        SupabaseService.getProjects(),
        SupabaseService.getProfil(),
      ]);
      final z = await Zugang.laden();
      final kurz = (await SupabaseService.getExtras('kurzlink')).lastOrNull?.daten['an'] as bool?;
      if (!mounted) return;
      setState(() {
        _kurz = kurz;
        _galerien = (r[0] as List<Extra>)
            .where((g) =>
                (widget.kundeId == null ||
                    g.text('kunde_id') == widget.kundeId) &&
                (widget.projektId == null ||
                    g.text('projekt_id') == widget.projektId))
            .toList()
            .reversed
            .toList();
        _kunden = r[1] as List<Customer>;
        _projekte = r[2] as List<Project>;
        _profil = r[3] as Profil;
        _zugang = z;
      });
    } catch (e) {
      if (mounted) setState(() => _galerien = []);
      _melde(e);
    }
  }

  Customer? _kunde(String id) => _kunden.where((k) => k.id == id).firstOrNull;

  /// Die verbundenen Clouds, in die hochgeladen werden kann.
  Map<String, Speicherziel Function()> get _ziele => !_kannLaden ? {} : {
        if (_zugang.cloudPasswort.isNotEmpty) 'Nextcloud': () => Nextcloud(_zugang.cloudAdresse, _zugang.cloudNutzer, _zugang.cloudPasswort),
        if (_zugang.googleDrive) 'Google Drive': GoogleDrive.new,
      };

  Future<void> _verbindeDrive() async {
    if (_zugang.googleId.isEmpty || _zugang.googleGeheimnis.isEmpty) {
      return _melde('Tragen Sie zuerst unter Einstellungen, „Zugänge“, Client-ID und Clientschlüssel von Google ein. Die Anleitung steht in der Hilfe.');
    }
    try {
      _melde('Bitte melden Sie sich im Browser an und erlauben Sie den Zugriff auf Drive.');
      await GoogleDirekt.anmelden();
      await _laden();
      _melde(_zugang.googleDrive ? 'Google Drive verbunden' : 'Der Zugriff auf Drive wurde nicht erlaubt.');
    } catch (e) {
      _melde(e);
    }
  }

  String get _absender => [_profil.vorname, _profil.nachname].where((t) => (t ?? '').isNotEmpty).join(' ');

  // eine Adresse für alle Geräte: der API-Schlüssel ist auf genau diese beschränkt
  static const _seite = Betrieb.webAdresse;

  String _linkFuer(Extra g) => galerieLink(g, apiSchluessel: _zugang.googleApiSchluessel, seite: _seite, absender: _absender);

  /// API-Schlüssel hinterlegen, mit dem Drive-Galerien eine eigene Seite bekommen.
  Future<void> _galerieseite() async {
    final feld = TextEditingController(text: _zugang.googleApiSchluessel);
    final erlaubt = '$_seite/*';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eigene Galerieseite'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Ohne Schlüssel sieht der Kunde den Ordner in Google Drive. Mit Schlüssel bekommt jede Drive-Galerie eine eigene Seite.\n\n'
                  '1. Öffnen Sie in Ihrem Google-Cloud-Projekt „Anmeldedaten“ und wählen Sie „Anmeldedaten erstellen“, „API-Schlüssel“.\n'
                  '2. Beschränken Sie ihn auf „Websites“ und tragen Sie die Adresse unten ein.\n'
                  '3. Beschränken Sie ihn auf die „Google Drive API“.\n'
                  '4. Fügen Sie den Schlüssel hier ein. Er steht in den Links an Ihre Kunden, deshalb sind beide Beschränkungen wichtig.'),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                TextButton.icon(
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Anmeldedaten öffnen'),
                    onPressed: () => launchUrl(Uri.parse('https://console.cloud.google.com/apis/credentials'), mode: LaunchMode.externalApplication)),
                TextButton.icon(icon: const Icon(Icons.copy), label: Text(erlaubt), onPressed: () => Clipboard.setData(ClipboardData(text: erlaubt))),
              ]),
              const SizedBox(height: 8),
              TextField(controller: feld, autocorrect: false, decoration: const InputDecoration(labelText: 'API-Schlüssel')),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Speichern')),
        ],
      ),
    );
    if (ok != true) return;
    final wert = feld.text.trim();
    if (wert.isNotEmpty && !RegExp(r'^[\w-]+$').hasMatch(wert)) return _melde('Das ist kein API-Schlüssel. Kopieren Sie ihn ohne weitere Zeichen.');
    await Zugang.speichern((await Zugang.laden()).mit({'google_api_key': wert}));
    Abgleich.instance.jetzt();
    await _laden();
  }

  Future<void> _setzeKurz(bool an) async {
    final alt = (await SupabaseService.getExtras('kurzlink')).lastOrNull;
    await SupabaseService.saveExtra('kurzlink', {'an': an}, id: alt?.id ?? '');
    if (mounted) setState(() => _kurz = an);
  }

  /// Der Link, den der Kunde bekommt: die eigene Galerieseite auf Wunsch gekürzt.
  Future<String> _kundenLink(Extra g) async {
    final lang = _linkFuer(g);
    if (lang == g.text('link')) return lang; // Ordner- und Cloud-Links sind schon kurz
    if (!Kundenlink.moeglich) return lang;
    if (g.text('kurz_von') == lang && g.text('kurz').startsWith(Betrieb.webAdresse)) return g.text('kurz');
    if (_kurz == null) {
      final ja = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Kurze Links verwenden?'),
          content: const Text('Der Link zur Galerieseite ist lang. Für einen kurzen Link speichert die App ihn auf dem Server dieser App; darin stehen die Ordnerkennung, Ihr API-Schlüssel, Titel und Ihr Name. Sie können das später unter „Speicher und Einstellungen“ ändern.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Lange Links behalten')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Kurze Links verwenden')),
          ],
        ),
      );
      if (ja == null) return lang;
      await _setzeKurz(ja);
    }
    if (_kurz != true) return lang;
    try {
      final kurz = await Kundenlink.galerie(g.id, Uri.parse(lang).fragment);
      await SupabaseService.saveExtra('galerie', {...g.daten, 'kurz': kurz, 'kurz_von': lang}, id: g.id);
      await _laden();
      return kurz;
    } catch (_) {
      _melde('Der Link ließ sich gerade nicht kürzen. Verwendet wird der lange Link.');
      return lang;
    }
  }

  Future<void> _verbinden() async {
    final adresse = TextEditingController(text: _zugang.cloudAdresse);
    final nutzer = TextEditingController(text: _zugang.cloudNutzer);
    final passwort = TextEditingController(text: _zugang.cloudPasswort);
    final wahl = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nextcloud verbinden'),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text(
                  'Nextcloud oder ownCloud. Erzeugen Sie dort unter „Sicherheit“ ein App-Passwort; Ihr normales Passwort brauchen Sie nicht. Es bleibt auf diesem Gerät.'),
              const SizedBox(height: 12),
              TextField(
                  controller: adresse,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                      labelText: 'Adresse',
                      hintText: 'https://cloud.beispiel.de')),
              const SizedBox(height: 12),
              TextField(
                  controller: nutzer,
                  autocorrect: false,
                  decoration: const InputDecoration(labelText: 'Benutzername')),
              const SizedBox(height: 12),
              TextField(
                  controller: passwort,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'App-Passwort')),
            ]),
          ),
        ),
        actions: [
          if (_zugang.cloudPasswort.isNotEmpty)
            TextButton(
                onPressed: () => Navigator.pop(ctx, 'weg'),
                child: const Text('Trennen')),
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Abbrechen')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, 'ok'),
              child: const Text('Prüfen und verbinden')),
        ],
      ),
    );
    if (wahl == null) return;
    try {
      var werte = {
        'cloud_adresse': '',
        'cloud_nutzer': '',
        'cloud_passwort': ''
      };
      if (wahl == 'ok') {
        final c =
            Nextcloud(adresse.text, nutzer.text.trim(), passwort.text.trim());
        await c.teste();
        werte = {
          'cloud_adresse': c.basis,
          'cloud_nutzer': c.nutzer,
          'cloud_passwort': c.passwort
        };
      }
      await Zugang.speichern((await Zugang.laden()).mit(werte));
      _melde(wahl == 'ok' ? 'Cloud verbunden' : 'Cloud getrennt');
      await _laden();
    } catch (e) {
      _melde(e);
    }
  }

  Future<void> _bearbeiten([Extra? g]) async {
    final gespeichert = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _GalerieDialog(
        galerie: g,
        kunden: _kunden,
        projekte: _projekte,
        vorKunde: widget.kundeId ??
            _projekte
                .where((p) => p.id == widget.projektId)
                .firstOrNull
                ?.kundeId,
        vorProjekt: widget.projektId,
        ziele: _ziele,
      ),
    );
    if (gespeichert == true) await _laden();
  }

  Future<void> _kopieren(String text, String meldung) async {
    await Clipboard.setData(ClipboardData(text: text));
    _melde(meldung);
  }

  Future<void> _aktion(String a, Extra g) async {
    final k = _kunde(g.text('kunde_id'));
    try {
      final link = const {'link', 'text', 'mail'}.contains(a) ? await _kundenLink(g) : '';
      if (!mounted) return;
      final text = galerieNachricht(g, k, _absender, link.isEmpty ? _linkFuer(g) : link);
      switch (a) {
        case 'link':
          await _kopieren(link, 'Link kopiert');
        case 'text':
          await _kopieren(text, 'Nachricht kopiert');
        case 'mail':
          final u = Uri(
              scheme: 'mailto',
              path: k?.email ?? '',
              query:
                  'subject=${Uri.encodeComponent('Ihre Galerie: ${g.text('titel')}')}&body=${Uri.encodeComponent(text)}');
          if (!await launchUrl(u))
            await _kopieren(
                text, 'Kein Mailprogramm gefunden. Die Nachricht ist kopiert.');
        case 'edit':
          await _bearbeiten(g);
        case 'del':
          final cloud = g.text('freigabe').isNotEmpty;
          if (!await confirmDelete(context, 'Galerie löschen?',
              hint: cloud
                  ? 'Der Link wird in der Cloud gesperrt. Die Dateien bleiben dort.'
                  : 'Nur der Eintrag in der App wird entfernt, der Link in Ihrer Cloud bleibt gültig.')) {
            return;
          }
          if (cloud) {
            final name = g.text('freigabe').startsWith(GoogleDrive.kennung) ? 'Google Drive' : 'Nextcloud';
            final ziel = _ziele[name];
            if (ziel == null) throw Exception('Verbinden Sie auf diesem Gerät $name, damit der Link gesperrt werden kann.');
            await ziel().sperre(g.text('freigabe'));
          }
          await SupabaseService.deleteExtra(g.id);
          if (Kundenlink.moeglich) {
            try {
              await Kundenlink.zurueckziehen('galerie', g.id);
            } catch (_) {} // der Ordner ist schon gesperrt, der kurze Link führt dann ins Leere
          }
          await _laden();
      }
    } catch (e) {
      _melde(e);
    }
  }

  bool get _ganzeSeite => widget.kundeId == null && widget.projektId == null;
  bool get _driveDa => _zugang.googleDrive;
  bool get _seiteDa => _zugang.googleApiSchluessel.isNotEmpty;
  bool get _cloudDa => _zugang.cloudPasswort.isNotEmpty;

  /// Auf iPhone und im Browser wird nicht hochgeladen; dort geht es nur um die Galerieseite.
  bool get _einrichtenOffen => _kannLaden ? (!_driveDa && !_cloudDa) || (_driveDa && !_seiteDa) : !_seiteDa;

  Widget _schritt(int nr, bool fertig, String titel, String text, String knopf, VoidCallback? tue) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: fertig ? scheme.primary : scheme.surfaceContainerHighest,
          foregroundColor: fertig ? scheme.onPrimary : scheme.onSurface,
          child: fertig ? const Icon(Icons.check, size: 16) : Text('$nr'),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(titel, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(text, style: TextStyle(color: scheme.onSurfaceVariant)),
            if (!fertig && tue != null) ...[const SizedBox(height: 8), FilledButton.tonal(onPressed: tue, child: Text(knopf))],
          ]),
        ),
      ]),
    );
  }

  Widget _einrichten() => Card(
        margin: const EdgeInsets.only(bottom: 16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Einmal einrichten', style: Theme.of(context).textTheme.titleMedium),
            _schritt(
                1,
                _driveDa || _cloudDa,
                'Speicher verbinden',
                _kannLaden
                    ? 'Mit Ihrem Google Drive laden Sie Fotos und Videos direkt aus der App hoch.'
                    : 'Hochladen geht in der installierten App auf Mac, Windows und Android.',
                'Google Drive verbinden',
                _kannLaden ? _verbindeDrive : null),
            _schritt(
                2,
                _seiteDa,
                'Eigene Seite für Ihre Kunden (freiwillig)',
                'Ihr Kunde sieht dann eine schöne Galerie statt eines Ordners in Google Drive.',
                'Seite einrichten',
                _driveDa || !_kannLaden ? _galerieseite : null),
          ]),
        ),
      );

  Widget _speicherEinstellungen() => ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: const Text('Speicher und Einstellungen'),
        children: [
          if (_kannLaden)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.add_to_drive),
              title: const Text('Google Drive'),
              subtitle: Text(_driveDa ? 'Verbunden: ${_zugang.googleMail}' : 'Nicht verbunden'),
              trailing: _driveDa ? null : TextButton(onPressed: _verbindeDrive, child: const Text('Verbinden')),
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.web_outlined),
            title: const Text('Eigene Seite für Kunden'),
            subtitle: Text(_seiteDa ? 'Eingerichtet' : 'Nicht eingerichtet'),
            trailing: TextButton(onPressed: _galerieseite, child: Text(_seiteDa ? 'Ändern' : 'Einrichten')),
          ),
          if (_seiteDa)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.link),
              title: const Text('Kurze Links'),
              subtitle: const Text('Der lange Link wird dafür auf dem Server dieser App gespeichert.'),
              value: _kurz == true,
              onChanged: _setzeKurz,
            ),
          if (_kannLaden)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.cloud_outlined),
              title: const Text('Nextcloud (statt Google Drive)'),
              subtitle: Text(_cloudDa ? 'Verbunden: ${Uri.tryParse(_zugang.cloudAdresse)?.host ?? ''}' : 'Nicht verbunden'),
              trailing: TextButton(onPressed: _verbinden, child: Text(_cloudDa ? 'Ändern' : 'Verbinden')),
            ),
        ],
      );

  Widget _karte(Extra g) {
    final leise = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
    Future<void> oeffnen() async {
      final a = Link.adresse(_linkFuer(g));
      if (a == null || !await launchUrl(Uri.parse(a), mode: LaunchMode.externalApplication)) {
        _melde('Der Link konnte nicht geöffnet werden.');
      }
    }

    return Wischbar(
      key: ValueKey(g.id),
      rand: const EdgeInsets.only(bottom: 8),
      aktionen: [
        WischAktion('Bearbeiten', Icons.edit_outlined, () => _aktion('edit', g)),
        WischAktion.loeschen(() => _aktion('del', g)),
      ],
      child: Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(g.text('titel'), style: Theme.of(context).textTheme.titleMedium),
                  Text(
                      [
                        _kunde(g.text('kunde_id'))?.name ?? 'Ohne Kunde',
                        if (g.zahl('anzahl') > 0) '${g.zahl('anzahl')} Dateien',
                        if (galerieAbgelaufen(g, DateTime.now()))
                          'abgelaufen'
                        else if (DateTime.tryParse(g.text('ablauf')) != null)
                          'bis ${_tag.format(DateTime.parse(g.text('ablauf')))}',
                        if (g.text('passwort').isNotEmpty) 'mit Passwort',
                      ].join(' · '),
                      style: leise),
                ]),
              ),
              PopupMenuButton<String>(
                tooltip: 'Mehr',
                onSelected: (a) => _aktion(a, g),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'text', child: Text('Nachricht kopieren')),
                  PopupMenuItem(value: 'edit', child: Text('Bearbeiten')),
                  PopupMenuItem(value: 'del', child: Text('Löschen')),
                ],
              ),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.tonalIcon(onPressed: () => _aktion('mail', g), icon: const Icon(Icons.send_outlined), label: const Text('An Kunden senden')),
              TextButton.icon(onPressed: () => _aktion('link', g), icon: const Icon(Icons.link), label: const Text('Link kopieren')),
              TextButton.icon(onPressed: oeffnen, icon: const Icon(Icons.open_in_new), label: const Text('Ansehen')),
              if (_driveDa && _kannLaden && g.text('freigabe').startsWith(GoogleDrive.kennung))
                TextButton.icon(onPressed: () => _aktion('edit', g), icon: const Icon(Icons.add_photo_alternate_outlined), label: const Text('Fotos hinzufügen')),
            ]),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final leise = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final l = _galerien;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_ganzeSeite) ...[
        Text('Fotos hochladen, Link an den Kunden senden. Fertig.', style: leise),
        const SizedBox(height: 16),
        if (l != null && _einrichtenOffen) _einrichten(),
      ],
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.icon(
            onPressed: l == null ? null : _bearbeiten,
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: const Text('Neue Galerie')),
      ),
      if (!_ganzeSeite && _kannLaden && !_driveDa && !_cloudDa)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
              onPressed: () async {
                await Navigator.pushNamed(context, '/galerien');
                await _laden();
              },
              child: const Text('Zum direkten Hochladen einmal einrichten')),
        ),
      const SizedBox(height: 12),
      if (l == null) const LinearProgressIndicator(),
      if (l != null && l.isEmpty) Text('Noch keine Galerie.', style: leise),
      for (final g in l ?? const <Extra>[]) _karte(g),
      if (_ganzeSeite) ...[const SizedBox(height: 8), _speicherEinstellungen()],
    ]);
  }
}

class GalerienView extends StatelessWidget {
  const GalerienView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Galerien')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
                padding: const EdgeInsets.all(16),
                children: const [GalerieListe()]),
          ),
        ),
      );
}

class _GalerieDialog extends StatefulWidget {
  const _GalerieDialog(
      {this.galerie,
      required this.kunden,
      required this.projekte,
      this.vorKunde,
      this.vorProjekt,
      this.ziele = const {}});

  final Extra? galerie;
  final List<Customer> kunden;
  final List<Project> projekte;
  final String? vorKunde, vorProjekt;

  /// Leer, wenn keine Cloud verbunden ist.
  final Map<String, Speicherziel Function()> ziele;

  @override
  State<_GalerieDialog> createState() => _GalerieDialogState();
}

class _GalerieDialogState extends State<_GalerieDialog> {
  late final _titel =
      TextEditingController(text: widget.galerie?.text('titel') ?? '');
  late final _link =
      TextEditingController(text: widget.galerie?.text('link') ?? '');
  late final _passwort =
      TextEditingController(text: widget.galerie?.text('passwort') ?? '');
  late String? _kunde = _wert(
      widget.galerie?.text('kunde_id') ?? widget.vorKunde,
      widget.kunden.map((k) => k.id));
  late String? _projekt = _wert(
      widget.galerie?.text('projekt_id') ?? widget.vorProjekt,
      widget.projekte.map((p) => p.id));
  late DateTime? _ablauf =
      DateTime.tryParse(widget.galerie?.text('ablauf') ?? '');
  List<PlatformFile> _dateien = [];
  String? _stand, _fehler;

  late String _ziel = _nachladen ? 'Google Drive' : widget.ziele.keys.firstOrNull ?? '';

  bool get _neuMitCloud => widget.galerie == null && widget.ziele.isNotEmpty;

  /// Eine vorhandene Drive-Galerie, in die weitere Dateien können.
  bool get _nachladen =>
      (widget.galerie?.text('freigabe') ?? '').startsWith(GoogleDrive.kennung) && widget.ziele.containsKey('Google Drive');
  bool get _driveUpload => _dateien.isNotEmpty && _ziel == 'Google Drive';

  static String? _wert(String? id, Iterable<String> vorhanden) =>
      vorhanden.contains(id) ? id : null;

  @override
  void dispose() {
    _titel.dispose();
    _link.dispose();
    _passwort.dispose();
    super.dispose();
  }

  Future<void> _waehlen() async {
    final r = await FilePicker.platform
        .pickFiles(allowMultiple: true, withReadStream: true);
    if (r != null && mounted) setState(() => _dateien = r.files);
  }

  void _zufall() {
    // ohne leicht verwechselbare Zeichen
    const z = 'abcdefghjkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    setState(() => _passwort.text =
        List.generate(12, (_) => z[r.nextInt(z.length)]).join());
  }

  Future<void> _speichern() async {
    var titel = _titel.text.trim();
    // ohne eigenen Titel heißt die Galerie wie der Kunde
    if (titel.isEmpty) titel = widget.kunden.where((k) => k.id == _kunde).firstOrNull?.name ?? '';
    if (titel.isEmpty)
      return setState(() => _fehler = 'Bitte geben Sie einen Titel ein oder wählen Sie einen Kunden.');
    var link = _link.text.trim();
    var freigabe = widget.galerie?.text('freigabe') ?? '';
    var anzahl = widget.galerie?.zahl('anzahl') ?? 0;
    final laden = (_neuMitCloud || _nachladen) && _dateien.isNotEmpty;
    if (!laden) {
      final a = Link.adresse(link);
      if (a == null)
        return setState(() => _fehler =
            _neuMitCloud
                ? 'Wählen Sie Dateien oder fügen Sie einen Link ein.'
                : 'Bitte den Galerielink einfügen.');
      link = a;
    }
    setState(() {
      _fehler = null;
      _stand = 'Speichern …';
    });
    try {
      if (laden) {
        final c = widget.ziele[_ziel]!();
        final ordner = _nachladen
            ? freigabe.substring(GoogleDrive.kennung.length)
            : await c.galerieOrdner(titel, DateTime.now());
        for (var i = 0; i < _dateien.length; i++) {
          final d = _dateien[i];
          if (mounted)
            setState(() =>
                _stand = 'Lade ${i + 1} von ${_dateien.length}: ${d.name}');
          await c.lade(ordner, d.name, d.readStream!, d.size);
        }
        if (_nachladen) {
          anzahl += _dateien.length;
        } else {
          (link, freigabe) = await c.teile(ordner, passwort: _driveUpload ? '' : _passwort.text.trim(), ablauf: _driveUpload ? null : _ablauf);
          anzahl = _dateien.length;
        }
      }
      await SupabaseService.saveExtra(
          'galerie',
          {
            'titel': titel,
            'link': link,
            'passwort': laden && _ziel == 'Google Drive' ? '' : _passwort.text.trim(),
            'ablauf': laden && _ziel == 'Google Drive' ? '' : _ablauf?.toIso8601String().substring(0, 10) ?? '',
            'kunde_id': _kunde ?? '',
            'projekt_id': _projekt ?? '',
            'freigabe': freigabe,
            'anzahl': anzahl,
          },
          id: widget.galerie?.id ?? '');
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      // ein schon gelesener Dateistrom lässt sich nicht erneut senden
      if (mounted) {
        setState(() {
          _stand = null;
          _dateien = [];
          _fehler =
              '${e.toString().replaceFirst('Exception: ', '')} Bitte die Dateien erneut wählen.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final laeuft = _stand != null;
    // Passwort und Ablauf eines Cloud-Links ändert die App nicht nachträglich
    final fest = (widget.galerie?.text('freigabe') ?? '').isNotEmpty;
    return AlertDialog(
      title:
          Text(widget.galerie == null ? 'Neue Galerie' : 'Galerie bearbeiten'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                    controller: _titel,
                    enabled: !laeuft,
                    decoration: const InputDecoration(labelText: 'Titel')),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  initialValue: _kunde,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Kunde'),
                  items: [
                    const DropdownMenuItem(
                        value: null, child: Text('– kein Kunde –')),
                    for (final k in widget.kunden)
                      DropdownMenuItem(value: k.id, child: Text(k.name))
                  ],
                  onChanged: laeuft ? null : (v) => _kunde = v,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  initialValue: _projekt,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Projekt'),
                  items: [
                    const DropdownMenuItem(
                        value: null, child: Text('– kein Projekt –')),
                    for (final p in widget.projekte)
                      DropdownMenuItem(value: p.id, child: Text(p.titel))
                  ],
                  onChanged: laeuft ? null : (v) => _projekt = v,
                ),
                const SizedBox(height: 12),
                if (widget.galerie == null && widget.ziele.isEmpty)
                  const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text('Fügen Sie den Freigabelink aus Ihrer Cloud ein. Zum Hochladen aus der App verbinden Sie unter „Galerien“ zuerst Google Drive.')),
                if (_neuMitCloud || _nachladen) ...[
                  if (_neuMitCloud && widget.ziele.length > 1) ...[
                    SegmentedButton<String>(
                      segments: [for (final n in widget.ziele.keys) ButtonSegment(value: n, label: Text(n))],
                      selected: {_ziel},
                      onSelectionChanged: laeuft ? null : (v) => setState(() => _ziel = v.first),
                    ),
                    const SizedBox(height: 12),
                  ],
                  OutlinedButton.icon(
                      onPressed: laeuft ? null : _waehlen,
                      icon: const Icon(Icons.upload_file),
                      label: Text(_dateien.isEmpty
                          ? (_nachladen ? 'Weitere Dateien hinzufügen' : 'Dateien zu $_ziel laden')
                          : '${_dateien.length} Dateien gewählt')),
                  const SizedBox(height: 12),
                ],
                if (_dateien.isEmpty)
                  TextField(
                      controller: _link,
                      enabled: !laeuft && !fest,
                      keyboardType: TextInputType.url,
                      decoration: InputDecoration(
                          labelText: _neuMitCloud
                              ? 'Oder vorhandenen Link einfügen'
                              : 'Galerielink aus Ihrer Cloud')),
                if (!_driveUpload) ...[
                const SizedBox(height: 12),
                TextField(
                    controller: _passwort,
                    enabled: !laeuft && !fest,
                    decoration: InputDecoration(
                        labelText: 'Passwort der Galerie (optional)',
                        suffixIcon: _dateien.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Passwort erzeugen',
                                icon: const Icon(Icons.casino_outlined),
                                onPressed: _zufall))),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.event_busy_outlined),
                  label: Text(_ablauf == null
                      ? 'Ablaufdatum (optional)'
                      : 'Gültig bis ${DateFormat('dd.MM.yyyy').format(_ablauf!)}'),
                  onPressed: laeuft || fest
                      ? null
                      : () async {
                          final morgen =
                              DateTime.now().add(const Duration(days: 1));
                          final d = await showDatePicker(
                              context: context,
                              initialDate:
                                  DateTime.now().add(const Duration(days: 30)),
                              firstDate: morgen,
                              lastDate: DateTime(2100));
                          if (d != null && mounted) setState(() => _ablauf = d);
                        },
                ),
                ],
                if (_driveUpload)
                  const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text('Wer den Link hat, kann die Galerie ansehen und herunterladen.')),
                if (fest)
                  const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                          'Link, Passwort und Ablauf stammen aus der Cloud. Für andere Werte legen Sie eine neue Galerie an.')),
                if (laeuft) ...[
                  const SizedBox(height: 16),
                  const LinearProgressIndicator(),
                  const SizedBox(height: 8),
                  Text(_stand!)
                ],
                if (_fehler != null)
                  Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(_fehler!,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error))),
              ]),
        ),
      ),
      actions: [
        TextButton(
            onPressed: laeuft ? null : () => Navigator.pop(context),
            child: const Text('Abbrechen')),
        FilledButton(
            onPressed: laeuft ? null : _speichern,
            child: const Text('Speichern')),
      ],
    );
  }
}
