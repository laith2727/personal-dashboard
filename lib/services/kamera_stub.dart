import 'package:flutter/services.dart';

/// Android-App: der Dokumentenscanner von Google erkennt die Ränder, entzerrt und kann mehrere Seiten.
Future<List<Uint8List>> seitenAufnehmen() async =>
    await const MethodChannel('pd/scan').invokeListMethod<Uint8List>('scanne') ?? const [];
