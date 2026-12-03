import 'dart:convert';

import 'package:http/http.dart' as http;

/// Fragt bei GitHub, ob es eine neuere Version der installierten App gibt.
class Aktualisierung {
  Aktualisierung._();

  /// Muss zur Version in pubspec.yaml passen (ein Test prüft das).
  static const version = '0.22.0';

  static const repo = String.fromEnvironment('UPDATE_REPO', defaultValue: 'laith2727/personal-dashboard');

  static bool neuer(String a, String b) {
    List<int> teile(String v) => [for (final t in v.replaceFirst('v', '').split('+').first.split('.')) int.tryParse(t) ?? 0];
    final x = teile(a), y = teile(b);
    for (var i = 0; i < 3; i++) {
      final p = i < x.length ? x[i] : 0, q = i < y.length ? y[i] : 0;
      if (p != q) return p > q;
    }
    return false;
  }

  /// Die neuere Version, sobald ihre [datei] zum Laden bereitliegt; sonst null, auch ohne Netz.
  static Future<String?> suche(String datei, {String jetzt = version, http.Client? client}) async {
    try {
      final r = await (client ?? http.Client()).get(Uri.parse('https://api.github.com/repos/$repo/releases/latest'),
          headers: {'Accept': 'application/vnd.github+json'}).timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) return null;
      final d = jsonDecode(r.body) as Map;
      final neu = '${d['tag_name']}'.replaceFirst('v', '');
      final da = (d['assets'] as List? ?? const []).any((a) => (a as Map)['name'] == datei);
      return da && neuer(neu, jetzt) ? neu : null;
    } catch (_) {
      return null;
    }
  }

  static Future<String?>? _stand;
  static DateTime? _gefragt;

  /// Höchstens alle sechs Stunden neu fragen.
  static Future<String?> pruefe(String datei) {
    final jetzt = DateTime.now();
    if (_stand == null || jetzt.difference(_gefragt!).inHours >= 6) {
      _gefragt = jetzt;
      _stand = suche(datei);
    }
    return _stand!;
  }
}
