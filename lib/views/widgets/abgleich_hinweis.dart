import 'package:flutter/material.dart';

import '../../services/abgleich.dart';

/// Gleicht dieses Gerät gerade nicht ab, steht das auf der Startseite; sonst merkt man es erst am anderen Gerät.
class AbgleichHinweis extends StatelessWidget {
  const AbgleichHinweis({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: Abgleich.instance.status,
        builder: (context, s, _) {
          final e = Abgleich.instance.einstellung;
          final fehler = s.fehler ?? e.problem;
          if (e.art == 'aus' || fehler == null) return const SizedBox.shrink();
          final theme = Theme.of(context);
          return Card(
            margin: const EdgeInsets.only(bottom: 20),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Ihre Geräte werden gerade nicht abgeglichen',
                    style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.error)),
                const SizedBox(height: 4),
                Text('$fehler Änderungen auf diesem Gerät kommen erst auf den anderen an, wenn das behoben ist.'),
                const SizedBox(height: 12),
                FilledButton(
                    onPressed: () => Navigator.pushNamed(context, '/profil'), child: const Text('In den Einstellungen beheben')),
              ]),
            ),
          );
        },
      );
}
