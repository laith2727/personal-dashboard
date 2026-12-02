import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../services/abgleich.dart';
import '../../services/google_direkt.dart';
import '../../services/zugang.dart';

/// Einstellungen „Geräte abgleichen“ der lokalen Version.
class AbgleichKarte extends StatefulWidget {
  const AbgleichKarte({super.key});

  @override
  State<AbgleichKarte> createState() => _AbgleichKarteState();
}

class _AbgleichKarteState extends State<AbgleichKarte> {
  late final _alt = Abgleich.instance.einstellung;
  late String _art = _alt.art;
  late String _ordner = _alt.ordner;
  late final _url = TextEditingController(text: _alt.url);
  late final _benutzer = TextEditingController(text: _alt.benutzer);
  late final _passwort = TextEditingController(text: _alt.passwort);
  bool _arbeitet = false;
  late final _passphrase = TextEditingController(text: _alt.passphrase);

  /// Ordner wählen geht nur am Rechner; Handys erlauben keinen direkten Ordnerzugriff.
  bool get _ordnerMoeglich =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux);

  /// Überall mit eigenem Google-Zugang; im Browser über einen Zugang vom Typ „Webanwendung“.
  bool get _googleMoeglich => true;

  @override
  void dispose() {
    for (final c in [_url, _benutzer, _passwort, _passphrase]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _speichern() async {
    final bote = ScaffoldMessenger.of(context);
    setState(() => _arbeitet = true);
    try {
      if (_art == 'google' && !(await Zugang.laden()).googleAppDaten) {
        await GoogleDirekt.anmelden();
        if (!(await Zugang.laden()).googleAppDaten) throw Exception('Setzen Sie bei der Anmeldung den Haken für Google Drive.');
      }
      final e = AbgleichEinstellung(
        art: _art,
        ordner: _ordner,
        url: _url.text.trim(),
        benutzer: _benutzer.text.trim(),
        passwort: _passwort.text,
        passphrase: _passphrase.text,
      );
      final problem = e.problem;
      if (problem != null) {
        bote.showSnackBar(SnackBar(content: Text(problem)));
        return;
      }
      await Abgleich.instance.speichern(e);
      await Abgleich.instance.jetzt();
    } catch (e) {
      bote.showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _arbeitet = false);
    }
  }

  Widget _feld(TextEditingController c, String label, {bool geheim = false, String? hinweis}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          obscureText: geheim,
          decoration: InputDecoration(labelText: label, helperText: hinweis, helperMaxLines: 3),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Geräte abgleichen', style: theme.textTheme.titleMedium),
      const SizedBox(height: 8),
      const Text('Ihre Daten bleiben auf Ihren Geräten und in Ihrem eigenen Speicher. Wählen Sie, wie sie auf weitere '
          'Geräte kommen: ein Cloud-Ordner, Ihre Nextcloud oder Ihr Google Drive. Richten Sie alle Geräte gleich ein.'),
      if (kIsWeb)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('Im Browser gehen Google Drive und WebDAV. Ohne beides sichern Sie Ihre Daten unter „Einstellungen“, „Daten“, als Datei.'),
        ),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        initialValue: _art,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Abgleich über'),
        items: [
          const DropdownMenuItem(value: 'aus', child: Text('Aus')),
          if (_googleMoeglich || _art == 'google')
            const DropdownMenuItem(value: 'google', child: Text('Google Drive (mit Google anmelden)')),
          if (_ordnerMoeglich || _art == 'ordner')
            const DropdownMenuItem(value: 'ordner', child: Text('Cloud-Ordner (iCloud, Google Drive, Dropbox …)')),
          const DropdownMenuItem(value: 'webdav', child: Text('WebDAV (Nextcloud, NAS)')),
        ],
        onChanged: (v) => setState(() => _art = v ?? 'aus'),
      ),
      const SizedBox(height: 12),
      if (_art == 'ordner') ...[
        OutlinedButton.icon(
          icon: const Icon(Icons.folder_open_outlined),
          label: Text(_ordner.isEmpty ? 'Ordner wählen' : _ordner, overflow: TextOverflow.ellipsis),
          onPressed: () async {
            final p = await FilePicker.platform.getDirectoryPath();
            if (p != null && mounted) setState(() => _ordner = p);
          },
        ),
        const SizedBox(height: 12),
      ],
      if (_art == 'webdav') ...[
        _feld(_url, 'Ordner-Adresse', hinweis: 'Zum Beispiel https://cloud.example.de/remote.php/dav/files/name/Dashboard'),
        _feld(_benutzer, 'Benutzer'),
        _feld(_passwort, 'Passwort oder App-Passwort', geheim: true),
      ],
      if (_art == 'google')
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: Text('Dafür tragen Sie unter „Zugänge“ Ihren eigenen Google-Zugang ein (Drive-API aktiviert). Im Browser gilt die Anmeldung etwa eine Stunde, dann einmal neu anmelden.'),
        ),
      if (_art != 'aus')
        _feld(_passphrase, 'Passphrase zum Verschlüsseln (empfohlen)',
            geheim: true,
            hinweis: 'Auf allen Geräten dieselbe, mindestens 8 Zeichen. Wenn Sie sie vergessen, ist die abgelegte Datei nicht lesbar.'),
      FilledButton.icon(
        icon: const Icon(Icons.sync),
        label: Text(switch (_art) { 'aus' => 'Speichern', 'google' => 'Mit Google anmelden und abgleichen', _ => 'Speichern und abgleichen' }),
        onPressed: _arbeitet ? null : _speichern,
      ),
      ValueListenableBuilder<AbgleichStatus>(
        valueListenable: Abgleich.instance.status,
        builder: (_, s, __) {
          final text = s.laeuft
              ? 'Wird abgeglichen …'
              : s.fehler ?? (s.zuletzt == null ? null : 'Zuletzt abgeglichen um ${DateFormat.Hm('de_DE').format(s.zuletzt!)} Uhr');
          return text == null
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(text,
                      style: TextStyle(color: s.fehler != null ? theme.colorScheme.error : theme.colorScheme.onSurfaceVariant)),
                );
        },
      ),
    ]);
  }
}
