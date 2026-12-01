class VertragVorlagen {
  VertragVorlagen._();

  static const nutzungsarten = {
    'privat': 'Nur private Nutzung des Auftraggebers',
    'web_social': 'Website und Social Media des Auftraggebers',
    'werbung': 'Print, Online und Werbung (zeitlich unbegrenzt)',
    'exklusiv': 'Exklusive, unbeschränkte Nutzung (Buy-out)',
  };

  static String _nutzungText(String key) => switch (key) {
        'privat' =>
          'Der Auftraggeber erhält ein einfaches, nicht übertragbares Nutzungsrecht für private, nicht kommerzielle Zwecke.',
        'web_social' =>
          'Der Auftraggeber erhält ein einfaches, nicht übertragbares Nutzungsrecht zur Veröffentlichung auf seiner eigenen Website und seinen eigenen Social-Media-Kanälen, zeitlich unbefristet.',
        'werbung' =>
          'Der Auftraggeber erhält ein einfaches, zeitlich und räumlich unbeschränktes Nutzungsrecht für Print, Online und Werbezwecke im eigenen Geschäftsbetrieb. Eine Weitergabe an Dritte bedarf der schriftlichen Zustimmung des Auftragnehmers.',
        _ =>
          'Der Auftraggeber erhält ein ausschließliches, zeitlich und räumlich unbeschränktes Nutzungsrecht für alle bekannten Nutzungsarten. Der Auftragnehmer behält das Recht, die Aufnahmen zur Eigenwerbung (Portfolio, Website, Social Media) zu verwenden.',
      };

  static String titelFuer(String typ, String? projekt) {
    final p = (projekt ?? '').isEmpty ? '' : ' – $projekt';
    return switch (typ) {
      'foto_auftrag' => 'Fotografie-Auftrag$p',
      'video_auftrag' => 'Videoproduktion$p',
      'model_release' => 'Model-Release$p',
      _ => 'Property-Release$p',
    };
  }

  static String erzeuge({
    required String typ,
    required String auftragnehmer,
    required String gegenpartei,
    required String projekt,
    required String ort,
    required String datum,
    String honorar = '',
    String nutzung = 'web_social',
    String termin = '',
    String location = '',
  }) {
    final an = auftragnehmer.isEmpty ? '[Auftragnehmer]' : auftragnehmer;
    final gp = gegenpartei.isEmpty ? '[Vertragspartner]' : gegenpartei;
    final pr = projekt.isEmpty ? '[Projekt]' : projekt;
    final h = honorar.isEmpty ? '[Betrag]' : honorar;
    final t = termin.isEmpty ? 'nach gesonderter Absprache' : termin;
    final l = location.isEmpty ? '[Ort / Adresse]' : location;

    switch (typ) {
      case 'foto_auftrag':
        return '''FOTOGRAFIE-AUFTRAG

zwischen

$an
(nachfolgend „Auftragnehmer“)

und

$gp
(nachfolgend „Auftraggeber“)

§ 1 Gegenstand
Der Auftragnehmer erstellt für den Auftraggeber fotografische Aufnahmen zum Projekt „$pr“. Termin: $t. Ort: $l.

§ 2 Leistung und Lieferung
Der Auftragnehmer liefert die vereinbarten Aufnahmen in bearbeiteter, digitaler Form. Auswahl, Bildgestaltung und Bearbeitung liegen im gestalterischen Ermessen des Auftragnehmers. Rohdateien werden nicht herausgegeben.

§ 3 Vergütung
Das Honorar beträgt $h zuzüglich ggf. gesetzlicher Umsatzsteuer. Die Rechnung ist innerhalb von 14 Tagen nach Erhalt ohne Abzug zu zahlen. Reise- und Nebenkosten werden gesondert nach Absprache berechnet.

§ 4 Nutzungsrechte
${_nutzungText(nutzung)}
Die Nutzungsrechte gehen erst nach vollständiger Bezahlung auf den Auftraggeber über. Das Urheberrecht verbleibt beim Auftragnehmer. Bei Veröffentlichung ist der Auftragnehmer als Urheber zu nennen, soweit nicht anders vereinbart.

§ 5 Mitwirkung und Rechte Dritter
Der Auftraggeber sorgt für Zutritt zu den Aufnahmeorten und holt, soweit erforderlich, Einwilligungen abgebildeter Personen und Eigentümer ein. Für Model- und Property-Releases stellt der Auftragnehmer auf Wunsch Vorlagen bereit.

§ 6 Terminverschiebung und Absage
Bei Absage durch den Auftraggeber weniger als 48 Stunden vor dem Termin kann der Auftragnehmer 50 % des vereinbarten Honorars berechnen. Bei Verhinderung durch höhere Gewalt wird ein Ersatztermin vereinbart.

§ 7 Eigenwerbung
Der Auftragnehmer darf die Aufnahmen zur Eigenwerbung (Portfolio, Website, Social Media) verwenden, sofern der Auftraggeber nicht ausdrücklich widerspricht.

§ 8 Haftung
Der Auftragnehmer haftet nur für Vorsatz und grobe Fahrlässigkeit. Bei Verlust von Datenträgern ist die Haftung auf den Auftragswert begrenzt. Der Auftragnehmer archiviert die Daten für 12 Monate, ohne dazu verpflichtet zu sein.

§ 9 Schlussbestimmungen
Änderungen und Ergänzungen bedürfen der Textform. Sollte eine Bestimmung unwirksam sein, bleibt die Wirksamkeit der übrigen Bestimmungen unberührt. Es gilt deutsches Recht.

$ort, den $datum''';

      case 'video_auftrag':
        return '''VIDEOPRODUKTIONS-VERTRAG

zwischen

$an
(nachfolgend „Auftragnehmer“)

und

$gp
(nachfolgend „Auftraggeber“)

§ 1 Gegenstand
Der Auftragnehmer produziert für den Auftraggeber ein Video zum Projekt „$pr“. Drehtermin: $t. Drehort: $l.

§ 2 Leistungsumfang
Der Leistungsumfang umfasst Konzeption nach Briefing, Dreh, Schnitt, Farbkorrektur und Tonbearbeitung sowie die Lieferung in einem gängigen digitalen Format. Es sind zwei Korrekturschleifen enthalten. Weitere Änderungen werden nach Aufwand berechnet.

§ 3 Vergütung
Das Honorar beträgt $h zuzüglich ggf. gesetzlicher Umsatzsteuer. Es werden 50 % bei Auftragserteilung und 50 % nach Abnahme fällig, jeweils zahlbar innerhalb von 14 Tagen. Reise- und Nebenkosten (zum Beispiel Musiklizenzen, Drohnengenehmigungen) werden gesondert berechnet.

§ 4 Abnahme
Gilt das Video nicht innerhalb von 7 Tagen nach Lieferung als beanstandet, gilt es als abgenommen.

§ 5 Nutzungsrechte
${_nutzungText(nutzung)}
Die Nutzungsrechte gehen erst nach vollständiger Bezahlung über. Rohmaterial wird nicht herausgegeben. Das Urheberrecht verbleibt beim Auftragnehmer.

§ 6 Mitwirkung und Rechte Dritter
Der Auftraggeber stellt Drehgenehmigungen sicher und holt Einwilligungen mitwirkender Personen ein. Der Auftragnehmer verwendet nur lizenzierte Musik und Materialien und weist Lizenzbedingungen aus.

§ 7 Terminverschiebung und Absage
Bei Absage weniger als 72 Stunden vor dem Dreh kann der Auftragnehmer 50 % des Honorars berechnen. Bei Wetterabhängigkeit wird ein Ersatztermin vereinbart.

§ 8 Eigenwerbung
Der Auftragnehmer darf Ausschnitte zur Eigenwerbung verwenden, sofern der Auftraggeber nicht ausdrücklich widerspricht.

§ 9 Haftung
Der Auftragnehmer haftet nur für Vorsatz und grobe Fahrlässigkeit. Für Ausfälle durch höhere Gewalt oder technische Defekte besteht kein Anspruch auf Schadensersatz.

§ 10 Schlussbestimmungen
Änderungen bedürfen der Textform. Die Unwirksamkeit einzelner Bestimmungen berührt die übrigen nicht. Es gilt deutsches Recht.

$ort, den $datum''';

      case 'model_release':
        return '''MODEL-RELEASE
Einwilligung zur Anfertigung und Verwendung von Bild- und Videoaufnahmen

Fotograf / Produktion:
$an

Abgebildete Person („Model“):
$gp

Projekt: $pr
Aufnahmedatum: $t
Aufnahmeort: $l

1. Einwilligung
Das Model willigt ein, dass der oben genannte Fotograf bzw. die Produktion Bild- und Videoaufnahmen des Models anfertigt und diese bearbeitet, vervielfältigt, veröffentlicht und verbreitet, im Rahmen des Projekts sowie zur Eigenwerbung des Fotografen (Portfolio, Website, Social Media, Print).

2. Umfang
Die Einwilligung gilt zeitlich unbefristet und räumlich unbeschränkt, soweit nicht abweichend vereinbart. Eine entstellende oder herabwürdigende Verwendung ist ausgeschlossen. Eine Weitergabe an Dritte zu gewerblichen Zwecken erfolgt nur im Rahmen des Projekts.

3. Vergütung
Das Model erhält folgende Gegenleistung: $h. Darüber hinaus bestehen keine Ansprüche auf Vergütung, es sei denn, es wurde schriftlich etwas anderes vereinbart.

4. Datenschutz und Widerruf
Die Verarbeitung personenbezogener Daten erfolgt nach der DSGVO. Das Model kann diese Einwilligung mit Wirkung für die Zukunft jederzeit widerrufen. Bereits veröffentlichte Inhalte werden im Rahmen des Zumutbaren entfernt; bereits gedruckte oder verbreitete Exemplare sind hiervon ausgenommen.

5. Minderjährige
Ist das Model minderjährig, ist zusätzlich die Unterschrift eines/einer Erziehungsberechtigten erforderlich.

6. Schlussbestimmungen
Änderungen bedürfen der Textform. Es gilt deutsches Recht.

$ort, den $datum''';

      default:
        return '''PROPERTY-RELEASE
Einwilligung zur Nutzung eines Ortes für Foto- und Videoaufnahmen

Fotograf / Produktion:
$an

Eigentümer / Berechtigter:
$gp

Projekt: $pr
Aufnahmeort: $l
Aufnahmetermin: $t

1. Erlaubnis
Der Eigentümer bzw. Berechtigte erlaubt dem Fotografen bzw. der Produktion, den oben genannten Ort zu den angegebenen Terminen für Foto- und Videoaufnahmen zu betreten und zu nutzen.

2. Verwendung der Aufnahmen
Die Aufnahmen dürfen zeitlich und räumlich unbeschränkt im Rahmen des Projekts und zur Eigenwerbung (Portfolio, Website, Social Media, Print) verwendet werden. Der Ort darf namentlich genannt werden, soweit nicht abweichend vereinbart.

3. Pflichten
Der Fotograf behandelt Räume und Einrichtung pfleglich, stellt den ursprünglichen Zustand wieder her und beachtet Hausordnung und Sicherheitsvorgaben. Schäden, die durch die Produktion entstehen, werden gemeldet und über die Haftpflichtversicherung des Fotografen reguliert.

4. Vergütung
Die Nutzung erfolgt gegen folgende Vergütung bzw. Gegenleistung: $h.

5. Schlussbestimmungen
Änderungen bedürfen der Textform. Es gilt deutsches Recht.

$ort, den $datum''';
    }
  }
}
