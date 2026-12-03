import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/logo_feld.dart';
import '../widgets/unterschrift_feld.dart';
import '../../config/betrieb.dart';
import '../../models/profil.dart';
import '../../services/supabase_service.dart';
import '../shell/app_shell.dart';
import '../widgets/abgleich_karte.dart';
import '../widgets/erinnerung_schalter.dart';
import '../widgets/kalkulation_formular.dart';
import '../widgets/zugaenge.dart';
import '../../services/erinnerungen.dart';
import '../../services/konto_sitzung.dart';
import '../widgets/sicherung_dialoge.dart';

/// Zeigt vor dem ersten Gebrauch die Einrichtung, danach [child].
class EinrichtungsGate extends StatefulWidget {
  const EinrichtungsGate({super.key, required this.child});

  final Widget child;

  /// Nutzer, für den die Einrichtung schon geprüft ist (spart eine Abfrage je Seitenwechsel).
  static String? fertigFuer;

  @override
  State<EinrichtungsGate> createState() => _EinrichtungsGateState();
}

class _EinrichtungsGateState extends State<EinrichtungsGate> {
  Profil? _profil;
  Object? _fehler;

  bool get _fertig =>
      EinrichtungsGate.fertigFuer == SupabaseService.currentUser?.id;

  @override
  void initState() {
    super.initState();
    if (!_fertig) _pruefen();
  }

  Future<void> _pruefen() async {
    setState(() => _fehler = null);
    try {
      await KontoSitzung.bereit;
      final p = await SupabaseService.getProfil();
      if (!mounted) return;
      setState(() {
        if (p.eingerichtet)
          EinrichtungsGate.fertigFuer = SupabaseService.currentUser?.id;
        _profil = p;
      });
    } catch (e) {
      if (mounted) setState(() => _fehler = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_fertig) return widget.child;
    // Bei einem Ladefehler nie den Assistenten zeigen: er würde vorhandene Angaben überschreiben
    if (_fehler != null) {
      return Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Ihr Profil konnte nicht geladen werden.\n$_fehler',
                textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
                onPressed: _pruefen, child: const Text('Erneut versuchen')),
          ]),
        ),
      );
    }
    final p = _profil;
    if (p == null)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return EinrichtungView(
      profil: p,
      onFertig: () => setState(
          () => EinrichtungsGate.fertigFuer = SupabaseService.currentUser?.id),
      onNeuPruefen: _pruefen,
    );
  }
}

class EinrichtungView extends StatefulWidget {
  const EinrichtungView(
      {super.key,
      required this.profil,
      required this.onFertig,
      required this.onNeuPruefen});

  final Profil profil;
  final VoidCallback onFertig;
  final VoidCallback onNeuPruefen;

  @override
  State<EinrichtungView> createState() => _EinrichtungViewState();
}

class _EinrichtungViewState extends State<EinrichtungView> {
  static const _taetigkeiten = {
    'foto': ('Fotografie', 'Shootings, Porträts, Hochzeiten, Produkte'),
    'video': ('Videografie', 'Drehs, Schnitt, Imagefilme, Reels'),
    'foto_video': ('Foto und Video', 'Beides aus einer Hand'),
    'content': (
      'Content und Social Media',
      'Inhalte, Reichweite und Social Media'
    ),
  };
  static final _titel = [
    'Bevor es losgeht',
    'Wie heißen Sie?',
    'Was machen Sie?',
    'Angaben für Rechnungen',
    'Kosten und Preise',
    'Ihre Zugänge',
    if (Betrieb.lokal) 'Speicherort und Geräte',
  ];
  static final _texte = [
    'Bitte lesen Sie kurz, wo Ihre Daten liegen und was Sie selbst tun müssen.',
    'So begrüßen wir Sie, und Ihr Name steht auf Angeboten und Verträgen.',
    'Das hilft beim Einordnen. Sie können es jederzeit ändern.',
    'Diese Angaben stehen auf Angeboten, Rechnungen und in der E-Rechnung.',
    'Je genauer Ihre Angaben, desto verlässlicher der Tages- und Stundensatz. Was Sie noch nicht wissen, lassen Sie leer.',
    'Instagram, Google, Kalender und auf Wunsch KI. Alles ist freiwillig; tippen Sie an, was Sie nutzen.',
    if (Betrieb.lokal) 'Zum Schluss: Wo Ihre Daten zusätzlich liegen sollen, damit alle Geräte denselben Stand haben.',
  ];
  final _kalkulation = GlobalKey<KalkulationFormularState>();
  final _zugaenge = GlobalKey<ZugaengeState>();

