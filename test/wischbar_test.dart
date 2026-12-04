import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/views/widgets/wischbar.dart';

void main() {
  testWidgets('wischen zeigt Knöpfe, durchwischen löscht, kurz wischen nicht', (t) async {
    final rufe = <String>[];
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ListView(children: [
      for (final n in ['a', 'b'])
        Wischbar(
          key: ValueKey(n),
          aktionen: [WischAktion('Bearbeiten', Icons.edit, () => rufe.add('edit $n')), WischAktion.loeschen(() => rufe.add('weg $n'))],
          child: ListTile(title: Text('Zeile $n'), onTap: () => rufe.add('auf $n')),
        ),
    ]))));
    await t.drag(find.text('Zeile a'), const Offset(-40, 0));
    await t.pumpAndSettle();
    expect(find.text('Löschen'), findsNothing);
    await t.drag(find.text('Zeile a'), const Offset(-200, 0));
    await t.pumpAndSettle();
    await t.tap(find.text('Bearbeiten'));
    await t.pumpAndSettle();
    expect(rufe, ['edit a']);
    // nur eine Zeile ist offen, ein Tipp schließt sie, statt sie zu öffnen
    await t.drag(find.text('Zeile a'), const Offset(-200, 0));
    await t.pumpAndSettle();
    await t.drag(find.text('Zeile b'), const Offset(-200, 0));
    await t.pumpAndSettle();
    expect(find.text('Löschen'), findsOneWidget);
    await t.tapAt(t.getCenter(find.byKey(const ValueKey('b'))) - const Offset(300, 0));
    await t.pumpAndSettle();
    expect(rufe, ['edit a']);
    expect(find.text('Löschen'), findsNothing);
    await t.drag(find.text('Zeile a'), const Offset(-700, 0));
    await t.pumpAndSettle();
    expect(rufe, ['edit a', 'weg a']);
    expect(t.takeException(), isNull);
  });
}
