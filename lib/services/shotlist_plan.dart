import 'package:csv/csv.dart';

import '../models/shotlist.dart';

const groessen = [
  'Supertotale',
  'Totale',
  'Halbtotale',
  'Amerikanisch',
  'Halbnah',
  'Nah',
  'Groß',
  'Detail',
  'Over-the-Shoulder',
  'POV',
  'Zweier'
];
const perspektiven = ['Augenhöhe', 'Untersicht', 'Aufsicht', 'Froschperspektive', 'Vogelperspektive', 'Schräg'];
const bewegungen = [
  'Statisch',
  'Schwenk',
  'Neigen',
  'Fahrt',
  'Zufahrt',
  'Rückfahrt',
  'Parallelfahrt',
  'Handheld',
  'Gimbal',
  'Slider',
  'Kran',
  'Drohne',
  'Zoom'
];
const bildraten = ['Foto', '24 fps', '25 fps', '50 fps', '100 fps', '120 fps', 'Zeitraffer'];

/// Minuten seit Mitternacht aus „9:30“; null, wenn das keine Uhrzeit ist.
int? minuten(String uhr) {
  final m = RegExp(r'^\s*(\d{1,2})[:.](\d{2})\s*$').firstMatch(uhr);
  if (m == null) return null;
  final h = int.parse(m[1]!), min = int.parse(m[2]!);
  return h < 24 && min < 60 ? h * 60 + min : null;
}

String uhrzeit(int min) => '${(min ~/ 60 % 24).toString().padLeft(2, '0')}:${(min % 60).toString().padLeft(2, '0')}';

String dauerText(int min) => min < 60 ? '$min min' : '${min ~/ 60} h${min % 60 == 0 ? '' : ' ${min % 60} min'}';

/// Geplanter Beginn jeder Einstellung (Kennung → Uhrzeit) in der Reihenfolge der Liste; leer ohne Drehbeginn.
Map<String, String> zeitplan(List<ShotlistScene> shots, int? beginn) {
  if (beginn == null) return const {};
  var t = beginn;
  final plan = <String, String>{};
  for (final s in shots) {
    plan[s.id] = uhrzeit(t);
    t += s.dauer;
  }
  return plan;
}

int gesamtdauer(Iterable<ShotlistScene> shots) => shots.fold(0, (a, s) => a + s.dauer);

/// Nummeriert in Listenreihenfolge durch.
List<ShotlistScene> nummeriert(List<ShotlistScene> shots) => [for (var i = 0; i < shots.length; i++) shots[i].copyWith(szeneNummer: i + 1)];

const _kopf = [
  'Nr', 'Szene', 'Beschreibung', 'Größe', 'Perspektive', 'Bewegung', 'Objektiv', 'Kamera', 'Bildrate', //
  'Ort', 'Ton', 'Notizen', 'Dauer (min)', 'Priorität', 'Erledigt',
];

String alsCsv(List<ShotlistScene> shots) => const ListToCsvConverter(fieldDelimiter: ';').convert([
      _kopf,
      for (final s in shots)
        [
          s.szeneNummer, s.szene, s.beschreibung, s.einstellungsGroesse, s.perspektive, s.kameraBewegung, s.objektiv, s.kamera,
          s.bildrate, //
          s.ort, s.audioSfx, s.notizen, s.dauer, ShotlistScene.prioLabels[s.prio], s.istErledigt ? 'ja' : 'nein',
        ],
    ]);