  final _form = GlobalKey<FormState>();
  int _schritt = 0;
  bool _gelesen = false;
  bool _speichert = false;
  late String? _taetigkeit = widget.profil.taetigkeit;
  late bool _klein = widget.profil.kleinunternehmer;
  late final Map<String, TextEditingController> _f = {
    'vorname': TextEditingController(text: widget.profil.vorname),
    'nachname': TextEditingController(text: widget.profil.nachname),
    'firma': TextEditingController(text: widget.profil.firmenname),
    'inhaber': TextEditingController(text: widget.profil.inhaber),
    'adresse': TextEditingController(text: widget.profil.adresse),
    'ort': TextEditingController(text: widget.profil.plzOrt),
    'email': TextEditingController(
        text: widget.profil.email ?? SupabaseService.currentUser?.email),
    'telefon': TextEditingController(text: widget.profil.telefon),
    'steuer': TextEditingController(text: widget.profil.steuernummer),
    'iban': TextEditingController(text: widget.profil.iban),
    'bic': TextEditingController(text: widget.profil.bic),
    'ustid': TextEditingController(text: widget.profil.ustId),
    'prefix': TextEditingController(text: widget.profil.rechnungsPrefix),
  };

  @override
  void dispose() {
    for (final c in _f.values) {
      c.dispose();
    }
    super.dispose();
  }

  String? _wert(String k) =>
      _f[k]!.text.trim().isEmpty ? null : _f[k]!.text.trim();

  /// Kalkulation und Zugänge beim Verlassen ihres Schritts speichern.
  Future<bool> _sichern() async {
    try {
      await _kalkulation.currentState?.speichern();
      await _zugaenge.currentState?.speichern();
      return true;
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Speichern fehlgeschlagen: $e')));
      return false;
    }
  }

  Future<void> _weiter() async {
    if (!(_form.currentState?.validate() ?? true)) return;
    if (!await _sichern()) return;
    if (_schritt < _titel.length - 1) {
      setState(() => _schritt++);
      return;
    }
    setState(() => _speichert = true);
    final p = widget.profil;
    final name =
        [_wert('vorname'), _wert('nachname')].whereType<String>().join(' ');
    try {
      await SupabaseService.saveProfil(Profil(
        userId: p.userId,
        plan: p.plan,
        vorname: _wert('vorname'),
        nachname: _wert('nachname'),
        taetigkeit: _taetigkeit,
        eingerichtet: true,
        firmenname: _wert('firma'),
        inhaber: _wert('inhaber') ?? name,
        adresse: _wert('adresse'),
        plzOrt: _wert('ort'),
        email: _wert('email'),
        telefon: _wert('telefon'),
        steuernummer: _wert('steuer'),
        ustId: _wert('ustid'),
        iban: _wert('iban'),
        bic: _wert('bic'),
        kleinunternehmer: _klein,
        rechnungsPrefix: _wert('prefix') ?? 'R',
      ));
      widget.onFertig();
    } catch (e) {
      if (!mounted) return;
      setState(() => _speichert = false);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Speichern fehlgeschlagen: $e')));
    }
  }

