import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Öffnet die Google-Anmeldung in einem kleinen Fenster und wartet auf die Antwort von `oauth/token.html`.
Future<Map<String, String>> googleFenster(Uri url) async {
  final fenster = web.window.open(url.toString(), 'pd-google', 'popup,width=520,height=680');
  if (fenster == null) throw Exception('Der Browser hat das Anmeldefenster blockiert. Erlauben Sie Pop-ups für diese Seite.');
  final fertig = Completer<Map<String, String>>();
  void annehmen(web.Event e) {
    final m = e as web.MessageEvent;
    if (m.origin != web.window.location.origin) return;
    final d = m.data.dartify();
    if (d is! Map || d['typ'] != 'pd-google' || fertig.isCompleted) return;
    fertig.complete({for (final x in d.entries) '${x.key}': '${x.value}'});
  }

  final hoerer = annehmen.toJS;
  web.window.addEventListener('message', hoerer);
  final wacht = Timer.periodic(const Duration(milliseconds: 700), (_) {
    if (fenster.closed && !fertig.isCompleted) {
      // die Nachricht kann kurz nach dem Schließen ankommen
      Future<void>.delayed(const Duration(milliseconds: 800), () {
        if (!fertig.isCompleted) fertig.completeError(Exception('Die Google-Anmeldung wurde abgebrochen.'));
      });
    }
  });
  try {
    return await fertig.future.timeout(const Duration(minutes: 5));
  } finally {
    wacht.cancel();
    web.window.removeEventListener('message', hoerer);
  }
}
