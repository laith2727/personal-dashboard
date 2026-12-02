import 'package:intl/intl.dart';

import '../models/customer.dart';
import '../models/extra.dart';

/// Nachricht an den Kunden mit Link, Passwort und Ablaufdatum.
String galerieNachricht(Extra g, Customer? kunde, String absender) {
  final ablauf = DateTime.tryParse(g.text('ablauf'));
  return [
    kunde == null ? 'Guten Tag,' : 'Guten Tag ${kunde.name},',
    '',
    'Ihre Galerie „${g.text('titel')}“ ist bereit:',
    g.text('link'),
    if (g.text('passwort').isNotEmpty) 'Passwort: ${g.text('passwort')}',
    if (ablauf != null)
      'Der Link gilt bis zum ${DateFormat('dd.MM.yyyy').format(ablauf)}. Bitte laden Sie Ihre Dateien vorher herunter.',
    '',
    'Mit freundlichen Grüßen',
    absender,
  ].join('\n').trim();
}

bool galerieAbgelaufen(Extra g, DateTime jetzt) {
  final a = DateTime.tryParse(g.text('ablauf'));
  return a != null && a.isBefore(DateTime(jetzt.year, jetzt.month, jetzt.day));
}
