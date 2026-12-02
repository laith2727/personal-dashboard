import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/views/hilfe/hilfe_inhalt.dart';
import 'package:personal_dashboard/views/hilfe/hilfe_view.dart';
import 'package:personal_dashboard/views/shell/app_shell.dart';

void main() {
  test('jeder Bereich der Navigation hat eine Anleitung', () {
    final erklaert = {for (final t in hilfeThemen) t.route};
    for (final z in navigation.values.expand((l) => l)) {
      if (z.route == '/hilfe' || z.route == '/mail' || z.route == '/instagram') continue;
      expect(erklaert, contains(z.route), reason: z.name);
    }
  });

  testWidgets('Suche filtert, Schritte klappen auf, schmales Handy ohne Überlauf', (t) async {
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: HilfeView()));
    await t.enterText(find.byType(TextField), 'Shotlist');
    await t.pump();
    expect(find.text('Equipment'), findsNothing);
    await t.tap(find.text('Shotlist').last);
    await t.pumpAndSettle();
    expect(find.text('Bereich öffnen'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
