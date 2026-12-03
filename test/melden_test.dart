import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/views/melden_view.dart';

void main() {
  testWidgets('Meldung: zu kurz bleibt hier, Fehler behält den Text, Erfolg leert ihn', (t) async {
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final gesendet = <Map<String, String>>[];
    var kaputt = true;
    await t.pumpWidget(MaterialApp(
        home: MeldenView(mitKonto: true, senden: (m) async => kaputt ? throw Exception('kein Netz') : gesendet.add(m))));
    Future<void> senden(String text) async {
      await t.enterText(find.byType(TextField), text);
      await t.tap(find.text('Senden'));
      await t.pumpAndSettle();
    }

    await senden('kurz');
    expect(find.textContaining('genauer'), findsOneWidget);
    await senden('Der Kalender lädt nicht');
    expect(find.text('kein Netz'), findsOneWidget);
    expect(find.text('Der Kalender lädt nicht'), findsOneWidget);
    kaputt = false;
    await senden('Der Kalender lädt nicht');
    expect(gesendet.single['text'], 'Der Kalender lädt nicht');
    expect(find.text('Der Kalender lädt nicht'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
