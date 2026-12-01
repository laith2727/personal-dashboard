import 'package:flutter/material.dart';

/// Fragt vor dem endgültigen Löschen nach.
Future<bool> confirmDelete(BuildContext context, String title, {String? hint}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: hint == null ? null : Text(hint),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Löschen')),
      ],
    ),
  );
  return ok == true;
}
