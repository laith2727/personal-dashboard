import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/betrieb.dart';
import '../../services/apple_kalender.dart';
import '../../services/edge_api.dart';
import '../../services/google_direkt.dart';
import '../../services/konto_sitzung.dart';
import '../../services/ki.dart';
import '../../services/zugang.dart';
import '../../services/zugang_uebertragung.dart';

/// Eigene Schlüssel für KI, Instagram, YouTube und Google.
class Zugaenge extends StatefulWidget {
  const Zugaenge({super.key, this.ohneKnopf = false});

  /// In der Einrichtung speichert „Weiter“.
  final bool ohneKnopf;

  @override
  State<Zugaenge> createState() => ZugaengeState();
}

class ZugaengeState extends State<Zugaenge> {
  /// Schlüssel und Modell je KI-Anbieter, damit beim Umschalten nichts verloren geht.
  final _schluessel = {for (final a in KiAnbieter.alle) a.id: TextEditingController()};
  final _modell = {for (final a in KiAnbieter.alle) a.id: TextEditingController()};
  final _adresse = TextEditingController();
  String _anbieter = KiAnbieter.groq.id;
  bool _laedt = false;
  final _weitere = {
    for (final k in const [
      'cloud_adresse',
      'cloud_nutzer',
      'cloud_passwort',
      'apple_id',
      'apple_passwort',
      'apple_server',
      'google_web_id'
    ])
      k: TextEditingController()
  };
  final _ig = TextEditingController();
  final _gId = TextEditingController();
  final _gGeheim = TextEditingController();
  Zugang? _alt;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() {
    return Zugang.laden().then((z) {
      if (!mounted) return;
      setState(() {
        _alt = z;
        _anbieter = KiAnbieter.von(z.kiAnbieter).id;
        for (final a in KiAnbieter.alle) {
          _schluessel[a.id]!.text = z.kiSchluessel(a.id);
          _modell[a.id]!.text = z.kiModell(a.id);
        }
        _adresse.text = z.kiAdresse;
        for (final e in _weitere.entries) {
          e.value.text = z.werte[e.key] ?? '';
        }
        _ig.text = z.instagram;
        _gId.text = z.googleId;
        _gGeheim.text = z.googleGeheimnis;
      });
    });
  }

  @override
  void dispose() {
    for (final c in [..._schluessel.values, ..._modell.values, ..._weitere.values, _adresse]) {
      c.dispose();
    }
    _ig.dispose();
    _gId.dispose();
    _gGeheim.dispose();
    super.dispose();
  }

  /// Speichert ohne Meldung; tut nichts, solange die gespeicherten Werte noch nicht geladen sind.
  Future<void> speichern() async {
    if (_alt == null) return;
    // online: ein eingetragenes Token beim Weitergehen mit hinterlegen
    if (!Betrieb.lokal) await _hinterlege();
    await _speichern(melden: false);
  }

