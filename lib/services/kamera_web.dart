import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Im Browser (iPhone, iPad, Android): die Kamera nimmt eine Seite auf.
/// shortcut: ohne Randerkennung; dafür bräuchte es eine native iPhone-App mit dem Scanner von Apple.
Future<List<Uint8List>> seitenAufnehmen() {
  final feld = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'image/*'
    ..setAttribute('capture', 'environment');
  final fertig = Completer<List<Uint8List>>();
  feld.addEventListener(
      'change',
      ((web.Event _) {
        final datei = feld.files?.item(0);
        if (datei == null) return fertig.complete(const []);
        datei.arrayBuffer().toDart.then((b) => fertig.complete([b.toDart.asUint8List()]), onError: fertig.completeError);
      }).toJS);
  feld.addEventListener(
      'cancel',
      ((web.Event _) {
        if (!fertig.isCompleted) fertig.complete(const []);
      }).toJS);
  feld.click(); // muss unmittelbar aus dem Antippen heraus geschehen
  return fertig.future;
}
