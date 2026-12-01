import 'dart:convert';

/// Erkennt eine Sitzung, die gerade über den Link „Passwort zurücksetzen“ entstanden ist:
/// Anmeldung per Einmal-Code (amr „otp“), höchstens 2 Minuten alt, und für das Konto wurde ein Reset angefordert.
/// Fängt den Fall ab, dass das Ereignis beim Start verpasst wird.
bool istRecoverySitzung(String accessToken, String? recoverySentAt, DateTime jetzt) {
  if (recoverySentAt == null) return false;
  try {
    final teile = accessToken.split('.');
    if (teile.length != 3) return false;
    final payload = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(teile[1])))) as Map;
    final amr = payload['amr'];
    final iat = payload['iat'];
    if (amr is! List || amr.isEmpty || iat is! num) return false;
    final letzte = amr.first; // GoTrue listet die jüngste Methode zuerst
    final methode = letzte is Map ? letzte['method'] : null;
    final alter = jetzt.millisecondsSinceEpoch ~/ 1000 - iat.toInt();
    return methode == 'otp' && alter >= 0 && alter < 120;
  } catch (_) {
    return false;
  }
}
