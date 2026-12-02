import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/services/tiktok.dart';

void main() {
  test('Video der Display API wird zum Beitrag', () {
    final p = TikTok.post({
      'id': '7',
      'title': 'Hinter den Kulissen #bts',
      'create_time': 1764633600,
      'view_count': 1200,
      'like_count': 80,
      'comment_count': 5,
      'share_count': 3,
      'duration': 21,
      'share_url': 'https://tiktok.com/x',
    });
    expect((p.plattform, p.externeId, p.views, p.interaktionen, p.dauerSekunden),
        ('tiktok', '7', 1200, 88, 21.0));
    expect(p.hashtags, ['#bts']);
    expect(p.veroeffentlichtAm.toUtc(), DateTime.utc(2025, 12, 2));
  });
}
