import '../models/equipment.dart';

const auftragsArten = {
  'hochzeit': 'Hochzeit',
  'portrait': 'Porträt',
  'event': 'Veranstaltung',
  'konzert': 'Konzert',
  'sport': 'Sport',
  'imagefilm': 'Imagefilm',
  'interview': 'Interview',
  'produkt': 'Produkt',
  'immobilie': 'Immobilie',
  'reise': 'Reportage und Reise',
};

/// Datenraten gängiger Videoeinstellungen in Mbit je Sekunde.
const videoRaten = {
  50: 'Full HD (50 Mbit/s)',
  100: '4K (100 Mbit/s)',
  200: '4K hochwertig (200 Mbit/s)',
  400: '4K All-I oder 6K (400 Mbit/s)'
};

class Auftrag {
  const Auftrag({
    this.art = 'hochzeit',
    this.foto = true,
    this.video = false,
    this.stunden = 4,
    this.aussen = false,
    this.wenigLicht = false,
    this.ton = false,
    this.drohne = false,
    this.mbit = 100,
  });

  final String art;
  final bool foto, video, aussen, wenigLicht, ton, drohne;
  final double stunden;
  final int mbit;
}

class Posten {
  Posten(this.gruppe, this.name,
      {this.menge = 1, this.grund = '', this.suche = const []});

  final String gruppe, name, grund;
  final int menge;

  /// Wörter, an denen ein eigenes Gerät erkannt wird.
  final List<String> suche;

  String get text => menge > 1 ? '$menge × $name' : name;
}

class Speicherbedarf {
  Speicherbedarf(this.fotos, this.videoMinuten, this.gb);
  final int fotos, videoMinuten;
  final double gb;
}

const _fotosJeStunde = {
  'hochzeit': 250,
  'portrait': 150,
  'event': 150,
  'konzert': 300,
  'sport': 800,
  'imagefilm': 40,
  'interview': 20,
  'produkt': 60,
  'immobilie': 80,
  'reise': 120
};

/// Schätzung: 35 MB je RAW-Foto; aufgenommen wird etwa ein Viertel der Zeit (Interview: drei Viertel).
Speicherbedarf speicherbedarf(Auftrag a) {
  final fotos =
      a.foto ? ((_fotosJeStunde[a.art] ?? 150) * a.stunden).round() : 0;
  final minuten = a.video
      ? (a.stunden * 60 * (a.art == 'interview' ? 0.75 : 0.25)).round()
      : 0;
  return Speicherbedarf(
      fotos, minuten, fotos * 35 / 1000 + minuten * 60 * a.mbit / 8 / 1000);
}

