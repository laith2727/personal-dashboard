import 'package:http/http.dart' as http;

/// Kürzt einen Link über TinyURL. Der lange Link geht dabei an diesen Dienst.
/// shortcut: ohne Konto beim Dienst, daher keine eigenen Namen und kein Zurückziehen; die Galerie selbst bleibt sperrbar.
Future<String> kuerzeLink(String lang, {http.Client? client}) async {
  final c = client ?? http.Client();
  final r = await c
      .get(Uri.https('tinyurl.com', '/api-create.php', {'url': lang}))
      .timeout(const Duration(seconds: 10));
  final kurz = r.body.trim();
  // nur eine Adresse des Dienstes durchlassen, nichts, was sich dazwischenschiebt
  if (r.statusCode != 200 || !RegExp(r'^https://tinyurl\.com/[A-Za-z0-9_-]+$').hasMatch(kurz)) {
    throw Exception('Der Link ließ sich nicht kürzen.');
  }
  return kurz;
}
