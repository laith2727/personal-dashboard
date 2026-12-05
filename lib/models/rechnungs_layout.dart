/// Frei gestaltbare Vorlage für Angebote und Rechnungen. Maße in PDF-Punkten auf A4 (595 × 842).
const seitenBreite = 595.0, seitenHoehe = 842.0;

class Baustein {
  Baustein({
    required this.id,
    required this.art,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    this.groesse = 10,
    this.fett = false,
    this.ausrichtung = 'links',
    this.farbe = 0xFF1B1B1D,
    this.sichtbar = true,
    this.text = '',
    this.gesperrt = false,
  });

  final String id, art;
  double x, y, w, h, groesse;
  bool fett, sichtbar;

  /// Gesperrte Bausteine lassen sich weder bewegen noch ändern.
  bool gesperrt;

  /// links | mitte | rechts
  String ausrichtung;

  /// Eigener Wortlaut mit Platzhaltern; leer gilt [standardTexte].
  String text;
  int farbe;

  /// Der Wortlaut der Bausteine, solange nichts Eigenes eingetragen ist. Abschnitte (durch · getrennt)
  /// und Zeilen, deren Angaben fehlen, fallen weg.
  static const standardTexte = {
    'absender': '{firma}\n{inhaber}\n{strasse}\n{ort}\n{email}\n{telefon}',
    'empfaenger': '{kunde_firma}\n{kunde}\n{kunde_strasse}\n{kunde_ort}',
    'titel': '{art} {nummer}',
    'datum': 'Datum: {datum}  ·  {fristwort}: {faellig}',
    'positionen': 'Beschreibung · Menge · Einzelpreis · Summe',
    'summen': 'Netto: {netto}\nUSt {ust_satz} %: {ust}\nGesamt: {gesamt}',
    'hinweis': '{kleinunternehmer}\n{notizen}',
    'fusszeile': 'Steuernr.: {steuernummer}  ·  USt-IdNr.: {ustid}  ·  IBAN: {iban}  ·  BIC: {bic}',
  };

  String get wortlaut => text.isNotEmpty ? text : standardTexte[art] ?? '';

  static const namen = {
    'logo': 'Logo',
    'absender': 'Ihre Anschrift',
    'empfaenger': 'Kunde',
    'titel': 'Überschrift',
    'datum': 'Datum und Frist',
    'positionen': 'Positionen',
    'summen': 'Summen',
    'hinweis': 'Hinweise und Notizen',
    'fusszeile': 'Steuer- und Bankangaben',
    'text': 'Eigener Text',
    'linie': 'Linie',
    'unterschrift': 'Meine Unterschrift',
  };

  factory Baustein.fromJson(Map<String, dynamic> j) {
    double z(String k, double sonst) => (j[k] as num?)?.toDouble() ?? sonst;
    final w = z('w', 100).clamp(8, seitenBreite).toDouble(), h = z('h', 20).clamp(1, seitenHoehe).toDouble();
    return Baustein(
      id: '${j['id']}',
      art: '${j['art']}',
      x: z('x', 40).clamp(0, seitenBreite - w).toDouble(),
      y: z('y', 40).clamp(0, seitenHoehe - h).toDouble(),
      w: w,
      h: h,
      groesse: z('groesse', 10).clamp(6, 48).toDouble(),
      fett: j['fett'] == true,
      ausrichtung: '${j['ausrichtung'] ?? 'links'}',
      farbe: (j['farbe'] as num?)?.toInt() ?? 0xFF1B1B1D,
      sichtbar: j['sichtbar'] != false,
      text: '${j['text'] ?? ''}',
      gesperrt: j['gesperrt'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id, 'art': art, 'x': x, 'y': y, 'w': w, 'h': h, 'groesse': groesse, 'fett': fett, //
        'ausrichtung': ausrichtung, 'farbe': farbe, 'sichtbar': sichtbar, 'text': text, 'gesperrt': gesperrt,
      };
}

class RechnungsLayout {
  RechnungsLayout(this.bausteine, {this.akzent = 0xFFE9E9E7});

  final List<Baustein> bausteine;

  /// Hintergrund der Tabellenüberschrift.
  int akzent;

  static RechnungsLayout standard() => RechnungsLayout([
        Baustein(id: 'logo', art: 'logo', x: 40, y: 36, w: 160, h: 64),
        Baustein(id: 'absender', art: 'absender', x: 355, y: 36, w: 200, h: 88, ausrichtung: 'rechts'),
        Baustein(id: 'empfaenger', art: 'empfaenger', x: 40, y: 140, w: 250, h: 72, groesse: 11),
        Baustein(id: 'titel', art: 'titel', x: 40, y: 232, w: 515, h: 28, groesse: 20, fett: true),
        Baustein(id: 'datum', art: 'datum', x: 40, y: 262, w: 515, h: 16),
        Baustein(id: 'positionen', art: 'positionen', x: 40, y: 300, w: 515, h: 120),
        Baustein(id: 'summen', art: 'summen', x: 335, y: 436, w: 220, h: 64, groesse: 11),
        Baustein(id: 'hinweis', art: 'hinweis', x: 40, y: 512, w: 515, h: 72),
        Baustein(id: 'unterschrift', art: 'unterschrift', x: 40, y: 600, w: 200, h: 72, groesse: 9),
        Baustein(id: 'fusszeile', art: 'fusszeile', x: 40, y: 796, w: 515, h: 24, groesse: 8, farbe: 0xFF5D5B58),
      ]);

  factory RechnungsLayout.fromJson(Map<String, dynamic> j) {
    final liste = [for (final b in j['bausteine'] as List? ?? const []) Baustein.fromJson(Map<String, dynamic>.from(b as Map))];
    // Pflichtteile, die in einer gespeicherten Vorlage fehlen, kommen aus der Standardvorlage dazu
    for (final s in standard().bausteine) {
      if (!liste.any((b) => b.art == s.art)) liste.add(s);
    }
    return RechnungsLayout(liste, akzent: (j['akzent'] as num?)?.toInt() ?? 0xFFE9E9E7);
  }

  Map<String, dynamic> toJson() => {
        'akzent': akzent,
        'bausteine': [for (final b in bausteine) b.toJson()]
      };

  Baustein von(String art) => bausteine.firstWhere((b) => b.art == art);
}
