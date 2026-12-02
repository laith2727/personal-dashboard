import 'package:intl/intl.dart';

import '../models/project.dart';
import 'supabase_service.dart';

class Treffer {
  Treffer(this.art, this.titel, this.info, this.route,
      {this.heuhaufen = '', this.objekt});
  final String art, titel, info, route;
  final String heuhaufen;

  /// Bei Projekten das Projekt selbst, damit die Detailseite geöffnet werden kann.
  final Object? objekt;
}

/// Jedes Wort der Eingabe muss vorkommen.
List<Treffer> filtere(List<Treffer> alle, String eingabe) {
  final worte = eingabe
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (worte.isEmpty) return const [];
  return alle
      .where((t) {
        final h = '${t.art} ${t.titel} ${t.info} ${t.heuhaufen}'.toLowerCase();
        return worte.every(h.contains);
      })
      .take(100)
      .toList();
}

Future<List<Treffer>> ladeSuchbares() async {
  final tag = DateFormat('dd.MM.yyyy');
  Future<List<Treffer>> teil(Future<Iterable<Treffer>> Function() f) async {
    try {
      return (await f()).toList();
    } catch (_) {
      return const [];
    }
  }

  final r = await Future.wait([
    teil(() async => (await SupabaseService.getCustomers()).map((c) => Treffer(
        'Kunde', c.name, c.unternehmen ?? '', '/customers',
        heuhaufen:
            '${c.email} ${c.telefon} ${c.instagramHandle} ${c.notizen}'))),
    teil(() async => (await SupabaseService.getProjects()).map((p) => Treffer(
        'Projekt', p.titel, p.status.label, '/project',
        heuhaufen: p.notizen ?? '', objekt: p))),
    teil(() async => (await SupabaseService.getCalendarItems()).map((k) =>
        Treffer('Termin', k.titel, tag.format(k.datumZeit), '/calendar',
            heuhaufen: '${k.ort} ${k.notizen}'))),
    teil(() async => (await SupabaseService.getDokumente()).map((d) => Treffer(
        d.typ == 'rechnung' ? 'Rechnung' : 'Angebot',
        d.nummer,
        tag.format(d.datum),
        '/dokumente',
        heuhaufen:
            '${d.positionen.map((p) => p.beschreibung).join(' ')} ${d.notizen}'))),
    teil(() async => (await SupabaseService.getContentPlan()).map((c) =>
        Treffer('Beitrag', c.titel,
            c.geplantFuer == null ? '' : tag.format(c.geplantFuer!), '/content',
            heuhaufen: '${c.caption} ${c.hashtags} ${c.notizen}'))),
    teil(() async => (await SupabaseService.getLocations()).map((l) => Treffer(
        'Ort', l.name, l.adresse ?? '', '/locations',
        heuhaufen: '${l.kontakt} ${l.notizen}'))),
    teil(() async => (await SupabaseService.getEquipment()).map((e) => Treffer(
        'Gerät', e.name, e.hersteller ?? '', '/equipment',
        heuhaufen: '${e.seriennummer} ${e.kategorie}'))),
    teil(() async => (await SupabaseService.getExtras('galerie')).map((g) => Treffer('Galerie', g.text('titel'), '', '/galerien', heuhaufen: g.text('link')))),
    teil(() async => (await SupabaseService.getVertraege()).map(
        (v) => Treffer('Vertrag', v.titel, v.parteiName ?? '', '/vertraege'))),
    teil(() async => (await SupabaseService.getFinanzen()).map((f) => Treffer(
        'Buchung',
        f.beschreibung ?? f.kategorie ?? 'Buchung',
        tag.format(f.datum),
        '/finanzen',
        heuhaufen: '${f.kategorie} ${f.betrag}'))),
  ]);
  // die Texte "null" aus leeren Feldern sollen nicht gefunden werden
  return [
    for (final t in r.expand((l) => l))
      Treffer(t.art, t.titel, t.info, t.route,
          heuhaufen: t.heuhaufen.replaceAll(RegExp(r'\bnull\b'), ''),
          objekt: t.objekt)
  ];
}
