import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/scanner.dart';
import 'package:personal_dashboard/services/supabase_service.dart';
import 'package:personal_dashboard/views/widgets/anhang_dialog.dart';

class _Mem implements LocalPersistence {
  String? d;
  @override
  Future<String?> load() async => d;
  @override
  Future<void> save(String j) async => d = j;
}

void main() {
  final seite = img.encodeJpg(img.Image(width: 2000, height: 2800));

  test('eine Seite wird ein Bild, mehrere ein PDF; zu viel wird abgelehnt', () async {
    final eine = await scanAnhang([seite], 'Rechnung');
    expect((eine.name, eine.mime), ('Rechnung.jpg', 'image/jpeg'));
    final zwei = await scanAnhang([seite, seite], 'Rechnung');
    expect((zwei.name, ascii.decode(zwei.bytes.sublist(0, 4))), ('Rechnung.pdf', '%PDF'));
    expect(zwei.bytes.length, lessThan(1500000));
    await expectLater(scanAnhang([seite, seite], 'x', hoechstens: 12000), throwsException);
  });

  testWidgets('Scannen gibt es auf dem Handy, nicht am Mac; der Scan landet beim Kunden', (t) async {
    LocalDb.instance = LocalDb(_Mem());
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('pd/scan'), (_) async => [Uint8List.fromList(img.encodeJpg(img.Image(width: 40, height: 60)))]);
    Widget app() => const MaterialApp(home: Scaffold(body: AnhangListe(art: 'kundenbeleg', bezug: 'k', knopf: 'Datei hinzufügen')));
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await t.pumpWidget(app());
    await t.pumpAndSettle();
    expect(find.text('Scannen'), findsNothing);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(app());
    await t.pumpAndSettle();
    await t.tap(find.text('Scannen'));
    await t.pumpAndSettle();
    expect((await SupabaseService.getExtras('kundenbeleg', bezug: 'k')).single.text('name'), startsWith('Scan '));
    debugDefaultTargetPlatformOverride = null;
    expect(t.takeException(), isNull);
  });
}