  /// Die frühere Version mit Konto liegt unter /konto/; von dort kommen die Daten als Datei.
  Future<void> _fruehesKonto() async {
    final oeffnen = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Daten aus dem Konto übernehmen'),
        content: const Text('1. Öffnen Sie das frühere Konto und melden Sie sich an.\n'
            '2. Wählen Sie unter „Einstellungen“, „Daten“, „Daten exportieren“.\n'
            '3. Kommen Sie hierher zurück und wählen Sie „Aus einer Sicherung wiederherstellen“.\n\n'
            'Ihr Konto bleibt dabei unverändert.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Schließen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Früheres Konto öffnen')),
        ],
      ),
    );
    if (oeffnen == true) await launchUrl(Uri.base.resolve('/konto/'), webOnlyWindowName: '_blank');
  }

  Future<void> _anderesGeraet() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar:
              AppBar(title: const Text('Von einem anderen Gerät übernehmen')),
          body: const Center(
            child: SizedBox(
                width: 560,
                child: SingleChildScrollView(
                    padding: EdgeInsets.all(24), child: AbgleichKarte())),
          ),
        ),
      ),
    );
    widget.onNeuPruefen();
  }

  Widget _feld(String k, String label,
          {bool pflicht = false, bool zuerst = false, TextInputType? art}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: _f[k],
          autofocus: zuerst,
          keyboardType: art,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: label),
          validator: pflicht
              ? (v) => (v ?? '').trim().isEmpty ? 'Bitte ausfüllen' : null
              : null,
        ),
      );

  static const _hinweiseLokal = [
    (
      Icons.computer,
      'Ihre Daten bleiben bei Ihnen',
      'Alles wird auf diesem Gerät gespeichert. Es gibt kein Konto bei uns, und wir erhalten keine Daten.'
    ),
    (
      Icons.save_alt,
      'Sichern ist Ihre Aufgabe',
      'Geht das Gerät verloren oder wird die App entfernt, sind die Daten weg. Sichern Sie regelmäßig unter Einstellungen, oder richten Sie den Abgleich ein.'
    ),
    (
      Icons.groups_outlined,
      'Daten Ihrer Kunden',
      'Für die Angaben über andere Personen sind Sie nach dem Datenschutzrecht selbst verantwortlich.'
    ),
    (
      Icons.info_outline,
      'Ohne Gewähr',
      'Die App ist kostenlos und Open Source (AGPL-3.0). Rechnungen und Verträge ersetzen keine Steuer- oder Rechtsberatung.'
    ),
  ];
  static const _hinweiseOnline = [
    (
      Icons.cloud_outlined,
      'Wo Ihre Daten liegen',
      'In Ihrem Konto auf Servern von Supabase in der EU. Nur Sie sehen sie nach der Anmeldung.'
    ),
    (
      Icons.delete_outline,
      'Jederzeit löschbar',
      'Unter Einstellungen können Sie alle Daten herunterladen oder Ihr Konto vollständig löschen.'
    ),
    (
      Icons.groups_outlined,
      'Daten Ihrer Kunden',
      'Für die Angaben über andere Personen sind Sie nach dem Datenschutzrecht selbst verantwortlich.'
    ),
    (
      Icons.info_outline,
      'Ohne Gewähr',
      'Rechnungen und Verträge ersetzen keine Steuer- oder Rechtsberatung.'
    ),
  ];

  Widget _hinweise(ThemeData theme) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final h in Betrieb.lokal ? _hinweiseLokal : _hinweiseOnline)
          ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(h.$1),
              title: Text(h.$2),
              subtitle: Text(h.$3)),
        Wrap(spacing: 8, children: [
          TextButton(
              onPressed: () => Navigator.pushNamed(context, '/datenschutz'),
              child: const Text('Datenschutzerklärung')),
          TextButton(
              onPressed: () => Navigator.pushNamed(context, '/agb'),
              child: const Text('Nutzungsbedingungen')),
        ]),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _gelesen,
          onChanged: (v) => setState(() => _gelesen = v ?? false),
          title:
              const Text('Ich habe die Hinweise gelesen und bin einverstanden'),
        ),
      ]);

  Widget _inhalt(ThemeData theme) => switch (_schritt) {
        0 => _hinweise(theme),
        1 => Column(children: [
            _feld('vorname', 'Vorname', pflicht: true, zuerst: true),
            _feld('nachname', 'Nachname'),
          ]),
        2 => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final e in _taetigkeiten.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(
                        color: _taetigkeit == e.key
                            ? theme.colorScheme.primary
                            : theme.colorScheme.outlineVariant),
                  ),
                  selected: _taetigkeit == e.key,
                  title: Text(e.value.$1),
                  subtitle: Text(e.value.$2),
                  trailing:
                      _taetigkeit == e.key ? const Icon(Icons.check) : null,
                  onTap: () => setState(() => _taetigkeit = e.key),
                ),
              ),
            const SizedBox(height: 8),
            _feld('firma', 'Firmenname (freiwillig)'),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                  icon: const Icon(Icons.tune),
                  label: const Text('Menü anpassen'),
                  onPressed: () => menueAnpassen(context)),
            ),
          ]),
        3 => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _feld('inhaber', 'Inhaber/in (leer: Ihr Name)'),
            _feld('adresse', 'Straße und Hausnummer'),
            _feld('ort', 'PLZ und Ort'),
            _feld('email', 'E-Mail', art: TextInputType.emailAddress),
            _feld('telefon', 'Telefon', art: TextInputType.phone),
            _feld('steuer', 'Steuernummer'),
            _feld('ustid', 'USt-IdNr.'),
            _feld('iban', 'IBAN'),
            _feld('bic', 'BIC'),
            const Padding(padding: EdgeInsets.only(bottom: 12), child: LogoFeld()),
            const Padding(padding: EdgeInsets.only(bottom: 12), child: UnterschriftFeld()),
            _feld('prefix', 'Rechnungs-Präfix (zum Beispiel R)'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Kleinunternehmer (§ 19 UStG)'),
              subtitle: const Text('Rechnungen ohne Umsatzsteuer'),
              value: _klein,
              onChanged: (v) => setState(() => _klein = v),
            ),
          ]),
        4 => KalkulationFormular(key: _kalkulation),
        5 => Zugaenge(key: _zugaenge, ohneKnopf: true),
        _ => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (Erinnerungen.moeglich) const ErinnerungSchalter(),
            const SizedBox(height: 12),
            const AbgleichKarte(),
          ]),
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final leise = theme.colorScheme.onSurfaceVariant;
    final letzter = _schritt == _titel.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Form(
              key: _form,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 32, 24, 0),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Schritt ${_schritt + 1} von ${_titel.length}',
                                style: TextStyle(color: leise)),
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                                value: (_schritt + 1) / _titel.length,
                                minHeight: 4,
                                borderRadius: BorderRadius.circular(2)),
                            const SizedBox(height: 32),
                            Text(_titel[_schritt],
                                style: theme.textTheme.headlineMedium
                                    ?.copyWith(fontWeight: FontWeight.w500)),
                            const SizedBox(height: 8),
                            Text(_texte[_schritt],
                                style: TextStyle(color: leise)),
                          ]),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        key: ValueKey(_schritt),
                        padding: const EdgeInsets.all(24),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _inhalt(theme),
                              if (_schritt == 1 && Betrieb.lokal)
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: TextButton.icon(
                                    icon: const Icon(Icons.sync),
                                    label: const Text(
                                        'Ich nutze die App schon auf einem anderen Gerät'),
                                    onPressed: _anderesGeraet,
                                  ),
                                ),
                      if (_schritt == 1 && Betrieb.lokal && kIsWeb && !Betrieb.konto)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            icon: const Icon(Icons.history),
                            label: const Text('Ich hatte ein Konto mit E-Mail und Passwort'),
                            onPressed: _fruehesKonto,
                          ),
                        ),
                      if (_schritt == 1 && Betrieb.lokal)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            icon: const Icon(Icons.restore),
                            label: const Text('Aus einer Sicherung wiederherstellen'),
                            onPressed: () async {
                              if (await sicherungEinlesen(context)) widget.onNeuPruefen();
                            },
                          ),
                        ),
                            ]),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                      child: Row(children: [
                        if (_schritt > 0)
                          TextButton(
                              onPressed: _speichert
                                  ? null
                                  : () async {
                                      if (await _sichern() && mounted) setState(() => _schritt--);
                                    },
                              child: const Text('Zurück')),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton(
                              onPressed:
                                  _speichert || (_schritt == 0 && !_gelesen)
                                      ? null
                                      : _weiter,
                              child: Text(letzter
                                  ? 'Einrichtung abschließen'
                                  : 'Weiter'),
                            ),
                          ),
                        ),
                      ]),
                    ),
                  ]),
            ),
          ),
        ),
      ),
    );
  }
}
