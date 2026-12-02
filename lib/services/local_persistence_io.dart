import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'local_db.dart';

LocalPersistence createPersistence([String name = 'personal_dashboard_daten.json']) => DateiSpeicher(name);

/// Eine JSON-Datei im Programmdaten-Ordner des Nutzers, geschrieben über eine Zwischendatei,
/// damit ein Absturz beim Speichern die Daten nicht zerstört. Dazu eine Sicherung je Tag, die letzten sieben bleiben.
class DateiSpeicher implements LocalPersistence {
  DateiSpeicher(this._name, {Future<Directory> Function()? ordner, DateTime Function()? jetzt})
      : _ordner = ordner ?? getApplicationSupportDirectory,
        _jetzt = jetzt ?? DateTime.now;

  final String _name;
  final Future<Directory> Function() _ordner;
  final DateTime Function() _jetzt;
  static const behalten = 7;

  Future<File> _file() async {
    final dir = await _ordner();
    await dir.create(recursive: true);
    return File('${dir.path}${Platform.pathSeparator}$_name');
  }

  Directory _sicherungen(File f) => Directory('${f.parent.path}${Platform.pathSeparator}sicherungen-$_name');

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
    final alle = _sicherungen(f);
    if (json == '{}') {
      // Alles gelöscht: dann dürfen auch keine alten Stände liegen bleiben
      if (await alle.exists()) await alle.delete(recursive: true);
    } else if (await f.exists()) {
      final tag = _jetzt().toIso8601String().substring(0, 10);
      final heute = File('${alle.path}${Platform.pathSeparator}$tag.json');
      if (!await heute.exists()) {
        await alle.create();
        await f.copy(heute.path); // Stand vor der ersten Änderung des Tages
        final liste = (await alle.list().toList()).whereType<File>().toList()..sort((a, b) => a.path.compareTo(b.path));
        for (final alt in liste.take(liste.length > behalten ? liste.length - behalten : 0)) {
          await alt.delete();
        }
      }
    }
    if (await f.exists()) {
      await f.copy('${f.path}.bak'); // der Stand direkt vor diesem Speichern
    }
    await tmp.rename(f.path);
  }
}
