import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/services/local_persistence_io.dart';

void main() {
  test('eine Sicherung je Tag, sieben bleiben, Löschen räumt alles weg', () async {
    final dir = await Directory.systemTemp.createTemp('pd');
    var tag = DateTime(2026, 12, 1);
    final s = DateiSpeicher('d.json', ordner: () async => dir, jetzt: () => tag);
    for (var i = 0; i < 12; i++) {
      tag = DateTime(2026, 12, 1 + i);
      await s.save('{"a":$i}');
      await s.save('{"a":$i,"b":1}');
    }
    final sicher = Directory('${dir.path}/sicherungen-d.json');
    expect(sicher.listSync().length, 7);
    expect(await s.load(), '{"a":11,"b":1}');

    await s.save('{}');
    await s.save('{}');
    expect(sicher.existsSync(), false);
    final reste = dir.listSync().whereType<File>().map((f) => f.readAsStringSync()).join();
    expect(reste, isNot(contains('"a"')));
    await dir.delete(recursive: true);
  });
}
