import 'package:web/web.dart' as web;

/// Vom Home-Bildschirm gestartet: dann ist die App schon installiert.
bool get alsAppGestartet => web.window.matchMedia('(display-mode: standalone)').matches;

/// Die Download-Seite zum Einstieg wurde in diesem Browser schon weggeklickt.
bool get ladenGesehen => web.window.localStorage.getItem('laden_gesehen') != null;
void merkeLadenGesehen() => web.window.localStorage.setItem('laden_gesehen', '1');
