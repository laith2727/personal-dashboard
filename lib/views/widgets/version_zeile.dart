import 'package:flutter/material.dart';

import '../../services/aktualisierung.dart';

/// Welche Version läuft: in Menü, Anmeldung und Download-Seite sichtbar.
class VersionsZeile extends StatelessWidget {
  const VersionsZeile({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
        child: Text('Version ${Aktualisierung.version}',
            textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.outline)),
      );
}
