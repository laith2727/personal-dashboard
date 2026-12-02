import '../models/extra.dart';
import '../models/finanz.dart';
import '../models/social.dart';

const zielLabels = {
  'follower': 'Follower',
  'beitraege': 'Beiträge diese Woche',
  'einnahmen': 'Einnahmen diesen Monat (€)',
};

/// Aktueller Stand zu einem Ziel; null, wenn es dafür noch keine Zahl gibt.
double? zielStand(String art, DateTime jetzt, List<SocialPost> posts,
    List<SocialTag> tage, List<FinanzEintrag> finanzen) {
  switch (art) {
    case 'follower':
      final l = tage
          .where((t) => t.plattform == 'instagram' && t.follower != null)
          .toList()
        ..sort((a, b) => a.tag.compareTo(b.tag));
      return l.lastOrNull?.follower?.toDouble();
    case 'beitraege':
      final montag =
          DateTime(jetzt.year, jetzt.month, jetzt.day - jetzt.weekday + 1);
      return posts
          .where(
              (p) => !p.veroeffentlichtAm.isBefore(montag) && p.typ != 'story')
          .length
          .toDouble();
    case 'einnahmen':
      return finanzen
          .where((f) =>
              f.istEinnahme &&
              f.datum.year == jetzt.year &&
              f.datum.month == jetzt.month)
          .fold<double>(0.0, (s, f) => s + f.betrag);
    default:
      return null;
  }
}

double zielWert(Extra z) => z.zahl('wert').toDouble();
