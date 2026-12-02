import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/views/tools/posten_view.dart';

void main() {
  test('je Plattform ein Eintrag, Status nach „Veröffentlicht“', () {
    final jetzt = DateTime(2026, 12, 2);
    final l = postenEintraege(
        text: 'Neuer Film\nmit mehr Text',
        hashtags: '#film',
        datei: 'clip.mp4',
        plattformen: {'youtube', 'tiktok'},
        erledigt: {'tiktok'},
        jetzt: jetzt);
    expect(l.map((c) => (c.plattform, c.format, c.status)), [
      ('tiktok', 'reel', 'veroeffentlicht'),
      ('youtube', 'video', 'produziert')
    ]);
    expect(l.first.titel, 'Neuer Film');
    expect(l.first.geplantFuer, jetzt);
    expect(l.last.geplantFuer, isNull);
  });

  test('Foto ohne Text: Titel ist der Dateiname', () {
    final c = postenEintraege(
            text: '',
            hashtags: '',
            datei: 'bild.JPG',
            plattformen: {'instagram'},
            erledigt: {},
            jetzt: DateTime(2026))
        .single;
    expect((c.titel, c.format, c.caption), ('bild.JPG', 'foto', null));
  });
}
