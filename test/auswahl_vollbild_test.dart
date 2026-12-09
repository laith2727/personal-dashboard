import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:personal_dashboard/models/project.dart';
import 'package:personal_dashboard/models/shotlist.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/supabase_service.dart';
import 'package:personal_dashboard/views/tools/shotlist_view.dart';
import 'package:personal_dashboard/views/widgets/vollbild.dart';

class _Mem implements LocalPersistence {
  String? t;
  @override
  Future<String?> load() async => t;
  @override
  Future<void> save(String json) async => t = json;
}

Future<void> _warte(WidgetTester t) async {
  for (var i = 0; i < 5; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  testWidgets('Shotlist: lange drücken, mehrere wählen, gemeinsam löschen', (t) async {
    t.view.physicalSize = const Size(1200, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final p = await t.runAsync(() async {
      await initializeDateFormatting('de_DE');
      LocalDb.instance = LocalDb(_Mem());
      final p = await SupabaseService.saveProject(Project(titel: 'Dreh', typ: ProjektTyp.values.first));
      await SupabaseService.saveShotlist(p.copyWith(shotlist: [
        for (final n in ['Eins', 'Zwei', 'Drei']) ShotlistScene(beschreibung: n)
      ]));
      return p;
    });
    await t.pumpWidget(MaterialApp(home: ShotlistView(project: p!)));
    await _warte(t);

    await t.longPress(find.text('1. Eins'));
    await t.pump();
    expect(find.text('1 ausgewählt'), findsOneWidget);
    await t.tap(find.text('3. Drei'));
    await t.pump();
    expect(find.text('2 ausgewählt'), findsOneWidget);
    await t.tap(find.byTooltip('Ausgewählte löschen'));
    await _warte(t);
    await t.tap(find.widgetWithText(FilledButton, 'Löschen'));
    await _warte(t);

    final rest = await t.runAsync(() async => (await SupabaseService.getProjects()).single.shotlist);
    expect(rest!.map((s) => s.beschreibung), ['Zwei']);
    expect(find.textContaining('ausgewählt'), findsNothing);
  });

  testWidgets('Anhang öffnet sich im Vollbild und lässt sich schließen', (t) async {
    final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=');
    await t.pumpWidget(MaterialApp(
        home: Builder(builder: (c) => TextButton(onPressed: () => zeigeVollbild(c, png, 'Beleg.png'), child: const Text('auf')))));
    await t.tap(find.text('auf'));
    await _warte(t);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await t.tap(find.byTooltip('Schließen'));
    await _warte(t);
    expect(find.byType(InteractiveViewer), findsNothing);
  });
}
