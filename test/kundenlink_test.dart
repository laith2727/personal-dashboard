import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/models/customer.dart';
import 'package:personal_dashboard/services/kundenlink.dart';

void main() {
  test('Angaben des Kunden ersetzen nur ausgefüllte Felder, Notizen bleiben', () {
    final c = Customer(id: '1', name: 'Ada', telefon: '123', notizen: 'intern', createdAt: DateTime(2026));
    final neu = Kundenlink.mitAngaben(c, {'name': 'Ada L.', 'telefon': ' ', 'email': 'a@b.de', 'instagram': '@ada', 'notizen': 'x'});
    expect([neu.id, neu.name, neu.telefon, neu.email, neu.instagramHandle, neu.notizen], ['1', 'Ada L.', '123', 'a@b.de', 'ada', 'intern']);
  });

  test('Kennungen sind lang genug und verschieden', () {
    expect(Kundenlink.kennung(), matches(r'^[A-Za-z0-9]{22}$'));
    expect(Kundenlink.kennung(10), isNot(Kundenlink.kennung(10)));
  });
}