/// Vorschlag, was mitkommen sollte. Faustregeln aus der Praxis, an den Auftrag angepasst.
List<Posten> packvorschlag(Auftrag a) {
  final l = <Posten>[];
  void p(String gruppe, String name,
          {int menge = 1, String grund = '', List<String> suche = const []}) =>
      l.add(Posten(gruppe, name, menge: menge, grund: grund, suche: suche));

  final zweiKameras = const {
    'hochzeit',
    'event',
    'konzert',
    'imagefilm',
    'sport'
  }.contains(a.art);
  final kameras = zweiKameras ? 2 : 1;
  p('Kamera', 'Kameragehäuse',
      menge: kameras,
      grund: zweiKameras
          ? 'Zweitgehäuse als Ausfallschutz, der Moment lässt sich nicht wiederholen'
          : '',
      suche: [
        'kamera',
        'body',
        'alpha',
        'eos',
        'lumix',
        'nikon z',
        'fx3',
        'a7'
      ]);

  const objektive = <String, List<(String, String, List<String>)>>{
    'hochzeit': [
      (
        'Standardzoom 24-70 mm',
        'für fast alle Situationen',
        ['24-70', '24-105', '28-75']
      ),
      ('Telezoom 70-200 mm', 'Zeremonie aus der Distanz', ['70-200']),
      (
        'Lichtstarke Festbrennweite 35 oder 50 mm',
        'Abend und Porträts',
        ['35mm', '35 mm', '50mm', '50 mm']
      )
    ],
    'portrait': [
      ('Porträtbrennweite 85 mm', 'schmeichelnde Perspektive', ['85']),
      ('Festbrennweite 50 mm', 'halbe Figur und Umgebung', ['50mm', '50 mm'])
    ],
    'event': [
      ('Standardzoom 24-70 mm', '', ['24-70', '24-105']),
      ('Telezoom 70-200 mm', 'Bühne und Reaktionen', ['70-200']),
      (
        'Weitwinkel 16-35 mm',
        'Übersicht über den Raum',
        ['16-35', '14-24', 'weitwinkel']
      )
    ],
    'konzert': [
      ('Telezoom 70-200 mm f/2.8', 'Bühne bei wenig Licht', ['70-200']),
      ('Standardzoom 24-70 mm f/2.8', '', ['24-70']),
      ('Weitwinkel 16-35 mm', 'Publikum', ['16-35', 'weitwinkel'])
    ],
    'sport': [
      ('Telezoom 70-200 mm', '', ['70-200']),
      (
        'Supertele ab 300 mm',
        'große Spielfelder',
        ['100-400', '300', '200-600', '150-600']
      ),
      ('Standardzoom 24-70 mm', 'Siegerehrung', ['24-70'])
    ],
    'imagefilm': [
      ('Standardzoom 24-70 mm', '', ['24-70']),
      ('Weitwinkel 16-35 mm', 'Räume und Fahrten', ['16-35', 'weitwinkel']),
      ('Festbrennweite 85 mm', 'Gesichter und Details', ['85'])
    ],
    'interview': [
      ('Festbrennweite 50 mm', 'Hauptkamera', ['50mm', '50 mm', '24-70']),
      ('Festbrennweite 85 mm', 'zweite Einstellung', ['85'])
    ],
    'produkt': [
      (
        'Makroobjektiv 90 bis 105 mm',
        'Details ohne Verzerrung',
        ['makro', 'macro', '90', '105']
      ),
      ('Standardzoom 24-70 mm', 'Anwendungsbilder', ['24-70'])
    ],
    'immobilie': [
      (
        'Weitwinkel 14-24 oder 16-35 mm',
        'Räume ganz erfassen',
        ['16-35', '14-24', 'weitwinkel', '12-24']
      ),
      ('Standardzoom 24-70 mm', 'Details', ['24-70'])
    ],
    'reise': [
      (
        'Standardzoom 24-105 mm',
        'ein Objektiv für fast alles',
        ['24-105', '24-70', '24-120']
      ),
      (
        'Kleine Festbrennweite 35 mm',
        'unauffällig, lichtstark',
        ['35mm', '35 mm']
      )
    ],
  };
  for (final o in objektive[a.art] ?? objektive['reise']!) {
    p('Objektive', o.$1, grund: o.$2, suche: o.$3);
  }

  final standbild =
      a.art == 'interview' || a.art == 'produkt' || a.art == 'immobilie';
  if (a.wenigLicht && !standbild)
    p('Licht', 'Aufsteckblitz',
        menge: a.foto ? 2 : 1,
        grund: 'wenig Licht',
        suche: ['blitz', 'speedlight', 'v1', 'v860']);
  if (a.art == 'portrait' || a.art == 'produkt' || a.art == 'interview') {
    p('Licht', 'Dauerlicht oder Studioblitz mit Softbox',
        menge: a.art == 'interview' ? 3 : 2,
        grund: 'gesetztes Licht',
        suche: ['softbox', 'aputure', 'godox', 'led', 'studio']);
    p('Licht', 'Lichtstative',
        menge: a.art == 'interview' ? 3 : 2, suche: ['lichtstativ']);
    p('Licht', 'Reflektor oder Diffusor', suche: ['reflektor', 'diffusor']);
  } else if (a.video) {
    p('Licht', 'Kleine LED-Leuchte',
        grund: 'Aufhellen unterwegs', suche: ['led', 'amaran', 'aputure']);
  }
  if (a.art == 'immobilie')
    p('Licht', 'Blitz zum Aufhellen dunkler Ecken', suche: ['blitz']);

  if (a.video) {
    p('Stativ', 'Videostativ mit Fluidkopf',
        menge: a.art == 'interview' ? 2 : 1,
        suche: ['stativ', 'tripod', 'sachtler', 'manfrotto']);
    if (!standbild)
      p('Stativ', 'Gimbal',
          grund: 'ruhige Fahrten', suche: ['gimbal', 'ronin', 'rs3', 'rs4']);
    p('Filter', 'Variabler ND-Filter',
        grund: a.aussen
            ? 'passende Verschlusszeit bei Tageslicht'
            : 'für Fensterlicht',
        suche: ['nd']);
  } else if (standbild || a.art == 'portrait') {
    p('Stativ', 'Fotostativ',
        grund: a.art == 'immobilie' ? 'Belichtungsreihen' : '',
        suche: ['stativ', 'tripod']);
  }
  if (a.art == 'sport' || a.art == 'konzert')
    p('Stativ', 'Einbeinstativ', suche: ['einbein', 'monopod']);

  if (a.video || a.ton) {
    if (a.ton || a.art == 'interview' || a.art == 'hochzeit') {
      p('Ton', 'Funkstrecke mit Ansteckmikrofon',
          menge: a.art == 'hochzeit' ? 2 : 1,
          grund: 'verständliche Sprache',
          suche: ['funk', 'wireless', 'dji mic', 'lavalier', 'rode']);
      p('Ton', 'Externer Recorder',
          grund: 'zweite Spur als Sicherheit',
          suche: ['recorder', 'zoom h', 'tascam']);
    }
    p('Ton', 'Richtmikrofon für die Kamera',
        suche: ['richtmik', 'videomic', 'shotgun', 'mke']);
    p('Ton', 'Geschlossene Kopfhörer',
        grund: 'Ton beim Dreh kontrollieren',
        suche: ['kopfhörer', 'dt 770', 'mdr']);
  }

  final s = speicherbedarf(a);
  // 30 Prozent Reserve, mindestens zwei Karten je Gehäuse
  final karten = (s.gb * 1.3 / 128).ceil();
  p('Strom und Speicher', 'Speicherkarte 128 GB',
      menge: karten > kameras * 2 ? karten : kameras * 2,
      grund: 'geschätzt ${s.gb.ceil()} GB, mit Reserve',
      suche: ['speicherkarte', 'cfexpress', 'sd ']);
  final jeAkku = a.video ? 1.2 : 3.0;
  p('Strom und Speicher', 'Kamera-Akkus',
      menge: ((a.stunden / jeAkku).ceil() + 1) * kameras,
      grund:
          'für ${a.stunden.toStringAsFixed(a.stunden % 1 == 0 ? 0 : 1)} Stunden mit Reserve',
      suche: ['akku', 'np-fz', 'lp-e']);
  p('Strom und Speicher', 'Ladegerät und Powerbank',
      suche: ['ladegerät', 'powerbank']);
  if (a.stunden >= 6 || s.gb > 200)
    p('Strom und Speicher', 'Laptop oder Kopierstation mit zwei Festplatten',
        grund: 'Sicherung noch am selben Tag',
        suche: ['macbook', 'laptop', 'ssd', 'festplatte']);

  if (a.drohne) {
    p('Drohne', 'Drohne mit Fernsteuerung',
        suche: ['drohne', 'mavic', 'dji air', 'mini 4']);
    p('Drohne', 'Flugakkus', menge: 3, suche: ['flugakku']);
    p('Drohne', 'Versicherungsnachweis, Kompetenznachweis, e-ID an der Drohne',
        grund: 'in der EU vorgeschrieben je nach Gewicht und Flug');
    p('Drohne', 'Fluggebiet und Genehmigungen vorab prüfen',
        grund: 'Flugverbotszonen, Menschenansammlungen, Eigentümer');
  }

  if (a.aussen) {
    p('Wetter und Sicherheit', 'Regenschutz für Kameras und Taschen',
        suche: ['regen']);
    p('Wetter und Sicherheit', 'Gewichte oder Sandsäcke für Stative',
        grund: 'Wind', suche: ['sandsack']);
  } else if (a.video || a.art == 'portrait' || a.art == 'produkt') {
    p('Wetter und Sicherheit', 'Verlängerungskabel, Mehrfachstecker, Klebeband',
        suche: ['kabel', 'gaffer']);
  }
  if (a.art == 'konzert')
    p('Wetter und Sicherheit', 'Gehörschutz', suche: ['gehör']);
  p('Wetter und Sicherheit', 'Reinigungsset und Werkzeug',
      suche: ['reinigung', 'blasebalg']);
  if (a.art == 'produkt')
    p('Sonstiges', 'Hintergründe, Aufsteller, Handschuhe',
        suche: ['hintergrund']);
  p('Sonstiges', 'Vertrag, Releases, Ansprechpartner und Ablaufplan');
  if (a.stunden >= 5) p('Sonstiges', 'Wasser und Verpflegung');
  return l;
}

/// Eigene Geräte, die zu einem Posten passen könnten; Verkauftes zählt nicht.
List<Equipment> passende(Posten p, List<Equipment> eigene) => eigene.where((e) {
      if (e.status == 'verkauft') return false;
      final h =
          '${e.name} ${e.kategorie ?? ''} ${e.hersteller ?? ''} '.toLowerCase();
      return p.suche
          .any((w) => RegExp('(^|[^a-z0-9])${RegExp.escape(w)}').hasMatch(h));
    }).toList();

/// Zeilen, die mit „+“ beginnen, sind Vorschläge zum Übernehmen.
List<String> kiPosten(String antwort) => [
      for (final z in antwort.split('\n'))
        if (z.trimLeft().startsWith('+'))
          z.trimLeft().substring(1).replaceAll('**', '').trim()
    ].where((z) => z.isNotEmpty).toSet().toList();
