import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Android-App: der Dokumentenscanner von Google erkennt die Ränder, entzerrt und kann mehrere Seiten.
Future<List<Uint8List>> seitenAufnehmen() async {
  try {
    return await const MethodChannel('pd/scan').invokeListMethod<Uint8List>('scanne') ?? const [];
  } on PlatformException catch (e) {
    // keine technischen Zeilen auf dem Bildschirm
    debugPrint('Scanner: $e');
    throw Exception('Der Scanner ließ sich nicht öffnen. Er braucht aktuelle Google Play-Dienste.');
  }
}
