import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/models/calendar.dart';
import 'package:personal_dashboard/models/content_plan.dart';
import 'package:personal_dashboard/models/project.dart';
import 'package:personal_dashboard/models/social.dart';
import 'package:personal_dashboard/services/erinnerung_plan.dart';
import 'package:personal_dashboard/services/suche.dart';
import 'package:personal_dashboard/services/wochenrueckblick.dart';

void main() {
  final jetzt = DateTime(2026, 12, 10, 12);

  test('Erinnerungen: Vorlauf, Vortag, Vergangenes fällt weg', () {
    final l = planeErinnerungen(jetzt, [
      CalendarItem(titel: 'Dreh', datumZeit: DateTime(2026, 12, 11, 15)),
      CalendarItem(titel: 'vorbei', datumZeit: DateTime(2026, 12, 10, 12, 30)),
    ], [
      Project(titel: 'Film', typ: ProjektTyp.video, deadline: DateTime(2026, 12, 20))
    ], [
      ContentPlanItem(titel: 'Reel', geplantFuer: DateTime(2026, 12, 10, 18))
    ]);
    expect(l.map((e) => (e.wann, e.text)), [
      (DateTime(2026, 12, 10, 18), 'Reel'),
      (DateTime(2026, 12, 11, 14), 'um 15:00 Uhr'),
      (DateTime(2026, 12, 19, 9), 'Film'),
    ]);
  });

  test('Suche verlangt alle Worte', () {
    final alle = [Treffer('Kunde', 'Anna Berg', 'Studio', '/customers'), Treffer('Ort', 'Bergwerk', '', '/locations')];
    expect(filtere(alle, 'berg').length, 2);
    expect(filtere(alle, 'berg studio').single.titel, 'Anna Berg');
    expect(filtere(alle, '  '), isEmpty);
  });

  test('Wochenrückblick vergleicht mit der Vorwoche', () {
    SocialPost p(int tag, int views) => SocialPost(plattform: 'instagram', veroeffentlichtAm: DateTime(2026, 12, tag, 10), views: views);
    final w = Wochenrueckblick.berechnen(jetzt, [p(9, 100), p(2, 40), p(-10, 5)], [], [], [], []);
    expect((w.jetztWoche.views, w.vorWoche.views), (100, 40));
  });
}
