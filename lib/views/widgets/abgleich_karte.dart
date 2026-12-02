import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../services/abgleich.dart';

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
  late final _passphrase = TextEditingController(text: _alt.passphrase);

  /// Ordner wählen geht nur am Rechner; Handys erlauben keinen direkten Ordnerzugriff.
  bool get _ordnerMoeglich =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux);

  @override
  void dispose() {
    for (final c in [_url, _benutzer, _passwort, _passphrase]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _speichern() async {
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(problem)));
      return;
    }
    await Abgleich.instance.speichern(e);
    await Abgleich.instance.jetzt();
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
      const Text('Ihre Daten bleiben auf Ihren Geräten. Der Abgleich läuft über eine Datei, die Sie selbst ablegen: '
          'in einem Cloud-Ordner oder auf einem WebDAV-Server wie Nextcloud. Richten Sie alle Geräte gleich ein.'),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        initialValue: _art,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Abgleich über'),
        items: [
          const DropdownMenuItem(value: 'aus', child: Text('Aus')),
          if (_ordnerMoeglich || _art == 'ordner')
            const DropdownMenuItem(value: 'ordner', child: Text('Ordner (iCloud Drive, Dropbox, Syncthing …)')),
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
      if (_art != 'aus')
        _feld(_passphrase, 'Passphrase zum Verschlüsseln (empfohlen)',
            geheim: true,
            hinweis: 'Auf allen Geräten dieselbe, mindestens 8 Zeichen. Wenn Sie sie vergessen, ist die abgelegte Datei nicht lesbar.'),
      FilledButton.icon(
        icon: const Icon(Icons.sync),
        label: Text(_art == 'aus' ? 'Speichern' : 'Speichern und abgleichen'),
        onPressed: _speichern,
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
