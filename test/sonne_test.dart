import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/services/sonne.dart';

void main() {
  test('Berlin zur Sommersonnenwende: Aufgang 02:43, Untergang 19:33 UTC', () {
    final s = sonnentag(DateTime.utc(2026, 6, 21), 52.52, 13.405);
    int min(DateTime d) => d.hour * 60 + d.minute;
    expect(min(s.aufgang!), closeTo(2 * 60 + 43, 4));
    expect(min(s.untergang!), closeTo(19 * 60 + 33, 4));
    expect(s.goldeneStunden, hasLength(2));
  });

  test('Polarnacht ohne Aufgang', () {
    expect(sonnentag(DateTime.utc(2026, 12, 21), 78.2, 15.6).aufgang, isNull);
  });

  test('Koordinaten aus Eingabe und Karten-Link', () {
    expect(koordinaten('52.52, 13.405'), (52.52, 13.405));
    expect(koordinaten('52,52, 13,405'), (52.52, 13.405));
    expect(koordinaten('https://www.google.com/maps/place/x/@52.1,8.2,15z/data=!3d52.5!4d13.4'), (52.5, 13.4));
    expect(koordinaten('https://maps.google.com/?q=-33.9,18.4'), (-33.9, 18.4));
    expect(koordinaten('Hauptstraße 5'), isNull);
    expect(koordinaten('100.0, 8.0'), isNull);
  });
}
