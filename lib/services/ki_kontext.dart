import 'package:intl/intl.dart';

import '../models/calendar.dart';
import '../models/content_plan.dart';
import '../models/dokument.dart';
import '../models/finanz.dart';
import '../models/insights.dart';
import '../models/project.dart';
import '../models/social.dart';
import 'social_analytics.dart';
import 'supabase_service.dart';

/// Kennzahlen des Kontos, wie sie in `InstagramInsights.reachImpressions` liegen.
const monatLabels = {
  'reach': 'Erreichte Konten',
  'views': 'Aufrufe',
  'accounts_engaged': 'Interagierende Konten',
  'total_interactions': 'Interaktionen',
  'likes': 'Likes',
  'comments': 'Kommentare',
  'shares': 'Geteilt',
  'saves': 'Gespeichert',
  'replies': 'Antworten',
  'profile_links_taps': 'Tipps auf Profil-Links',
};

String _tag(DateTime d) => DateFormat('dd.MM.yyyy').format(d);
String _zeit(DateTime d) => DateFormat('E dd.MM.yyyy HH:mm', 'de_DE').format(d);

String _kurz(String? text, int n) {
  final t = (text ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.length <= n ? t : '${t.substring(0, n)}…';
}

String _zahl(num? v) =>
    v == null ? '?' : NumberFormat('0.#', 'de_DE').format(v);

String _beitrag(SocialPost p, int textLaenge) => [
      '${_zeit(p.veroeffentlichtAm)} ${SocialPost.plattformLabels[p.plattform] ?? p.plattform} ${SocialPost.typLabels[p.typ] ?? p.typ}',
      if (p.views != null) 'Aufrufe ${p.views}',
      if (p.reach != null) 'Reichweite ${p.reach}',
      if (p.likes != null) 'Likes ${p.likes}',
      if (p.kommentare != null) 'Kommentare ${p.kommentare}',
      if (p.shares != null) 'Geteilt ${p.shares}',
      if (p.saves != null) 'Gespeichert ${p.saves}',
      if (p.er != null) 'ER ${_zahl(p.er)} %',
      if (p.dauerSekunden != null) 'Länge ${_zahl(p.dauerSekunden)} s',
      if (p.wiedergabeSekunden != null)
        'mittlere Wiedergabe ${_zahl(p.wiedergabeSekunden)} s',
      '"${_kurz(p.caption, textLaenge)}"',
    ].join(' | ');

/// Fasst alles, was die App über das Konto (und auf Wunsch das Geschäft) weiß, als Text für die KI zusammen.
/// Reihenfolge nach Wichtigkeit: bei knapper [maxZeichen] fällt zuerst die lange Beitragsliste weg.
String kiKontext({
  required DateTime jetzt,
  required int maxZeichen,
  InstagramInsights? insights,
  List<SocialPost> posts = const [],
  List<SocialTag> tage = const [],
  List<SocialPublikum> publikum = const [],
  List<ContentPlanItem> plan = const [],
  List<CalendarItem> termine = const [],
  List<Project> projekte = const [],
  List<Dokument> dokumente = const [],
  List<FinanzEintrag> finanzen = const [],
}) {
  final b = StringBuffer();
  void abschnitt(String titel, Iterable<String> zeilen) {
    if (zeilen.isEmpty) return;
    b.writeln('\n$titel');
    zeilen.forEach(b.writeln);
  }

  b.writeln('Heute ist ${_zeit(jetzt)}.');

  if (insights != null) {
    final konto = insights.reachImpressions['konto'] as Map? ?? const {};
    final monat = insights.reachImpressions['monat'] as Map? ?? const {};
    abschnitt('INSTAGRAM-KONTO', [
      '@${insights.instaUsername ?? '?'}, ${insights.followerCount} Follower'
          '${konto['follows_count'] == null ? '' : ', folgt ${konto['follows_count']}'}'
          '${konto['media_count'] == null ? '' : ', ${konto['media_count']} Beiträge im Profil'}',
      if (konto['biography'] != null)
        'Biografie: ${_kurz('${konto['biography']}', 300)}',
      if (konto['website'] != null) 'Webseite: ${konto['website']}',
      if (insights.updatedAt != null)
        'Stand der Daten: ${_zeit(insights.updatedAt!.toLocal())}',
      if (monat.isNotEmpty)
        'Letzte 30 Tage: ${[
          for (final e in monat.entries)
            '${monatLabels[e.key] ?? e.key} ${e.value}'
        ].join(', ')}',
    ]);
  }

  final mitFollower = tage.where((t) => t.follower != null).toList()
    ..sort((a, z) => a.tag.compareTo(z.tag));
  final mitReichweite = tage.where((t) => t.reach != null).toList()
    ..sort((a, z) => a.tag.compareTo(z.tag));
  abschnitt('VERLAUF', [
    if (mitFollower.length > 1)
      'Follower: ${mitFollower.first.follower} am ${_tag(mitFollower.first.tag)}, ${mitFollower.last.follower} am ${_tag(mitFollower.last.tag)}',
    if (mitReichweite.isNotEmpty)
      'Reichweite je Tag: ${[
        for (final t in mitReichweite
            .skip(mitReichweite.length > 30 ? mitReichweite.length - 30 : 0))
          '${DateFormat('dd.MM.').format(t.tag)} ${t.reach}'
      ].join('; ')}',
  ]);

  if (posts.isNotEmpty) {
    final s = SocialAnalytics.summary(posts);
    abschnitt('GESAMT ÜBER ${s.beitraege} BEITRÄGE', [
      'Aufrufe ${s.views}, Reichweite ${s.reach}, Interaktionen ${s.interaktionen}, Likes ${s.likes}, Kommentare ${s.kommentare}, Geteilt ${s.shares}, Gespeichert ${s.saves}',
      if (s.avgEr != null)
        'Engagement-Rate: Durchschnitt ${_zahl(s.avgEr)} %, Median ${_zahl(s.medianEr)} %',
      'Beiträge je Woche (letzte 8, älteste zuerst): ${SocialAnalytics.postsPerWeek(posts, weeks: 8).map((e) => e.value).join(', ')}',
    ]);
    abschnitt('FORMATE', [
      for (final f in SocialAnalytics.byFormat(posts))
        '${SocialPost.typLabels[f.typ] ?? f.typ}: ${f.anzahl} Beiträge, ø Aufrufe ${_zahl(f.avgViews?.round())}, ø Reichweite ${_zahl(f.avgReach?.round())}, ø ER ${_zahl(f.avgEr)} %'
    ]);
    for (final (metrik, titel) in const [
      ('views', 'MEISTE AUFRUFE'),
      ('reach', 'GRÖSSTE REICHWEITE'),
      ('er', 'HÖCHSTE ENGAGEMENT-RATE'),
      ('saves', 'AM HÄUFIGSTEN GESPEICHERT'),
      ('shares', 'AM HÄUFIGSTEN GETEILT'),
    ]) {
      abschnitt(
          titel,
          SocialAnalytics.rank(posts, metrik)
              .take(5)
              .map((p) => _beitrag(p, 60)));
    }
    final videos =
        posts.where((p) => p.typ == 'reel' || p.typ == 'video').toList();
    abschnitt(
        'BESTE VIDEOS UND REELS NACH AUFRUFEN',
        SocialAnalytics.rank(videos, 'views')
            .take(5)
            .map((p) => _beitrag(p, 80)));
    abschnitt(
        'SCHWÄCHSTE DER LETZTEN 20 BEITRÄGE NACH REICHWEITE',
        SocialAnalytics.rank(
                ([...posts]..sort((a, z) =>
                        z.veroeffentlichtAm.compareTo(a.veroeffentlichtAm)))
                    .take(20)
                    .toList(),
                'reach',
                absteigend: false)
            .take(3)
            .map((p) => _beitrag(p, 60)));
    abschnitt(
        'BESTE ZEITFENSTER',
        SocialAnalytics.topSlots(posts, n: 5)
            .map((x) => '${x.label}: ${x.anzahl} Beiträge'));
    abschnitt('HASHTAGS (mindestens zweimal genutzt)', [
      for (final h in SocialAnalytics.hashtags(posts).take(15))
        '${h.tag}: ${h.anzahl}-mal, ø Interaktionen ${_zahl(h.avgInter.round())}${h.avgEr == null ? '' : ', ø ER ${_zahl(h.avgEr)} %'}'
    ]);
  }

  for (final (art, titel) in const [
    ('land', 'Länder'),
    ('stadt', 'Städte'),
    ('alter', 'Alter'),
    ('geschlecht', 'Geschlecht')
  ]) {
    final l = publikum.where((p) => p.art == art).toList()
      ..sort((a, z) => z.wert.compareTo(a.wert));
    abschnitt('ZIELGRUPPE: $titel', [
      if (l.isNotEmpty)
        l.take(8).map((p) => '${p.schluessel} ${_zahl(p.wert)}').join(', ')
    ]);
  }

  final offen = plan.where((p) => p.status != 'veroeffentlicht').toList()
    ..sort((a, z) => (a.geplantFuer ?? DateTime(9999))
        .compareTo(z.geplantFuer ?? DateTime(9999)));
  abschnitt('CONTENT-PLAN (noch nicht veröffentlicht)', [
    for (final p in offen.take(30))
      '${p.geplantFuer == null ? 'ohne Termin' : _zeit(p.geplantFuer!)}: ${_kurz(p.titel, 80)} '
          '(${ContentPlanItem.formatLabels[p.format] ?? p.format}, ${ContentPlanItem.statusLabels[p.status] ?? p.status})'
  ]);

  // Geschäft: bewusst ohne Kundennamen, Adressen und Notizen
  final heute = DateTime(jetzt.year, jetzt.month, jetzt.day);
  final bald = termine
      .where((t) =>
          !t.erledigt &&
          !t.datumZeit.isBefore(heute) &&
          t.datumZeit.isBefore(heute.add(const Duration(days: 15))))
      .toList()
    ..sort((a, z) => a.datumZeit.compareTo(z.datumZeit));
  abschnitt('TERMINE UND AUFGABEN, NÄCHSTE 14 TAGE',
      bald.take(40).map((t) => '${_zeit(t.datumZeit)}: ${_kurz(t.titel, 80)}'));
  final ueber = termine
      .where(
          (t) => !t.erledigt && t.typ == 'task' && t.datumZeit.isBefore(heute))
      .toList();
  abschnitt('ÜBERFÄLLIGE AUFGABEN',
      ueber.take(20).map((t) => '${_tag(t.datumZeit)}: ${_kurz(t.titel, 80)}'));
  abschnitt('LAUFENDE PROJEKTE', [
    for (final p
        in projekte.where((p) => p.status != ProjektStatus.erledigt).take(30))
      '${_kurz(p.titel, 80)}: ${p.status.label}${p.deadline == null ? '' : ', Frist ${_tag(p.deadline!)}'}'
  ]);
  abschnitt('OFFENE RECHNUNGEN', [
    for (final d in dokumente
        .where((d) => d.typ == 'rechnung' && d.status == 'gesendet')
        .take(30))
      '${d.nummer}: ${_zahl(d.brutto)} EUR${d.faelligAm == null ? '' : ', fällig ${_tag(d.faelligAm!)}'}'
  ]);
  if (finanzen.isNotEmpty) {
    double summe(bool einnahme, bool Function(DateTime) f) => finanzen
        .where((x) => x.istEinnahme == einnahme && f(x.datum))
        .fold(0, (a, x) => a + x.betrag);
    bool monat(DateTime d) => d.year == jetzt.year && d.month == jetzt.month;
    bool jahr(DateTime d) => d.year == jetzt.year;
    abschnitt('FINANZEN', [
      'Dieser Monat: Einnahmen ${_zahl(summe(true, monat))} EUR, Ausgaben ${_zahl(summe(false, monat))} EUR',
      'Dieses Jahr: Einnahmen ${_zahl(summe(true, jahr))} EUR, Ausgaben ${_zahl(summe(false, jahr))} EUR',
    ]);
  }

  var text = b.toString();
  if (text.length > maxZeichen)
    return '${text.substring(0, maxZeichen)}\n(gekürzt)';

  if (posts.isNotEmpty) {
    final sortiert = [...posts]
      ..sort((a, z) => z.veroeffentlichtAm.compareTo(a.veroeffentlichtAm));
    const titel = '\nALLE BEITRÄGE, NEUESTE ZUERST\n';
    final liste = StringBuffer();
    var drin = 0;
    for (final p in sortiert) {
      final zeile = '${_beitrag(p, 140)}\n';
      // Platz für den Hinweis auf Ausgelassenes freihalten
      if (text.length + titel.length + liste.length + zeile.length >
          maxZeichen - 60) break;
      liste.write(zeile);
      drin++;
    }
    if (drin > 0) {
      text = '$text$titel$liste';
      if (drin < sortiert.length)
        text = '$text(${sortiert.length - drin} ältere Beiträge ausgelassen)\n';
    }
  }
  return text;
}

/// Liest die Daten aus der App. Fehlt ein Teil (etwa offline), geht der Rest trotzdem mit.
Future<String> ladeKiKontext(
    {required int maxZeichen, required bool geschaeft}) async {
  Future<List<T>> sicher<T>(Future<List<T>> Function() f) async {
    try {
      return await f();
    } catch (_) {
      return <T>[];
    }
  }

  InstagramInsights? insights;
  try {
    insights = await SupabaseService.getInsights();
  } catch (_) {}
  return kiKontext(
    jetzt: DateTime.now(),
    maxZeichen: maxZeichen,
    insights: insights,
    posts: await sicher(SupabaseService.getSocialPosts),
    tage: await sicher(SupabaseService.getSocialTage),
    publikum: await sicher(SupabaseService.getSocialPublikum),
    plan: await sicher(SupabaseService.getContentPlan),
    termine:
        geschaeft ? await sicher(SupabaseService.getCalendarItems) : const [],
    projekte: geschaeft ? await sicher(SupabaseService.getProjects) : const [],
    dokumente:
        geschaeft ? await sicher(SupabaseService.getDokumente) : const [],
    finanzen: geschaeft ? await sicher(SupabaseService.getFinanzen) : const [],
  );
}
