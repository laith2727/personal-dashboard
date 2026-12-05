import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/services/abgleich.dart';
import 'package:personal_dashboard/services/darstellung.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/supabase_service.dart';
import 'package:personal_dashboard/views/widgets/abgleich_hinweis.dart';

class _Mem implements LocalPersistence {
  String? d;
  @override
  Future<String?> load() async => d;
  @override
  Future<void> save(String j) async => d = j;
}

void main() {
  testWidgets('Fehler beim Abgleich steht auf der Startseite, sonst nichts', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: AbgleichHinweis())));
    expect(find.byType(Card), findsNothing);
    Abgleich.instance.einstellung = const AbgleichEinstellung(art: 'google');
    Abgleich.instance.status.value = const AbgleichStatus(fehler: 'Google ist nicht verbunden.');
    await t.pump();
    expect(find.textContaining('Google ist nicht verbunden.'), findsOneWidget);
    Abgleich.instance.status.value = AbgleichStatus(zuletzt: DateTime(2026));
    await t.pump();
    expect(find.byType(Card), findsNothing);
    Abgleich.instance.einstellung = const AbgleichEinstellung();
  });

  test('die Darstellung kommt über die Daten auf andere Geräte', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    LocalDb.instance = LocalDb(_Mem());
    Darstellung.modus.value = ThemeMode.dark;
    await SupabaseService.saveExtra('darstellung', {'modus': 'light'});
    try {
      await Darstellung.ausDaten();
    } catch (_) {} // die Datei dahinter gibt es im Test nicht
    expect(Darstellung.modus.value, ThemeMode.light);
  });
}
