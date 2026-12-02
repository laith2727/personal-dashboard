import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/models/finanz.dart';
import 'package:personal_dashboard/models/social.dart';
import 'package:personal_dashboard/services/ziele.dart';
import 'package:personal_dashboard/views/widgets/bausteine.dart';

void main() {
  test('Zielstände: Woche ab Montag ohne Stories, Einnahmen des Monats', () {
    final jetzt = DateTime(2026, 12, 10); // Donnerstag
    SocialPost p(int tag, [String typ = 'reel']) => SocialPost(plattform: 'instagram', typ: typ, veroeffentlichtAm: DateTime(2026, 12, tag, 9));
    expect(zielStand('beitraege', jetzt, [p(7), p(6), p(9, 'story')], [], []), 1);
    expect(zielStand('einnahmen', jetzt, [], [], [FinanzEintrag(typ: 'einnahme', betrag: 50, datum: DateTime(2026, 12, 1)), FinanzEintrag(typ: 'einnahme', betrag: 9, datum: DateTime(2026, 11, 30))]), 50);
    expect(zielStand('follower', jetzt, [], [], []), isNull);
  });

  test('Bausteine einfügen ohne doppelte Hashtags', () {
    expect(fuegeEin('#a #b', '#b #c', hashtags: true), '#a #b #c');
    expect(fuegeEin('Hallo ', 'Welt', hashtags: false), 'Hallo\n\nWelt');
  });
}
