import 'supabase_service.dart';

class Ausgabe {
  Ausgabe(this.name,
      {this.betrag = 0,
      this.jaehrlich = false,
      this.gruppe = 'Eigene Ausgaben'});
  String name, gruppe;
  double betrag;
  bool jaehrlich;

  double get imJahr => jaehrlich ? betrag : betrag * 12;
  Map<String, dynamic> toJson() => {
        'name': name,
        'betrag': betrag,
        'jaehrlich': jaehrlich,
        'gruppe': gruppe
      };
  factory Ausgabe.fromJson(Map j) => Ausgabe('${j['name']}',
      betrag: (j['betrag'] as num?)?.toDouble() ?? 0,
      jaehrlich: j['jaehrlich'] == true,
      gruppe: j['gruppe'] as String? ?? 'Eigene Ausgaben');
}

/// Übliche Posten nach Gruppen, abgefragt bei der Einrichtung. `true`: üblicherweise je Jahr.
const uebliche = <String, List<(String, bool)>>{
  'Räume': [
    ('Miete für Studio oder Büro', false),
    ('Strom, Heizung, Nebenkosten', false),
    ('Rundfunkbeitrag', false),
  ],
  'Technik und Software': [
    ('Telefon und Internet', false),
    ('Schnitt- und Bildbearbeitung (Abos)', false),
    ('Cloud und Online-Speicher', false),
    ('Webseite, Domain, Hosting', true),
    ('Musik-, Schrift- und Stock-Lizenzen', true),
    ('Festplatten, Speicherkarten, Akkus', true),
    ('Reparaturen, Wartung, Zubehör', true),
    ('Leihgeräte', true),
  ],
  'Unterwegs': [
    ('Fahrzeugrate oder Leasing', false),
    ('Kraftstoff oder Strom fürs Fahrzeug', false),
    ('Kfz-Versicherung, Steuer, Werkstatt', true),
    ('Bahn und Nahverkehr', false),
  ],
  'Versicherungen und Beiträge': [
    ('Betriebs- oder Berufshaftpflicht', true),
    ('Equipmentversicherung', true),
    ('Rechtsschutz', true),
    ('Berufsunfähigkeit', false),
    ('Berufsgenossenschaft', true),
    ('Kammern und Verbände', true),
  ],
  'Verwaltung und Wachstum': [
    ('Steuerberatung und Buchhaltung', true),
    ('Konto- und Zahlungsgebühren', false),
    ('Büromaterial und Porto', false),
    ('Marketing und Werbung', false),
    ('Weiterbildung', true),
    ('Freie Mitarbeit und Fremdleistungen', true),
  ],
};

/// Alle Zahlenfelder mit Vorgabe.
const vorgaben = <String, double>{
  'anschaffung': 0,
  'jahre': 5,
  'netto': 0,
  'krankenversicherung': 0,
  'vorsorge': 0,
  'ruecklage': 0,
  'steuer': 30,
  'tage': 5,
  'stunden': 8,
  'urlaub': 30,
  'krank': 10,
  'feiertage': 10,
  'abrechenbar': 55,
  'wagnis': 10,
  'kmsatz': 0.30,
  'nutzung': 0,
};

class Ergebnis {
  Ergebnis(
      this.betrieb,
      this.abschreibung,
      this.gewinn,
      this.umsatz,
      this.arbeitstage,
      this.abrechenbareTage,
      this.tagessatz,
      this.stundensatz);
  final double betrieb,
      abschreibung,
      gewinn,
      umsatz,
      arbeitstage,
      abrechenbareTage,
      tagessatz,
      stundensatz;
}

double _auf5(double v) => (v / 5).ceil() * 5.0;

/// Welcher Netto-Tagessatz nötig ist, damit Kosten, Lebensunterhalt und Steuern gedeckt sind.
/// shortcut: Steuern als ein pauschaler Satz auf den ganzen Gewinn; eine Orientierung, keine Steuerberechnung.
Ergebnis kalkuliere(Map<String, double> w, List<Ausgabe> ausgaben) {
  double v(String k) => w[k] ?? vorgaben[k]!;
  final betrieb = ausgaben.fold<double>(0, (s, a) => s + a.imJahr);
  final abschreibung = v('anschaffung') / (v('jahre') < 1 ? 1 : v('jahre'));
  final privat =
      (v('netto') + v('krankenversicherung') + v('vorsorge') + v('ruecklage')) *
          12;
  final gewinn = privat / (1 - v('steuer').clamp(0, 70) / 100);
  final umsatz = (betrieb + abschreibung + gewinn) * (1 + v('wagnis') / 100);
  final arbeitstage =
      (52 * v('tage').clamp(0, 7) - v('urlaub') - v('krank') - v('feiertage'))
          .clamp(0, 365)
          .toDouble();
  final tage = arbeitstage * v('abrechenbar').clamp(0, 100) / 100;
  final tagessatz = tage > 0 && umsatz > 0 ? _auf5(umsatz / tage) : 0.0;
  final stunden = v('stunden') < 1 ? 1.0 : v('stunden');
  return Ergebnis(betrieb, abschreibung, gewinn, umsatz, arbeitstage, tage,
      tagessatz, tagessatz > 0 ? _auf5(tagessatz / stunden) : 0);
}

class KalkulationDaten {
  KalkulationDaten(this.werte, this.ausgaben, {this.id = ''});
  final Map<String, double> werte;
  final List<Ausgabe> ausgaben;
  final String id;

  static Future<KalkulationDaten> laden() async {
    final e = (await SupabaseService.getExtras('kalkulation')).firstOrNull;
    final w = {...vorgaben};
    if (e == null) {
      // Kaufpreise aus dem Equipment vorbelegen
      final geraete = await SupabaseService.getEquipment();
      w['anschaffung'] = geraete
          .where((g) => g.status != 'verkauft')
          .fold<double>(0, (s, g) => s + (g.kaufpreis ?? 0));
      return KalkulationDaten(w, [
        for (final g in uebliche.entries)
          for (final u in g.value) Ausgabe(u.$1, jaehrlich: u.$2, gruppe: g.key)
      ]);
    }
    for (final k in vorgaben.keys) {
      w[k] = (e.daten[k] as num?)?.toDouble() ?? vorgaben[k]!;
    }
    return KalkulationDaten(
        w,
        [
          for (final a in e.daten['ausgaben'] as List? ?? const [])
            Ausgabe.fromJson(a as Map)
        ],
        id: e.id);
  }

  /// Speichert die Angaben und übergibt die Sätze an den Preisrechner.
  Future<void> speichern() async {
    final aktuell =
        (await SupabaseService.getExtras('kalkulation')).firstOrNull?.id ?? '';
    await SupabaseService.saveExtra(
        'kalkulation',
        {
          ...werte,
          'ausgaben': [for (final a in ausgaben) a.toJson()]
        },
        id: aktuell);
    final r = kalkuliere(werte, ausgaben);
    if (r.tagessatz <= 0) return;
    final preise =
        (await SupabaseService.getExtras('preise')).firstOrNull?.id ?? '';
    await SupabaseService.saveExtra(
        'preise',
        {
          'tagessatz': r.tagessatz,
          'stundensatz': r.stundensatz,
          'kmsatz': werte['kmsatz'],
          'nutzung': werte['nutzung']
        },
        id: preise);
  }
}
