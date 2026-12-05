import 'package:flutter/material.dart';

import 'local_persistence_stub.dart' if (dart.library.io) 'local_persistence_io.dart' as persist;
import 'supabase_service.dart';

/// Hell, dunkel oder wie das System. Die Wahl wird mit abgeglichen; die Datei dient dem Start vor der Anmeldung.
class Darstellung {
  Darstellung._();
  static final modus = ValueNotifier<ThemeMode>(ThemeMode.dark);
  static final _speicher = persist.createPersistence('darstellung.json');

  static Future<void> laden() async {
    try {
      final w = (await _speicher.load())?.trim();
      modus.value = ThemeMode.values.firstWhere((m) => m.name == w, orElse: () => ThemeMode.dark);
    } catch (_) {} // ohne gespeicherte Wahl bleibt es dunkel
  }

  static Future<void> setze(ThemeMode m) async {
    modus.value = m;
    await _speicher.save(m.name);
    try {
      final alt = (await SupabaseService.getExtras('darstellung')).lastOrNull;
      await SupabaseService.saveExtra('darstellung', {'modus': m.name}, id: alt?.id ?? '');
    } catch (_) {} // ohne Daten gilt die Wahl nur hier
  }

  /// Übernimmt die abgeglichene Wahl.
  static Future<void> ausDaten() async {
    final w = (await SupabaseService.getExtras('darstellung')).lastOrNull?.text('modus');
    final m = ThemeMode.values.where((m) => m.name == w).firstOrNull;
    if (m == null || m == modus.value) return;
    modus.value = m;
    await _speicher.save(m.name);
  }
}
