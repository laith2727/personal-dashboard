import 'dart:io';

import 'sync_transport.dart';

SyncTransport create(String pfad) => _Ordner(pfad);

/// Eine Datei in einem Ordner, den ein Dienst wie iCloud Drive, Dropbox, OneDrive, Google Drive oder Syncthing abgleicht.
class _Ordner implements SyncTransport {
  _Ordner(this.pfad);
  final String pfad;

  File get _datei => File('$pfad${Platform.pathSeparator}personal_dashboard_sync.json');

  @override
  Future<String?> download() async => await _datei.exists() ? _datei.readAsString() : null;

  @override
  Future<bool> upload(String inhalt) async {
    final tmp = File('${_datei.path}.tmp');
    await tmp.writeAsString(inhalt, flush: true);
    await tmp.rename(_datei.path);
    return true;
  }
}
