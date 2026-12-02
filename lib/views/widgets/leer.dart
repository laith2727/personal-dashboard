import 'package:flutter/material.dart';

/// Leerer Bereich: sagt, was hier hingehört, und bietet den nächsten Schritt an.
class LeerZustand extends StatelessWidget {
  const LeerZustand({super.key, required this.icon, required this.titel, required this.text, this.aktion, this.onAktion});

  final IconData icon;
  final String titel;
  final String text;
  final String? aktion;
  final VoidCallback? onAktion;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 32, color: theme.colorScheme.outline),
            const SizedBox(height: 16),
            Text(titel, textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(text, textAlign: TextAlign.center, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
            if (aktion != null) ...[
              const SizedBox(height: 20),
              FilledButton(onPressed: onAktion, child: Text(aktion!)),
            ],
          ]),
        ),
      ),
    );
  }
}
