import '../models/customer.dart';
import '../models/dokument.dart';
import '../models/profil.dart';

/// Elektronische Rechnung im Format XRechnung (UBL 2.1, Norm EN 16931).
/// shortcut: nur Inland, ein Steuersatz je Rechnung, nicht amtlich geprüft; vor dem ersten Versand
/// mit einem Prüfwerkzeug (KoSIT-Validator) kontrollieren.
class ERechnung {
  ERechnung._();

  static bool _leer(String? s) => (s ?? '').trim().isEmpty;

  /// (Postleitzahl, Ort) aus „29485 Lemgow“; null, wenn nicht erkennbar.
  static (String, String)? plzOrt(String? s) {
    final m = RegExp(r'^\s*(\d{4,5})\s+(.+?)\s*$').firstMatch(s ?? '');
    return m == null ? null : (m[1]!, m[2]!);
  }

  /// Was fehlt, bevor eine gültige Datei entstehen kann.
  static List<String> fehlend(Dokument d, Profil p, Customer? k) => [
        if (d.typ != 'rechnung')
          'Nur Rechnungen können als E-Rechnung ausgegeben werden',
        if (_leer(p.firmenname) && _leer(p.inhaber))
          'Ihr Firmenname oder Name (Einstellungen)',
        if (_leer(p.adresse) || plzOrt(p.plzOrt) == null)
          'Ihre Anschrift mit Postleitzahl und Ort (Einstellungen)',
        if (_leer(p.email)) 'Ihre E-Mail-Adresse (Einstellungen)',
        if (_leer(p.telefon)) 'Ihre Telefonnummer (Einstellungen)',
        if (_leer(p.iban)) 'Ihre IBAN (Einstellungen)',
        if (_leer(p.ustId) && _leer(p.steuernummer))
          'Steuernummer oder USt-IdNr. (Einstellungen)',
        if (k == null) 'Ein Kunde an der Rechnung',
        if (k != null && (_leer(k.adresse) || plzOrt(k.plzOrt) == null))
          'Anschrift des Kunden mit Postleitzahl und Ort',
        if (k != null && _leer(k.email)) 'E-Mail-Adresse des Kunden',
        if (d.positionen.isEmpty) 'Mindestens eine Position',
        if (d.positionen
            .any((x) => x.einzelpreis < 0 || x.beschreibung.trim().isEmpty))
          'Jede Position braucht eine Beschreibung und einen Preis ab 0',
        if (!p.kleinunternehmer && d.ustSatz <= 0)
          'Ein USt-Satz über 0 Prozent (oder Kleinunternehmer in den Einstellungen)',
      ];

