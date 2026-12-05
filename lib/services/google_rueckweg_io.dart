import 'dart:io';

/// Fester Anschluss: ein Google-Zugang vom Typ „Webanwendung“ verlangt die Weiterleitung auf die Stelle genau.
const rueckwegPort = 53682;

/// Nimmt die Antwort der Google-Anmeldung auf diesem Gerät entgegen (nur 127.0.0.1, ein Aufruf, 5 Minuten).
Future<Uri> warteAufRueckweg(Future<void> Function(String redirect) oeffnen) async {
  HttpServer server;
  try {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, rueckwegPort);
  } on SocketException {
    // belegt: Zugänge vom Typ „Desktop-App“ nehmen jeden Anschluss
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  }
  try {
    await oeffnen('http://127.0.0.1:${server.port}');
    final anfrage = await server
        .firstWhere((r) => r.uri.queryParameters.containsKey('code') || r.uri.queryParameters.containsKey('error'))
        .timeout(const Duration(minutes: 5));
    anfrage.response
      ..headers.contentType = ContentType.html
      ..write('<meta charset="utf-8"><body style="font-family:sans-serif;padding:3em">Anmeldung angekommen. Schließen Sie dieses Fenster (Kreuz oben links) oder wechseln Sie zurück zur App Personal Dashboard, dort wird sie abgeschlossen.</body>');
    await anfrage.response.close();
    return anfrage.uri;
  } finally {
    await server.close(force: true);
  }
}
