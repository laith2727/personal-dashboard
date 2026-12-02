import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/models/calendar.dart';
import 'package:personal_dashboard/views/widgets/monat.dart';

void main() {
  test('Raster beginnt montags und hat 42 Tage, auch über Zeitumstellung', () {
    for (final m in [DateTime(2026, 12), DateTime(2026, 3), DateTime(2026, 10), DateTime(2027, 2)]) {
      final r = monatsRaster(m);
      expect(r.length, 42);
      expect(r.first.weekday, DateTime.monday);
      expect(r.map((d) => '${d.year}-${d.month}-${d.day}').toSet().length, 42);
      expect(r.where((d) => d.month == m.month).length, DateTime(m.year, m.month + 1, 0).day);
    }
  });

  test('mehrtägige Einträge erscheinen an jedem Tag', () {
    final e = CalendarItem(titel: 'Dreh', datumZeit: DateTime(2026, 12, 3, 18), ende: DateTime(2026, 12, 5, 2));
    expect([2, 3, 4, 5, 6].map((d) => amTag(e, DateTime(2026, 12, d))), [false, true, true, true, false]);
  });
}
