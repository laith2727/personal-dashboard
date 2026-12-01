import 'local_db.dart';

/// Web: nur im Arbeitsspeicher (der lokale Modus ist für die Desktop-Version gedacht).
final _speicher = <String, String>{};

LocalPersistence createPersistence([String name = 'personal_dashboard_daten.json']) => _Memory(name);

class _Memory implements LocalPersistence {
  _Memory(this._name);
  final String _name;
  @override
  Future<String?> load() async => _speicher[_name];
  @override
  Future<void> save(String json) async => _speicher[_name] = json;
}
