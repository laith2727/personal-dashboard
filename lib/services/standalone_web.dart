import 'package:web/web.dart' as web;

/// Vom Home-Bildschirm gestartet: dann ist die App schon installiert.
bool get alsAppGestartet => web.window.matchMedia('(display-mode: standalone)').matches;
