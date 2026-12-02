import 'package:web/web.dart' as web;

import 'local_db.dart';

/// Browser (auch „Zum Home-Bildschirm“ auf iPhone und iPad): Speicherung im localStorage.
/// shortcut: localStorage fasst etwa 5 MB; bei größeren Datenmengen auf IndexedDB umstellen.
LocalPersistence createPersistence([String name = 'personal_dashboard_daten.json']) => _Browser(name);

class _Browser implements LocalPersistence {
  _Browser(this._name);
  final String _name;

  @override
  Future<String?> load() async => web.window.localStorage.getItem(_name);

  @override
  Future<void> save(String json) async {
    // Den Browser bitten, die Daten nicht bei Platzmangel zu verwerfen
    web.window.navigator.storage.persist();
    try {
      web.window.localStorage.setItem(_name, json);
    } catch (_) {
      throw Exception('Der Speicher des Browsers ist voll. Bitte exportieren Sie Ihre Daten.');
    }
  }
}
