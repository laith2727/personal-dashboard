import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/supabase_service.dart';
import 'package:personal_dashboard/services/timer_aktionen.dart';

class _Mem implements LocalPersistence {
  String? d;
  @override
  Future<String?> load() async => d;
  @override
  Future<void> save(String j) async => d = j;
}

void main() {
  test('Knöpfe der Mitteilung werden mit ihrem Zeitpunkt nachgetragen', () async {
    LocalDb.instance = LocalDb(_Mem());
    await SupabaseService.startZeit();
    final z = (await SupabaseService.getZeiten()).single;
    String um(String was, int minuten, [String? id]) => '$was|${id ?? z.id}|${z.start.add(Duration(minutes: minuten)).millisecondsSinceEpoch}';
    // zweimal gedrückt zählt einmal; ein fremder Eintrag bleibt liegen
    final liste = [um('pause', 10), um('pause', 12), um('weiter', 40), um('pause', 45), um('stopp', 90, 'fremd'), 'kaputt'];
    final getan = await wendeTimerAktionenAn(liste);
    expect(getan, [liste[0], liste[1], liste[2], liste[3], liste[5]]);
    var jetzt = (await aktuelleUhr())!;
    expect(jetzt.laeuft, isFalse);
    expect(jetzt.dauer.inSeconds, closeTo(15 * 60, 1));
    await wendeTimerAktionenAn([um('stopp', 60)]);
    expect(await aktuelleUhr(), isNull);
    jetzt = (await SupabaseService.getZeiten()).single;
    expect(jetzt.dauer.inSeconds, closeTo(15 * 60, 1));
  });
}
