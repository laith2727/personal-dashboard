import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/views/widgets/app_laden.dart';

void main() {
  test('Adresse zeigt auf die Datei des neuesten Releases', () {
    expect(appAdresse(TargetPlatform.macOS),
        'https://github.com/laith2727/personal-dashboard/releases/latest/download/Personal-Dashboard-macOS.zip');
    expect(appAdresse(TargetPlatform.android), endsWith('.apk'));
  });

  for (final (p, knopf) in [
    (TargetPlatform.macOS, 'App für macOS laden'),
    (TargetPlatform.windows, 'App für Windows laden'),
    (TargetPlatform.android, 'App für Android laden'),
    (TargetPlatform.iOS, 'Als App auf iPhone oder iPad'),
  ]) {
    testWidgets('Hinweis und Seite passen zu $p (Handybreite)', (t) async {
      debugDefaultTargetPlatformOverride = p;
      t.view.physicalSize = const Size(360, 740);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(const MaterialApp(home: Scaffold(body: LadenHinweis())));
      expect(find.text(knopf), findsOneWidget);
      await t.pumpWidget(const MaterialApp(home: LadenView()));
      await t.pumpAndSettle();
      expect(find.textContaining('Zum Home-Bildschirm', skipOffstage: false), findsWidgets);
      expect(t.takeException(), isNull);
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets('Einstieg im Browser: erst Download, nach „Im Browser weitermachen“ die Seite, danach direkt', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await t.pumpWidget(const MaterialApp(home: LadenEinstieg(imWeb: true, child: Text('Inhalt der App'))));
    expect(find.text('App für macOS laden'), findsOneWidget);
    expect(find.text('Inhalt der App'), findsNothing);
    await t.tap(find.text('Im Browser weitermachen'));
    await t.pump();
    expect(find.text('Inhalt der App'), findsOneWidget);
    await t.pumpWidget(
        const MaterialApp(home: LadenEinstieg(key: ValueKey(2), imWeb: true, child: Text('Inhalt der App'))));
    expect(find.text('Inhalt der App'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Mit Konto steht der Hinweis zum Dock da, ohne Konto nicht', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await t.pumpWidget(const MaterialApp(home: LadenView(mitKonto: true)));
    expect(find.textContaining('Zum Dock hinzufügen'), findsOneWidget);
    await t.pumpWidget(const MaterialApp(home: LadenView(mitKonto: false)));
    expect(find.textContaining('Zum Dock hinzufügen'), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });
}