  static String _x(String s) => s
      .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '')
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');

  static double _cent(double v) => (v * 100).roundToDouble() / 100;
  static String _betrag(String tag, double v) =>
      '<cbc:$tag currencyID="EUR">${v.toStringAsFixed(2)}</cbc:$tag>';
  static String _tag(DateTime d) => d.toIso8601String().substring(0, 10);

  static String _partei(
          String name, String strasse, (String, String) ort, String email,
          {String steuer = '', String kontakt = ''}) =>
      '<cac:Party><cbc:EndpointID schemeID="EM">${_x(email)}</cbc:EndpointID>'
      '<cac:PostalAddress><cbc:StreetName>${_x(strasse)}</cbc:StreetName><cbc:CityName>${_x(ort.$2)}</cbc:CityName>'
      '<cbc:PostalZone>${ort.$1}</cbc:PostalZone><cac:Country><cbc:IdentificationCode>DE</cbc:IdentificationCode></cac:Country></cac:PostalAddress>'
      '$steuer<cac:PartyLegalEntity><cbc:RegistrationName>${_x(name)}</cbc:RegistrationName></cac:PartyLegalEntity>$kontakt</cac:Party>';

  static String xml(Dokument d, Profil p, Customer k) {
    final fehlt = fehlend(d, p, k);
    if (fehlt.isNotEmpty) throw Exception('Es fehlt: ${fehlt.join(', ')}');
    final satz = p.kleinunternehmer ? 0.0 : d.ustSatz;
    final zeilen = [for (final x in d.positionen) _cent(x.summe)];
    final netto = _cent(zeilen.fold(0.0, (a, b) => a + b));
    final steuer = _cent(netto * satz / 100);
    final kategorie = satz > 0 ? 'S' : 'E';
    String klasse(String tag, {bool grund = false}) =>
        '<cac:$tag><cbc:ID>$kategorie</cbc:ID><cbc:Percent>${satz.toStringAsFixed(0)}</cbc:Percent>'
        '${grund && satz == 0 ? '<cbc:TaxExemptionReason>Gemäß § 19 UStG wird keine Umsatzsteuer berechnet.</cbc:TaxExemptionReason>' : ''}'
        '<cac:TaxScheme><cbc:ID>VAT</cbc:ID></cac:TaxScheme></cac:$tag>';
    final name = _leer(p.firmenname) ? p.inhaber! : p.firmenname!;
    final steuerNr = !_leer(p.ustId)
        ? '<cac:PartyTaxScheme><cbc:CompanyID>${_x(p.ustId!.replaceAll(' ', ''))}</cbc:CompanyID><cac:TaxScheme><cbc:ID>VAT</cbc:ID></cac:TaxScheme></cac:PartyTaxScheme>'
        : '<cac:PartyTaxScheme><cbc:CompanyID>${_x(p.steuernummer!)}</cbc:CompanyID><cac:TaxScheme><cbc:ID>FC</cbc:ID></cac:TaxScheme></cac:PartyTaxScheme>';
    final kontakt =
        '<cac:Contact><cbc:Name>${_x(_leer(p.inhaber) ? name : p.inhaber!)}</cbc:Name>'
        '<cbc:Telephone>${_x(p.telefon!)}</cbc:Telephone><cbc:ElectronicMail>${_x(p.email!)}</cbc:ElectronicMail></cac:Contact>';
    final kunde = _leer(k.unternehmen) ? k.name : k.unternehmen!;

    final b = StringBuffer('<?xml version="1.0" encoding="UTF-8"?>\n'
        '<ubl:Invoice xmlns:ubl="urn:oasis:names:specification:ubl:schema:xsd:Invoice-2" '
        'xmlns:cac="urn:oasis:names:specification:ubl:schema:xsd:CommonAggregateComponents-2" '
        'xmlns:cbc="urn:oasis:names:specification:ubl:schema:xsd:CommonBasicComponents-2">\n'
        '<cbc:CustomizationID>urn:cen.eu:en16931:2017#compliant#urn:xeinkauf.de:kosit:xrechnung_3.0</cbc:CustomizationID>\n'
        '<cbc:ProfileID>urn:fdc:peppol.eu:2017:poacc:billing:01:1.0</cbc:ProfileID>\n'
        '<cbc:ID>${_x(d.nummer)}</cbc:ID>\n'
        '<cbc:IssueDate>${_tag(d.datum)}</cbc:IssueDate>\n'
        '<cbc:DueDate>${_tag(d.faelligAm ?? d.datum.add(const Duration(days: 14)))}</cbc:DueDate>\n'
        '<cbc:InvoiceTypeCode>380</cbc:InvoiceTypeCode>\n'
        '${_leer(d.notizen) ? '' : '<cbc:Note>${_x(d.notizen!)}</cbc:Note>\n'}'
        '<cbc:DocumentCurrencyCode>EUR</cbc:DocumentCurrencyCode>\n'
        '<cbc:BuyerReference>${_x(kunde)}</cbc:BuyerReference>\n'
        '<cac:AccountingSupplierParty>${_partei(name, p.adresse!, plzOrt(p.plzOrt)!, p.email!, steuer: steuerNr, kontakt: kontakt)}</cac:AccountingSupplierParty>\n'
        '<cac:AccountingCustomerParty>${_partei(kunde, k.adresse!, plzOrt(k.plzOrt)!, k.email!)}</cac:AccountingCustomerParty>\n'
        '<cac:Delivery><cbc:ActualDeliveryDate>${_tag(d.datum)}</cbc:ActualDeliveryDate></cac:Delivery>\n'
        '<cac:PaymentMeans><cbc:PaymentMeansCode>58</cbc:PaymentMeansCode><cbc:PaymentID>${_x(d.nummer)}</cbc:PaymentID>'
        '<cac:PayeeFinancialAccount><cbc:ID>${_x(p.iban!.replaceAll(' ', ''))}</cbc:ID></cac:PayeeFinancialAccount></cac:PaymentMeans>\n'
        '<cac:TaxTotal>${_betrag('TaxAmount', steuer)}<cac:TaxSubtotal>${_betrag('TaxableAmount', netto)}${_betrag('TaxAmount', steuer)}'
        '${klasse('TaxCategory', grund: true)}</cac:TaxSubtotal></cac:TaxTotal>\n'
        '<cac:LegalMonetaryTotal>${_betrag('LineExtensionAmount', netto)}${_betrag('TaxExclusiveAmount', netto)}'
        '${_betrag('TaxInclusiveAmount', netto + steuer)}${_betrag('PayableAmount', netto + steuer)}</cac:LegalMonetaryTotal>\n');
    for (var i = 0; i < d.positionen.length; i++) {
      final x = d.positionen[i];
      b.write(
          '<cac:InvoiceLine><cbc:ID>${i + 1}</cbc:ID><cbc:InvoicedQuantity unitCode="C62">${x.menge}</cbc:InvoicedQuantity>'
          '${_betrag('LineExtensionAmount', zeilen[i])}<cac:Item><cbc:Name>${_x(x.beschreibung)}</cbc:Name>${klasse('ClassifiedTaxCategory')}</cac:Item>'
          '<cac:Price><cbc:PriceAmount currencyID="EUR">${x.einzelpreis}</cbc:PriceAmount></cac:Price></cac:InvoiceLine>\n');
    }
    b.write('</ubl:Invoice>\n');
    return b.toString();
  }
}
