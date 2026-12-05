import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/services/zugang.dart';

void main() {
  test('Betreiberzugang gilt nur ohne eigenen und wird nirgends gespeichert', () {
    final vorher = Zugang.betreiberGoogle;
    addTearDown(() => Zugang.betreiberGoogle = vorher);
    Zugang.betreiberGoogle = (id: 'betreiber', geheimnis: 'b-geheim');
    final ohne = Zugang();
    expect((ohne.googleId, ohne.googleGeheimnis, ohne.eigenerGoogle), ('betreiber', 'b-geheim', false));
    expect(ohne.werte, isEmpty);
    final eigen = Zugang({'google_id': 'meine', 'google_geheimnis': 'm'});
    expect((eigen.googleId, eigen.googleGeheimnis, eigen.eigenerGoogle), ('meine', 'm', true));
    expect(eigen.mit({'google_id': '', 'google_geheimnis': ''}).googleId, 'betreiber');
    Zugang.betreiberGoogle = (id: '', geheimnis: '');
    expect(Zugang().googleId, '');
    // ein Build mit ID, aber ohne Schlüssel zeigt keinen Knopf, der dann scheitert
    expect(Zugang.vollstaendig('id', '').id, '');
    expect(Zugang.vollstaendig('id', 'g').id, 'id');
  });
}