/// Liest Tabellen mit Kopfzeile, auch aus anderen Programmen, solange die Spalten so heißen.
List<ShotlistScene> ausCsv(String inhalt) {
  final text = inhalt.replaceFirst('﻿', '').replaceAll('\r\n', '\n');
  final erste = text.split('\n').first;
  final trenner = ';'.allMatches(erste).length >= ','.allMatches(erste).length ? ';' : ',';
  final zeilen = CsvToListConverter(fieldDelimiter: trenner, eol: '\n', shouldParseNumbers: false).convert(text);
  if (zeilen.length < 2) throw const FormatException('Die Datei enthält keine Einstellungen.');
  final spalten = [for (final z in zeilen.first) '$z'.trim().toLowerCase()];
  if (!spalten.contains('beschreibung')) throw const FormatException('In der ersten Zeile fehlt die Spalte „Beschreibung“.');
  return [
    for (final z in zeilen.skip(1))
      if (z.any((c) => '$c'.trim().isNotEmpty))
        () {
          String w(String name) {
            final i = spalten.indexOf(name.toLowerCase());
            return i < 0 || i >= z.length ? '' : '${z[i]}'.trim();
          }

          return ShotlistScene(
            szene: w('Szene'),
            beschreibung: w('Beschreibung'),
            einstellungsGroesse: w('Größe'),
            perspektive: w('Perspektive'),
            kameraBewegung: w('Bewegung'),
            objektiv: w('Objektiv'),
            kamera: w('Kamera'),
            bildrate: w('Bildrate'),
            ort: w('Ort'),
            audioSfx: w('Ton'),
            notizen: w('Notizen'),
            dauer: int.tryParse(w('Dauer (min)')) ?? 0,
            prio: ShotlistScene.prioLabels.entries.where((e) => e.value == w('Priorität')).map((e) => e.key).firstOrNull ?? 'soll',
            istErledigt: w('Erledigt') == 'ja',
          );
        }(),
  ];
}

/// Szene, Größe, Bewegung, Minuten, Beschreibung
typedef _V = (String, String, String, int, String);

const _vorlagen = <String, List<_V>>{
  'Hochzeit': [
    ('Vorbereitung', 'Detail', 'Statisch', 5, 'Ringe, Kleid, Schuhe'),
    ('Vorbereitung', 'Nah', 'Handheld', 15, 'Letzte Handgriffe beim Ankleiden'),
    ('Trauung', 'Totale', 'Statisch', 5, 'Location und Gäste vor Beginn'),
    ('Trauung', 'Halbtotale', 'Gimbal', 5, 'Einzug'),
    ('Trauung', 'Groß', 'Statisch', 5, 'Ja-Wort und Reaktionen'),
    ('Trauung', 'Detail', 'Statisch', 3, 'Ringtausch'),
    ('Paarshooting', 'Halbnah', 'Gimbal', 20, 'Gemeinsam gehen'),
    ('Paarshooting', 'Totale', 'Drohne', 10, 'Luftaufnahme mit Paar'),
    ('Feier', 'Halbtotale', 'Handheld', 10, 'Eröffnungstanz'),
  ],
  'Interview': [
    ('Interview', 'Halbnah', 'Statisch', 20, 'Hauptkamera, Blick am Objektiv vorbei'),
    ('Interview', 'Groß', 'Statisch', 0, 'Zweite Kamera von der Seite'),
    ('Schnittbilder', 'Detail', 'Statisch', 5, 'Hände bei der Arbeit'),
    ('Schnittbilder', 'Totale', 'Slider', 5, 'Raum zur Einordnung'),
    ('Schnittbilder', 'Halbtotale', 'Handheld', 10, 'Person in ihrer Umgebung'),
  ],
  'Produktvideo': [
    ('Auftakt', 'Detail', 'Slider', 15, 'Material und Oberfläche'),
    ('Produkt', 'Totale', 'Statisch', 10, 'Produkt freigestellt'),
    ('Produkt', 'Nah', 'Zufahrt', 15, 'Wichtigste Funktion'),
    ('Anwendung', 'Halbnah', 'Handheld', 20, 'Produkt in Benutzung'),
    ('Abschluss', 'Totale', 'Rückfahrt', 10, 'Produkt mit Platz für Logo'),
  ],
  'Eventfilm': [
    ('Ankunft', 'Supertotale', 'Drohne', 10, 'Gelände von oben'),
    ('Ankunft', 'Halbtotale', 'Gimbal', 10, 'Gäste kommen an'),
    ('Programm', 'Totale', 'Statisch', 10, 'Bühne mit Publikum'),
    ('Programm', 'Nah', 'Handheld', 15, 'Reaktionen im Publikum'),
    ('Stimmen', 'Halbnah', 'Statisch', 15, 'Kurzes Statement'),
  ],
};

List<String> get vorlagenNamen => _vorlagen.keys.toList();

List<ShotlistScene> vorlage(String name) => [
      for (final v in _vorlagen[name] ?? const <_V>[])
        ShotlistScene(szene: v.$1, einstellungsGroesse: v.$2, kameraBewegung: v.$3, dauer: v.$4, beschreibung: v.$5),
    ];
