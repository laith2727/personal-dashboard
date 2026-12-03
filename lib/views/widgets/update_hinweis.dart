import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/aktualisierung.dart';
import 'app_laden.dart';

const _macBefehl = 'curl -fsSL https://raw.githubusercontent.com/${Aktualisierung.repo}/main/tools/install.sh | bash';

/// „Update verfügbar“ in den installierten Apps. Die Web-Version lädt Neues von selbst.
class UpdateHinweis extends StatelessWidget {
  const UpdateHinweis({super.key});

  @override
  Widget build(BuildContext context) {
    final system = defaultTargetPlatform;
    final eintrag = appDateien[system];
    if (kIsWeb || eintrag == null) return const SizedBox.shrink();
    return FutureBuilder<String?>(
      future: Aktualisierung.pruefe(eintrag.$2),
      builder: (context, s) {
        final neu = s.data;
        if (neu == null) return const SizedBox.shrink();
        final theme = Theme.of(context);
        final mac = system == TargetPlatform.macOS;
        return Card(
          margin: const EdgeInsets.only(bottom: 20),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Update verfügbar: Version $neu', style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.primary)),
              const SizedBox(height: 4),
              Text(mac
                  ? 'Am einfachsten: Befehl kopieren, die App beenden, im Programm „Terminal“ einfügen und Return drücken. Ihre Daten bleiben erhalten.'
                  : '${eintrag.$3} Ihre Daten bleiben erhalten.'),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                if (mac)
                  FilledButton.icon(
                    icon: const Icon(Icons.copy, size: 18),
                    label: const Text('Befehl kopieren'),
                    onPressed: () async {
                      final bote = ScaffoldMessenger.of(context);
                      await Clipboard.setData(const ClipboardData(text: _macBefehl));
                      bote.showSnackBar(const SnackBar(content: Text('Befehl kopiert')));
                    },
                  ),
                (mac ? OutlinedButton.new : FilledButton.new)(
                  onPressed: () => launchUrl(Uri.parse(appAdresse(system)), mode: LaunchMode.externalApplication),
                  child: const Text('Herunterladen'),
                ),
              ]),
            ]),
          ),
        );
      },
    );
  }
}
