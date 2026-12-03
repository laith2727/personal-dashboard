import 'package:intl/intl.dart';

import '../models/customer.dart';
import '../models/extra.dart';
import 'google_drive.dart';
import 'supabase_service.dart';

/// Nachricht an den Kunden mit Link, Passwort und Ablaufdatum.
String galerieNachricht(Extra g, Customer? kunde, String absender, [String? link]) {
  final ablauf = DateTime.tryParse(g.text('ablauf'));
  return [
    kunde == null ? 'Guten Tag,' : 'Guten Tag ${kunde.name},',
    '',
    'Ihre Galerie „${g.text('titel')}“ ist bereit:',
    link ?? g.text('link'),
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

/// Der Link für den Kunden: bei Google Drive mit [apiSchluessel] die eigene Galerieseite, sonst der gespeicherte.
/// Titel, Absender und Schlüssel stehen hinter dem `#` und gehen so nicht an den Server der Seite.
String galerieLink(Extra g, {required String apiSchluessel, required String seite, String absender = ''}) {
  final f = g.text('freigabe');
  if (apiSchluessel.isEmpty || !f.startsWith(GoogleDrive.kennung)) return g.text('link');
  final teile = Uri(queryParameters: {
    'o': f.substring(GoogleDrive.kennung.length),
    'k': apiSchluessel,
    't': g.text('titel'),
    if (absender.isNotEmpty) 'v': absender,
  }).query;
  return '$seite/galerie.html#$teile';
}

/// Legt für einen neuen Kunden einen Ordner in Drive mit Link an.
Future<void> kundenGalerie(Customer k, {GoogleDrive? drive}) async {
  final d = drive ?? GoogleDrive();
  final (link, freigabe) = await d.teile(await d.galerieOrdner(k.name, DateTime.now()));
  await SupabaseService.saveExtra('galerie', {'titel': k.name, 'link': link, 'freigabe': freigabe, 'kunde_id': k.id, 'anzahl': 0});
}
