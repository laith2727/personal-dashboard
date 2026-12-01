import 'local_db.dart';

/// Web: nur im Arbeitsspeicher (der lokale Modus ist für die Desktop-Version gedacht).
LocalPersistence createPersistence() => _Memory();

class _Memory implements LocalPersistence {
  String? _data;
  @override
  Future<String?> load() async => _data;
  @override
  Future<void> save(String json) async => _data = json;
}