  Future<void> _speichern({bool melden = true}) async {
    final ig = Betrieb.lokal ? _ig.text.trim() : '';
    final z = (await Zugang.laden()).mit({
      'ki_anbieter': _anbieter,
      for (final a in KiAnbieter.alle) ...{
        a.id == 'groq' ? 'groq' : 'ki_schluessel_${a.id}': _schluessel[a.id]!.text.trim(),
        'ki_modell_${a.id}': _modell[a.id]!.text.trim(),
      },
      'ki_adresse': _adresse.text.trim(),
      for (final e in _weitere.entries) e.key: e.value.text.trim(),
      'instagram': ig,
      if (ig != _alt?.instagram) 'instagram_am': '',
      'google_id': _gId.text.trim(),
      'google_geheimnis': _gGeheim.text.trim(),
    });
    await Zugang.speichern(z);
    try {
      await KontoSitzung.sichern();
    } catch (_) {} // ohne Netz bleiben die Zugänge auf dem Gerät
    if (!mounted) return;
    setState(() => _alt = z);
    if (melden) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Zugänge gespeichert')));
    }
  }

  void _melde(Object e) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> _modellWaehlen() async {
    await _speichern();
    setState(() => _laedt = true);
    try {
      final liste = await Ki.modelle(await Zugang.laden());
      if (!mounted) return;
      if (liste.isEmpty) throw Exception('Der Anbieter hat keine Modelle gemeldet.');
      final wahl = await showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('Modell wählen'),
          children: [for (final m in liste) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, m), child: Text(m))],
        ),
      );
      if (wahl != null) {
        _modell[_anbieter]!.text = wahl;
        await _speichern();
      }
    } catch (e) {
      _melde(e);
    } finally {
      if (mounted) setState(() => _laedt = false);
    }
  }

  List<Widget> _ki() {
    final a = KiAnbieter.von(_anbieter);
    return [
      DropdownButtonFormField<String>(
        key: ValueKey(_anbieter),
        initialValue: _anbieter,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'KI-Anbieter für den Assistenten'),
        items: [for (final x in KiAnbieter.alle) DropdownMenuItem(value: x.id, child: Text(x.name))],
        onChanged: (v) => setState(() => _anbieter = v ?? _anbieter),
      ),
      const SizedBox(height: 8),
      Text(a.hinweis),
      const SizedBox(height: 12),
      if (a.id == 'eigen') ...[
        TextField(
            controller: _adresse,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(labelText: 'Adresse des Servers', hintText: 'http://localhost:11434/v1')),
        const SizedBox(height: 12),
      ],
      TextField(
          key: ValueKey('s${a.id}'),
          controller: _schluessel[a.id],
          obscureText: true,
          decoration:
              InputDecoration(labelText: a.id == 'eigen' ? 'Schlüssel (falls nötig)' : 'Schlüssel für ${a.name}')),
      _link(a.id == 'eigen' ? 'Ollama herunterladen' : 'Schlüssel erstellen', a.schluesselSeite),
      TextField(
          key: ValueKey('m${a.id}'),
          controller: _modell[a.id],
          decoration: InputDecoration(
              labelText: 'Modell',
              helperText: a.standardModell.isEmpty ? 'Bitte wählen' : 'Leer lassen für ${a.standardModell}',
              suffixIcon: _laedt
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
                  : IconButton(
                      tooltip: 'Modelle vom Anbieter laden', icon: const Icon(Icons.list), onPressed: _modellWaehlen))),
    ];
  }

  Future<void> _google(bool verbinden) async {
    await _speichern();
    try {
      if (verbinden) {
        await GoogleDirekt.anmelden();
      } else {
        await GoogleDirekt.trennen();
      }
      final z = await Zugang.laden();
      if (mounted) setState(() => _alt = z);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
      }
    }
  }

  Future<void> _verbinde(Future<void> Function() start) async {
    try {
      await _speichern(melden: false);
      await start();
    } catch (e) {
      _melde(e);
    }
  }

  /// Online: das Token geht an den Server und bleibt nicht im Browser liegen.
  Future<bool> _hinterlege() async {
    final token = _ig.text.trim();
    if (token.isEmpty) return false;
    final r = await EdgeApi.instagramToken(token);
    _ig.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Instagram @${r['konto'] ?? '?'} verbunden')));
    }
    return true;
  }

  Future<void> _tokenHinterlegen() async {
    try {
      if (!await _hinterlege()) throw Exception('Tragen Sie zuerst das Token ein.');
    } catch (e) {
      _melde(e);
    }
  }

  /// Verschlüsselt ins Konto legen oder von dort holen.
  Future<void> _uebertragen(bool senden) async {
    final c = TextEditingController();
    final wort = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(senden ? 'Schlüssel verschlüsselt ablegen' : 'Schlüssel holen'),
        content: SizedBox(
          width: 400,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(senden
                ? 'Wählen Sie eine Passphrase mit mindestens 8 Zeichen. Nur damit lassen sich die Schlüssel lesen.'
                : 'Geben Sie die Passphrase ein, mit der die Schlüssel abgelegt wurden.'),
            const SizedBox(height: 16),
            TextField(
                controller: c,
                obscureText: true,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Passphrase')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: Text(senden ? 'Ablegen' : 'Holen')),
        ],
      ),
    );
    if (wort == null || !mounted) return;
    final bote = ScaffoldMessenger.of(context);
    try {
      if (senden) {
        await _speichern(melden: false);
        await zugaengeAblegen(wort);
        bote.showSnackBar(
            const SnackBar(content: Text('Verschlüsselt abgelegt. Auf dem anderen Gerät „Schlüssel holen“ wählen.')));
      } else {
        await zugaengeHolen(wort);
        await _laden();
        bote.showSnackBar(const SnackBar(content: Text('Schlüssel übernommen')));
      }
    } catch (e) {
      _melde(e.toString().replaceFirst('FormatException: ', ''));
    }
  }

  bool _appleLaeuft = false;

  /// Meldet am Kalenderserver an und lässt den Kalender wählen, in den die App schreibt.
  Future<void> _appleVerbinden() async {
    setState(() => _appleLaeuft = true);
    try {
      final w = {
        for (final k in const ['apple_id', 'apple_passwort', 'apple_server']) k: _weitere[k]!.text.trim()
      };
      final liste = await AppleKalender().kalender(w['apple_server']!, w['apple_id']!, w['apple_passwort']!);
      if (!mounted) return;
      if (liste.isEmpty) throw Exception('In diesem Konto gibt es keinen Kalender für Termine.');
      final wahl = await showDialog<CalDavKalender>(
        context: context,
        builder: (ctx) => SimpleDialog(title: const Text('Kalender wählen'), children: [
          for (final k in liste) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, k), child: Text(k.name)),
        ]),
      );
      if (wahl == null) return;
      await _speichern(melden: false);
      final z = (await Zugang.laden()).mit({'apple_kalender': wahl.url, 'apple_kalender_name': wahl.name});
      await Zugang.speichern(z);
      if (mounted) setState(() => _alt = z);
      _melde('Kalender „${wahl.name}“ verbunden. Abgeglichen wird in der Kalenderansicht.');
    } catch (e) {
      _melde(e);
    } finally {
      if (mounted) setState(() => _appleLaeuft = false);
    }
  }

  Future<void> _appleTrennen() async {
    final z = (await Zugang.laden()).mit({'apple_kalender': '', 'apple_kalender_name': '', 'apple_passwort': ''});
    await Zugang.speichern(z);
    _weitere['apple_passwort']!.clear();
    if (mounted) setState(() => _alt = z);
  }

  Widget _link(String text, String url) => Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          icon: const Icon(Icons.open_in_new, size: 16),
          label: Text(text),
          onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
        ),
      );

  bool _igLaeuft = false;

  /// Lokale App: Token speichern und gleich abrufen, damit sofort zu sehen ist, ob es stimmt.
  Future<void> _instagramVerbinden() async {
    setState(() => _igLaeuft = true);
    try {
      if (_ig.text.trim().isEmpty) throw Exception('Fügen Sie zuerst Ihr Token ein.');
      await _speichern(melden: false);
      final r = await EdgeApi.instagramSync();
      _melde('Instagram @${r['konto'] ?? '?'} verbunden');
    } catch (e) {
      _melde(e);
    } finally {
      if (mounted) setState(() => _igLaeuft = false);
    }
  }

  /// Ein Dienst: zugeklappt steht nur der Name und ob er verbunden ist.
  Widget _dienst(String name, IconData icon, String stand, List<Widget> kinder, {bool offen = false}) => Card(
        margin: const EdgeInsets.only(bottom: 8),
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          key: ValueKey('dienst $name'),
          initiallyExpanded: offen,
          maintainState: true,
          leading: Icon(icon),
          title: Text(name),
          subtitle: Text(stand),
          shape: const Border(),
          collapsedShape: const Border(),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          children: kinder,
        ),
      );

  Widget _schritt(int n, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 24, child: Text('$n.')),
          Expanded(child: Text(text)),
        ]),
      );

  static String _stand(bool verbunden) => verbunden ? 'Verbunden' : 'Nicht verbunden';

  @override
  Widget build(BuildContext context) {
    final z = _alt ?? Zugang();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('Tippen Sie an, was Sie nutzen. Alles ist freiwillig.'),
      const SizedBox(height: 12),
      _dienst('Instagram', Icons.photo_camera_outlined, _stand(z.instagram.isNotEmpty), offen: true, [
        _schritt(1, 'Stellen Sie Ihr Instagram-Konto auf Business oder Creator.'),
        _schritt(2,
            'Öffnen Sie die Meta-Seite, legen Sie eine App mit „Instagram API“ an und tippen Sie auf „Token generieren“.'),
        _link('Meta-Seite öffnen', 'https://developers.facebook.com/apps/'),
        _schritt(3, 'Fügen Sie das Token hier ein.'),
        TextField(controller: _ig, obscureText: true, decoration: const InputDecoration(labelText: 'Instagram-Token')),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (Betrieb.lokal)
            FilledButton.tonal(
                onPressed: _igLaeuft ? null : _instagramVerbinden,
                child: Text(_igLaeuft ? 'Wird geprüft …' : 'Prüfen und verbinden'))
          else ...[
            FilledButton.tonal(onPressed: _tokenHinterlegen, child: const Text('Prüfen und verbinden')),
            if (!widget.ohneKnopf)
              OutlinedButton(
                  onPressed: () => _verbinde(EdgeApi.startMetaOAuth), child: const Text('Mit Meta anmelden')),
          ],
        ]),
      ]),
      _dienst('Google', Icons.cloud_outlined, Betrieb.lokal ? _stand(z.googleToken.isNotEmpty) : 'Kalender und Gmail', [
        if (Betrieb.lokal)
          const Padding(
              padding: EdgeInsets.only(bottom: 12), child: Text('Für Sicherung in Drive, Google-Kalender und Gmail.')),
        if (Betrieb.lokal && !kIsWeb) ...[
          TextField(
              controller: _gId, decoration: const InputDecoration(labelText: 'Google Client-ID (Kalender und Gmail)')),
          const SizedBox(height: 12),
          TextField(
              controller: _gGeheim,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Google Clientschlüssel')),
          const Text(
              'In der Google Cloud: Kalender- und Gmail-API (für Galerien auch die Drive-API) aktivieren, OAuth-Client vom Typ „Desktop-App“ anlegen.'),
          _link('Google Cloud öffnen', 'https://console.cloud.google.com/apis/credentials'),
          Align(
            alignment: Alignment.centerLeft,
            child: (_alt?.googleToken ?? '').isEmpty
                ? OutlinedButton.icon(
                    icon: const Icon(Icons.login),
                    label: const Text('Mit Google verbinden'),
                    onPressed: () => _google(true))
                : OutlinedButton.icon(
                    icon: const Icon(Icons.link_off),
                    label: Text('Google trennen (${_alt!.googleMail})'),
                    onPressed: () => _google(false)),
          ),
        ],
        if (Betrieb.lokal && kIsWeb) ...[
          TextField(
              controller: _weitere['google_web_id'],
              decoration: const InputDecoration(labelText: 'Google Client-ID (Webanwendung)')),
          const SizedBox(height: 8),
          SelectableText(
              'In der Google Cloud einen OAuth-Client vom Typ „Webanwendung“ anlegen. Autorisierter JavaScript-Ursprung: '
              '${Uri.base.origin}. Autorisierte Weiterleitungs-URI: ${GoogleDirekt.weiterleitungWeb}. '
              'Die Anmeldung gilt im Browser etwa eine Stunde; danach melden Sie sich mit einem Klick neu an.'),
          _link('Google Cloud öffnen', 'https://console.cloud.google.com/apis/credentials'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(
                icon: const Icon(Icons.login),
                label: Text((_alt?.googleToken ?? '').isEmpty
                    ? 'Mit Google verbinden'
                    : _alt!.googleMail.isEmpty
                        ? 'Neu anmelden'
                        : 'Neu anmelden (${_alt!.googleMail})'),
                onPressed: () => _google(true)),
            if ((_alt?.googleToken ?? '').isNotEmpty)
              TextButton(onPressed: () => _google(false), child: const Text('Trennen')),
          ]),
        ],
        if (!Betrieb.lokal && !widget.ohneKnopf)
          Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                  onPressed: () => _verbinde(EdgeApi.startGoogleOAuth), child: const Text('Google verbinden'))),
        if (!Betrieb.lokal && widget.ohneKnopf)
          const Text('Google verbinden Sie nach der Einrichtung unter „Einstellungen“, „Zugänge“.'),
      ]),
      if (!kIsWeb)
        _dienst('Apple-Kalender', Icons.event_outlined,
            z.appleKalender.isEmpty ? 'Nicht verbunden' : 'Verbunden: ${z.appleKalenderName}', [
          const Text(
              'Termine in beide Richtungen abgleichen. Nötig ist ein app-spezifisches Passwort, nicht Ihr Apple-Passwort. '
              'Andere Kalender wie Nextcloud oder Fastmail gehen mit deren CalDAV-Adresse.'),
          const SizedBox(height: 12),
          TextField(
              controller: _weitere['apple_id'],
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Apple-ID (E-Mail)')),
          const SizedBox(height: 12),
          TextField(
              controller: _weitere['apple_passwort'],
              obscureText: true,
              decoration: const InputDecoration(labelText: 'App-spezifisches Passwort')),
          _link('App-spezifisches Passwort erstellen', 'https://account.apple.com/account/manage'),
          TextField(
              controller: _weitere['apple_server'],
              keyboardType: TextInputType.url,
              decoration:
                  const InputDecoration(labelText: 'Server (leer lassen für iCloud)', hintText: AppleKalender.icloud)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            OutlinedButton.icon(
              icon: _appleLaeuft
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.event),
              label: Text(
                  (_alt?.appleKalender ?? '').isEmpty ? 'Verbinden und Kalender wählen' : 'Anderen Kalender wählen'),
              onPressed: _appleLaeuft ? null : _appleVerbinden,
            ),
            if ((_alt?.appleKalender ?? '').isNotEmpty) ...[
              Text('Verbunden: ${_alt!.appleKalenderName}'),
              TextButton(onPressed: _appleTrennen, child: const Text('Trennen')),
            ],
          ]),
        ]),
      _dienst('KI-Assistent', Icons.forum_outlined, 'Freiwillig', [
        if (!Betrieb.lokal)
          const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text('Ohne eigenen Schlüssel nutzt der Assistent den gemeinsamen Groq-Zugang mit Tagesgrenze.')),
        ..._ki(),
      ]),
      if (!kIsWeb)
        _dienst('Eigene Cloud für Galerien', Icons.photo_library_outlined,
            z.cloudAdresse.isEmpty ? 'Freiwillig' : 'Eingetragen', [
          const Text('Eigene Nextcloud oder ownCloud für Kundengalerien. Verwenden Sie ein App-Passwort.'),
          const SizedBox(height: 12),
          TextField(
              controller: _weitere['cloud_adresse'],
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(labelText: 'Cloud-Adresse (https)')),
          const SizedBox(height: 12),
          TextField(
              controller: _weitere['cloud_nutzer'],
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Cloud-Benutzername')),
          const SizedBox(height: 12),
          TextField(
              controller: _weitere['cloud_passwort'],
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Cloud-App-Passwort')),
        ]),
      _dienst('Auf andere Geräte übertragen', Icons.devices_outlined, 'Schlüssel verschlüsselt mitnehmen', [
        const Text(
            'Auf andere Geräte übertragen: Die Schlüssel werden mit Ihrer Passphrase verschlüsselt und mit Ihren Daten abgeglichen.'),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(
              icon: const Icon(Icons.lock_outline),
              label: const Text('Verschlüsselt ablegen'),
              onPressed: () => _uebertragen(true)),
          OutlinedButton.icon(
              icon: const Icon(Icons.download),
              label: const Text('Schlüssel holen'),
              onPressed: () => _uebertragen(false)),
        ]),
      ]),
      const SizedBox(height: 8),
      Text(
          Betrieb.lokal
              ? 'Die App spricht direkt mit dem Anbieter. Die Schlüssel bleiben auf diesem Gerät.'
              : 'KI-Schlüssel bleiben in diesem Browser.',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      const SizedBox(height: 12),
      if (!widget.ohneKnopf)
        Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonal(onPressed: () => _speichern(), child: const Text('Zugänge speichern'))),
    ]);
  }
}
