import 'package:csv/csv.dart';

import '../models/customer.dart';

const _spalten = {
  'name': ['name', 'kunde', 'kontakt', 'ansprechpartner', 'full name'],
  'vorname': ['vorname', 'first name'],
  'nachname': ['nachname', 'last name'],
  'unternehmen': ['unternehmen', 'firma', 'company', 'organisation'],
  'email': ['e-mail', 'email', 'mail', 'e-mail-adresse'],
  'telefon': ['telefon', 'tel', 'handy', 'mobil', 'phone'],
  'instagram': ['instagram'],
  'adresse': ['adresse', 'straße', 'strasse', 'anschrift', 'street'],
  'plz': ['plz', 'postleitzahl', 'zip'],
  'ort': ['ort', 'stadt', 'city', 'plz und ort', 'plz ort'],
  'notizen': ['notizen', 'notiz', 'bemerkung', 'notes'],
};

/// Liest Kunden aus einer Tabelle mit Kopfzeile (Trennzeichen ; , oder Tabulator).
/// Schon vorhandene (gleiche E-Mail, sonst gleicher Name und Firma) werden übersprungen.
({List<Customer> neu, int uebersprungen}) kundenAusCsv(String text, List<Customer> vorhanden) {
  final t = text.replaceFirst('\uFEFF', '').replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final kopfzeile = t.split('\n').first;
  final trenner = [';', '\t', ','].reduce((a, b) => kopfzeile.split(b).length > kopfzeile.split(a).length ? b : a);
  final zeilen = CsvToListConverter(fieldDelimiter: trenner, eol: '\n', shouldParseNumbers: false).convert(t);
  if (zeilen.length < 2) throw const FormatException('Die Datei enthält keine Kunden.');
  final kopf = [for (final k in zeilen.first) '$k'.trim().toLowerCase()];
  final stelle = {for (final e in _spalten.entries) e.key: kopf.indexWhere(e.value.contains)};
  if (stelle['name']! < 0 && stelle['nachname']! < 0 && stelle['unternehmen']! < 0) {
    throw const FormatException('Erwartet wird eine Kopfzeile mit „Name“, „Nachname“ oder „Firma“.');
  }
  String schluessel(String? mail, String name, String? firma) =>
      (mail ?? '').isNotEmpty ? mail!.toLowerCase() : '$name|${firma ?? ''}'.toLowerCase();
  final da = {for (final c in vorhanden) schluessel(c.email, c.name, c.unternehmen)};
  final neu = <Customer>[];
  var weg = 0;
  for (final z in zeilen.skip(1)) {
    String? w(String k) {
      final i = stelle[k]!;
      final v = i < 0 || i >= z.length ? '' : '${z[i]}'.trim();
      return v.isEmpty ? null : v;
    }

    final firma = w('unternehmen');
    final name = w('name') ?? [w('vorname'), w('nachname')].whereType<String>().join(' ');
    final anzeige = name.isEmpty ? firma ?? '' : name;
    if (anzeige.isEmpty) continue;
    if (!da.add(schluessel(w('email'), anzeige, firma))) {
      weg++;
      continue;
    }
    final ort = [w('plz'), w('ort')].whereType<String>().join(' ');
    neu.add(Customer(
        name: anzeige,
        unternehmen: firma,
        email: w('email'),
        telefon: w('telefon'),
        instagramHandle: w('instagram')?.replaceFirst('@', ''),
        adresse: w('adresse'),
        plzOrt: ort.isEmpty ? null : ort,
        notizen: w('notizen')));
  }
  return (neu: neu, uebersprungen: weg);
}
