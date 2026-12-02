{{flutter_js}}
{{flutter_build_config}}
// Ohne den veralteten Flutter-Service-Worker: er meldet sich selbst ab, lädt die Seite neu
// und verdrängt dabei unseren sw.js (Endlosschleife).
_flutter.loader.load();
