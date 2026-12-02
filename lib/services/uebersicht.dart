import '../models/calendar.dart';
import '../models/content_plan.dart';
import '../models/social.dart';
import '../models/dokument.dart';
import '../models/finanz.dart';
import '../models/project.dart';

String begruessung(DateTime jetzt, String? vorname) {
  final gruss = jetzt.hour < 5
      ? 'Guten Abend'
      : jetzt.hour < 11
          ? 'Guten Morgen'
          : jetzt.hour < 18
              ? 'Guten Tag'
              : 'Guten Abend';
  final n = vorname?.trim() ?? '';
  return n.isEmpty ? gruss : '$gruss, $n';
}

/// Instagram auf einen Blick: Stand, Zuwachs und Reichweite der letzten sieben Tage.
class Reichweite {
  Reichweite(this.follower, this.zuwachs, this.reichweite7, this.letzter);

  final int? follower, zuwachs, reichweite7;
  final SocialPost? letzter;

  static Reichweite berechnen(DateTime jetzt, List<SocialPost> posts, List<SocialTag> tage) {
    final seit = DateTime(jetzt.year, jetzt.month, jetzt.day - 7);
    final ig = tage.where((t) => t.plattform == 'instagram').toList()..sort((a, b) => a.tag.compareTo(b.tag));
    final mitFollower = ig.where((t) => t.follower != null).toList();
    final heute = mitFollower.lastOrNull?.follower;
    // Vergleich mit dem ältesten Stand innerhalb der Woche
    final frueher = mitFollower.where((t) => !t.tag.isBefore(seit)).toList();
    final woche = ig.where((t) => t.reach != null && !t.tag.isBefore(seit)).toList();
    final neueste = [...posts]..sort((a, b) => b.veroeffentlichtAm.compareTo(a.veroeffentlichtAm));
    return Reichweite(
      heute,
      frueher.length < 2 ? null : heute! - frueher.first.follower!,
      woche.isEmpty ? null : woche.fold<int>(0, (s, t) => s + t.reach!),
      neueste.firstOrNull,
    );
  }
}

/// Geplante Beiträge, die überfällig sind oder in den nächsten sieben Tagen anstehen.
List<ContentPlanItem> faelligeBeitraege(DateTime jetzt, List<ContentPlanItem> plan) {
  final bis = DateTime(jetzt.year, jetzt.month, jetzt.day + 8);
  return plan.where((p) => p.status != 'veroeffentlicht' && p.geplantFuer != null && p.geplantFuer!.isBefore(bis)).toList()
    ..sort((a, b) => a.geplantFuer!.compareTo(b.geplantFuer!));
}

/// Kennzahlen der Startseite.
class Uebersicht {
  Uebersicht._(this.heute, this.demnaechst, this.deadlines, this.ueberfaellig, this.jeStatus, this.einnahmen,
      this.ausgaben, this.offen);

  final List<CalendarItem> heute, demnaechst;
  final List<Project> deadlines;
  final List<Dokument> ueberfaellig;

  /// Offene Aufgaben von früheren Tagen.
  List<CalendarItem> versaeumt = const [];
  final Map<ProjektStatus, int> jeStatus;
  final double einnahmen, ausgaben, offen;

  static Uebersicht berechnen(DateTime jetzt, List<CalendarItem> kalender, List<Project> projekte,
      List<FinanzEintrag> finanzen, List<Dokument> dokumente) {
    final heute = DateTime(jetzt.year, jetzt.month, jetzt.day);
    final morgen = DateTime(jetzt.year, jetzt.month, jetzt.day + 1);
    final inEinerWoche = DateTime(jetzt.year, jetzt.month, jetzt.day + 8);
    final offeneTermine = kalender.where((k) => !k.erledigt).toList()
      ..sort((a, b) => a.datumZeit.compareTo(b.datumZeit));
    final laufend = projekte.where((p) => p.status != ProjektStatus.erledigt).toList();
    final monat = finanzen.where((f) => f.datum.year == jetzt.year && f.datum.month == jetzt.month);
    final offeneRechnungen =
        dokumente.where((d) => d.typ == 'rechnung' && (d.status == 'gesendet' || d.status == 'entwurf'));
    final jeStatus = <ProjektStatus, int>{};
    for (final p in laufend) {
      jeStatus[p.status] = (jeStatus[p.status] ?? 0) + 1;
    }
    return Uebersicht._(
      offeneTermine.where((k) => !k.datumZeit.isBefore(heute) && k.datumZeit.isBefore(morgen)).toList(),
      offeneTermine.where((k) => !k.datumZeit.isBefore(morgen) && k.datumZeit.isBefore(inEinerWoche)).toList(),
      laufend.where((p) => p.deadline != null && p.deadline!.isBefore(DateTime(jetzt.year, jetzt.month, jetzt.day + 15))).toList()
        ..sort((a, b) => a.deadline!.compareTo(b.deadline!)),
      offeneRechnungen.where((d) => d.faelligAm != null && d.faelligAm!.isBefore(heute)).toList(),
      jeStatus,
      monat.where((f) => f.istEinnahme).fold(0.0, (s, f) => s + f.betrag),
      monat.where((f) => !f.istEinnahme).fold(0.0, (s, f) => s + f.betrag),
      offeneRechnungen.fold(0.0, (s, d) => s + d.brutto),
    )..versaeumt = offeneTermine.where((k) => k.typ == 'task' && k.datumZeit.isBefore(heute)).toList();
  }

  /// Ein Satz, der den Tag zusammenfasst.
  String get satz {
    final teile = [
      if (heute.isNotEmpty) heute.length == 1 ? 'ein Eintrag heute' : '${heute.length} Einträge heute',
      if (ueberfaellig.isNotEmpty)
        ueberfaellig.length == 1 ? 'eine überfällige Rechnung' : '${ueberfaellig.length} überfällige Rechnungen',
      if (deadlines.isNotEmpty) deadlines.length == 1 ? 'eine Frist in den nächsten zwei Wochen' : '${deadlines.length} Fristen in den nächsten zwei Wochen',
    ];
    if (teile.isEmpty) return 'Nichts Dringendes. Ein guter Tag, um Neues anzugehen.';
    final text = teile.length == 1 ? teile.first : '${teile.sublist(0, teile.length - 1).join(', ')} und ${teile.last}';
    return 'Auf dem Plan: $text.';
  }
}
