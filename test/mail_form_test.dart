import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/zugang.dart';
import 'package:personal_dashboard/views/tools/mail_view.dart';

class _Mem implements LocalPersistence {
  String? d;
  @override
  Future<String?> load() async => d;
  @override
  Future<void> save(String j) async => d = j;
}

void main() {
  testWidgets('E-Mail-Vorlagen: Sie oder Du, auf dem Handy', (t) async {
    expect(anrede('Erika Musterfrau', du: true), 'Hallo Erika,');
    expect(anrede(null, du: false), 'Sehr geehrte Damen und Herren,');
    LocalDb.instance = LocalDb(_Mem());
    Zugang.speicher = _Mem();
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: MailView()));
    await t.pumpAndSettle();
    expect(find.textContaining('vielen Dank für Ihre Anfrage', skipOffstage: false), findsOneWidget);
    await t.tap(find.text('Persönlich (Du)'));
    await t.pumpAndSettle();
    expect(find.textContaining('vielen Dank für deine Anfrage', skipOffstage: false), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
