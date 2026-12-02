import '../models/calendar.dart';
import '../models/dokument.dart';
import '../models/finanz.dart';
import '../models/social.dart';
import '../models/zeit.dart';
import 'social_analytics.dart';

/// Die letzten sieben Tage im Vergleich zu den sieben davor, und was als Nächstes kommt.
class Wochenrueckblick {
  Wochenrueckblick(
      this.jetztWoche,
      this.vorWoche,
      this.besterBeitrag,
      this.erledigt,
      this.kommend,
      this.einnahmen,
      this.ausgaben,
      this.stunden,
      this.offen,
      this.ueberfaellig);

  final Summary jetztWoche, vorWoche;
  final SocialPost? besterBeitrag;
  final int erledigt;
  final List<CalendarItem> kommend;
  final double einnahmen, ausgaben, stunden, offen, ueberfaellig;

  static Wochenrueckblick berechnen(
      DateTime jetzt,
      List<SocialPost> posts,
      List<CalendarItem> kalender,
      List<FinanzEintrag> finanzen,
      List<Zeit> zeiten,
      List<Dokument> dokumente) {
    final heute = DateTime(jetzt.year, jetzt.month, jetzt.day);
    final ab = DateTime(jetzt.year, jetzt.month, jetzt.day - 6);
    final davor = DateTime(jetzt.year, jetzt.month, jetzt.day - 13);
    final bis = DateTime(jetzt.year, jetzt.month, jetzt.day + 8);
    bool inWoche(DateTime d) => !d.isBefore(ab) && !d.isAfter(jetzt);
    final diese = posts.where((p) => inWoche(p.veroeffentlichtAm)).toList();
    final finanz =
        finanzen.where((f) => !f.datum.isBefore(ab) && f.datum.isBefore(DateTime(jetzt.year, jetzt.month, jetzt.day + 1)));
    final offene =
        dokumente.where((d) => d.offen);
    return Wochenrueckblick(
      SocialAnalytics.summary(diese),
      SocialAnalytics.summary(posts
          .where((p) =>
              !p.veroeffentlichtAm.isBefore(davor) &&
              p.veroeffentlichtAm.isBefore(ab))
          .toList()),
      SocialAnalytics.rank(diese, 'inter').firstOrNull,
      kalender.where((k) => k.erledigt && inWoche(k.datumZeit)).length,
      kalender
          .where((k) =>
              !k.erledigt &&
              !k.datumZeit.isBefore(heute) &&
              k.datumZeit.isBefore(bis))
          .toList()
        ..sort((a, b) => a.datumZeit.compareTo(b.datumZeit)),
      finanz.where((f) => f.istEinnahme).fold(0.0, (s, f) => s + f.betrag),
      finanz.where((f) => !f.istEinnahme).fold(0.0, (s, f) => s + f.betrag),
      zeiten
          .where((z) => !z.laeuft && inWoche(z.start))
          .fold(0.0, (s, z) => s + z.dauer.inSeconds / 3600),
      offene.fold(0.0, (s, d) => s + d.brutto),
      offene
          .where((d) => d.faelligAm != null && d.faelligAm!.isBefore(heute))
          .fold(0.0, (s, d) => s + d.brutto),
    );
  }
}
