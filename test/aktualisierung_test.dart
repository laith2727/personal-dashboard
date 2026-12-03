import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:personal_dashboard/services/aktualisierung.dart';

void main() {
  test('Versionsnummer passt zu pubspec.yaml', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('\nversion: ${Aktualisierung.version}+'));
  });

  test('Update nur bei neuerer Version mit passender Datei', () async {
    http.Client antwort(String tag, [int status = 200]) => MockClient((_) async => http.Response(
        jsonEncode({
          'tag_name': tag,
          'assets': [
            {'name': 'app.zip'}
          ]
        }),
        status));
    Future<String?> suche(String tag, {String datei = 'app.zip', int status = 200}) =>
        Aktualisierung.suche(datei, jetzt: '0.9.1', client: antwort(tag, status));
    expect(await suche('v0.10.0'), '0.10.0');
    expect(await suche('v0.9.1'), isNull);
    expect(await suche('v0.9.0'), isNull);
    expect(await suche('v1.0.0', datei: 'andere.apk'), isNull);
    expect(await suche('v1.0.0', status: 403), isNull);
  });
}
