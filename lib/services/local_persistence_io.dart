import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'local_db.dart';

LocalPersistence createPersistence([String name = 'personal_dashboard_daten.json']) => _Datei(name);

/// Eine JSON-Datei im Programmdaten-Ordner des Nutzers, geschrieben über eine Zwischendatei,
/// damit ein Absturz beim Speichern die Daten nicht zerstört.
class _Datei implements LocalPersistence {
  _Datei(this._name);
  final String _name;

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    return File('${dir.path}${Platform.pathSeparator}$_name');
  }

  @override
  Future<String?> load() async {
    final f = await _file();
    return await f.exists() ? f.readAsString() : null;
  }

  @override
  Future<void> save(String json) async {
    final f = await _file();
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(json, flush: true);
    if (await f.exists()) {
      await f.copy('${f.path}.bak'); // eine Sicherungskopie des vorigen Stands
    }
    await tmp.rename(f.path);
  }
}
