import 'package:personal_dashboard/models/social.dart';
import 'package:personal_dashboard/models/content_plan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/models/calendar.dart';
import 'package:personal_dashboard/models/profil.dart';
import 'package:personal_dashboard/services/uebersicht.dart';

void main() {
  test('Begrüßung nach Tageszeit, mit und ohne Namen', () {
    expect(begruessung(DateTime(2026, 12, 2, 8), 'Laith'), 'Guten Morgen, Laith');
    expect(begruessung(DateTime(2026, 12, 2, 13), ' '), 'Guten Tag');
    expect(begruessung(DateTime(2026, 12, 2, 20), null), 'Guten Abend');
  });

  test('heute und die nächsten sieben Tage, Erledigtes zählt nicht', () {
    final jetzt = DateTime(2026, 12, 2, 9);
    CalendarItem k(String t, DateTime d, {bool erledigt = false}) =>
        CalendarItem(titel: t, datumZeit: d, erledigt: erledigt);
    final u = Uebersicht.berechnen(jetzt, [
      k('heute', DateTime(2026, 12, 2, 15)),
      k('erledigt', DateTime(2026, 12, 2, 16), erledigt: true),
      k('morgen', DateTime(2026, 12, 3)),
      k('in einer Woche', DateTime(2026, 12, 9, 23)),
      k('zu spät', DateTime(2026, 12, 10)),
    ], [], [], []);
    expect(u.heute.map((e) => e.titel), ['heute']);
    expect(u.demnaechst.map((e) => e.titel), ['morgen', 'in einer Woche']);
    expect(u.satz, 'Auf dem Plan: ein Eintrag heute.');
  });

  test('Profil behält Einrichtungsangaben beim Speichern und Laden', () {
    final p = Profil(vorname: 'Laith', taetigkeit: 'video', eingerichtet: true);
    final z = Profil.fromJson(p.toJson());
    expect((z.vorname, z.taetigkeit, z.eingerichtet), ('Laith', 'video', true));
    expect(Profil.fromJson({}).eingerichtet, false);
  });

  test('Reichweite der Woche und fällige Beiträge', () {
    final jetzt = DateTime(2026, 12, 10, 12);
    final r = Reichweite.berechnen(jetzt, [], [
      SocialTag(plattform: 'instagram', tag: DateTime(2026, 12, 1), follower: 90, reach: 999),
      SocialTag(plattform: 'instagram', tag: DateTime(2026, 12, 4), follower: 100, reach: 10),
      SocialTag(plattform: 'instagram', tag: DateTime(2026, 12, 10), follower: 108, reach: 5),
    ]);
    expect((r.follower, r.zuwachs, r.reichweite7), (108, 8, 15));
    final p = faelligeBeitraege(jetzt, [
      ContentPlanItem(titel: 'spät', geplantFuer: DateTime(2026, 12, 30)),
      ContentPlanItem(titel: 'überfällig', geplantFuer: DateTime(2026, 12, 8)),
      ContentPlanItem(titel: 'fertig', status: 'veroeffentlicht', geplantFuer: DateTime(2026, 12, 11)),
    ]);
    expect(p.map((x) => x.titel), ['überfällig']);
  });
}
