import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:personal_dashboard/models/dokument.dart';
import 'package:personal_dashboard/models/profil.dart';
import 'package:personal_dashboard/services/pdf_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() => initializeDateFormatting('de_DE'));

  test('Rechnung als PDF mit den eingebauten Schriften', () async {
    final pdf = await PdfHelper.build(
        Dokument(typ: 'rechnung', nummer: 'R-2026-001', datum: DateTime(2026, 12, 2)), Profil(firmenname: 'Müller Foto'), null);
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');
    expect(String.fromCharCodes(pdf), contains('Inter'));
  });
}
