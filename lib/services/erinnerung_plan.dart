import '../models/calendar.dart';
import '../models/content_plan.dart';
import '../models/project.dart';

class Erinnerung {
  Erinnerung(this.wann, this.titel, this.text);
  final DateTime wann;
  final String titel, text;
}

String _uhr(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Die nächsten Erinnerungen: Termine eine Stunde vorher, Ganztägiges um 8 Uhr,
/// Projektfristen am Vortag um 9 Uhr, geplante Beiträge zur geplanten Zeit.
List<Erinnerung> planeErinnerungen(DateTime jetzt, List<CalendarItem> kalender,
    List<Project> projekte, List<ContentPlanItem> plan,
    {int hoechstens = 60}) {
  final alle = <Erinnerung>[
    for (final k in kalender.where((k) => !k.erledigt))
      k.ganztaegig
          ? Erinnerung(
              DateTime(k.datumZeit.year, k.datumZeit.month, k.datumZeit.day, 8),
              'Heute: ${k.titel}',
              k.ort ?? 'ganztägig')
          : Erinnerung(k.datumZeit.subtract(const Duration(hours: 1)), k.titel,
              'um ${_uhr(k.datumZeit)} Uhr${(k.ort ?? '').isEmpty ? '' : ', ${k.ort}'}'),
    for (final p in projekte
        .where((p) => p.deadline != null && p.status != ProjektStatus.erledigt))
      Erinnerung(
          DateTime(p.deadline!.year, p.deadline!.month, p.deadline!.day - 1, 9),
          'Frist morgen',
          p.titel),
    for (final c in plan.where((c) =>
        c.geplantFuer != null &&
        c.status != 'veroeffentlicht' &&
        !c.autoVeroeffentlichen))
      Erinnerung(c.geplantFuer!, 'Beitrag veröffentlichen', c.titel),
  ].where((e) => e.wann.isAfter(jetzt)).toList()
    ..sort((a, b) => a.wann.compareTo(b.wann));
  return alle.take(hoechstens).toList();
}
