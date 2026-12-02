import 'dart:io';

/// Nimmt die Antwort der Google-Anmeldung auf diesem Gerät entgegen (nur 127.0.0.1, ein Aufruf, 5 Minuten).
/// [port]: fester Port, wenn der Dienst die Weiterleitung genau so eingetragen verlangt (TikTok).
Future<Uri> warteAufRueckweg(Future<void> Function(String redirect) oeffnen, {int port = 0}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  try {
    await oeffnen('http://127.0.0.1:${server.port}');
    final anfrage = await server
        .firstWhere((r) => r.uri.queryParameters.containsKey('code') || r.uri.queryParameters.containsKey('error'))
        .timeout(const Duration(minutes: 5));
    anfrage.response
      ..headers.contentType = ContentType.html
      ..write('<meta charset="utf-8"><body style="font-family:sans-serif;padding:3em">Fertig. Sie können dieses Fenster schließen und zur App zurückkehren.</body>');
    await anfrage.response.close();
    return anfrage.uri;
  } finally {
    await server.close(force: true);
  }
}
