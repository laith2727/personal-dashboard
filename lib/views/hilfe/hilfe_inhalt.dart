/// Die Texte der Anleitung. Wer an einer Ansicht Beschriftungen ändert, passt sie hier mit an.
class HilfeThema {
  const HilfeThema(this.gruppe, this.titel, this.wozu, this.schritte, {this.route, this.link, this.nurLokal});

  final String gruppe;
  final String titel;
  final String wozu;
  final List<String> schritte;

  /// Ziel in der App für den Knopf „Bereich öffnen“.
  final String? route;

  /// Beschriftung und Adresse einer Seite im Web.
  final (String, String)? link;

  /// null: gilt in beiden Versionen.
  final bool? nurLokal;

  bool passt(String suche) =>
      suche.isEmpty || '$gruppe $titel $wozu ${schritte.join(' ')}'.toLowerCase().contains(suche.toLowerCase());
}

const hilfeThemen = <HilfeThema>[
  // Anfangen
  HilfeThema(
      'Anfangen',
      'Erste Schritte',
      'So richten Sie die App in wenigen Minuten ein.',
      [
        'Beim ersten Start lesen Sie die Hinweise zu Ihren Daten, setzen den Haken und tragen Namen, Tätigkeit und, wenn Sie möchten, die Angaben für Rechnungen ein.',
        'Legen Sie unter „Kunden“ Ihren ersten Kunden an und unter „Projekte“ Ihr erstes Projekt.',
        'Tragen Sie Termine im „Kalender“ ein. Die Startseite zeigt Ihnen dann jeden Tag, was ansteht.',
        'Für Instagram-Zahlen und den KI-Assistenten hinterlegen Sie unter „Einstellungen“, „Zugänge“ Ihre eigenen Schlüssel. Die Themen dazu finden Sie weiter unten.',
        'Erstellen Sie unter „Einstellungen“ eine Sicherung oder richten Sie den Abgleich ein, damit nichts verloren geht.',
        'Sind alle Punkte unter „Erste Schritte“ erledigt, verschwindet der Abschnitt von der Startseite.',
        'PDFs geben Sie über ein eigenes Fenster weiter: ansehen, speichern, per E-Mail, über WhatsApp oder drucken. Auf dem Handy übernimmt das Teilen-Menü des Systems.',
      ],
      route: '/dashboard'),
  HilfeThema('Anfangen', 'Aufbau und Navigation', 'Wo Sie was finden.', [
    'Auf breiten Fenstern steht links die Leiste mit Start, Suche, den Gruppen „Arbeit“, „Geschäft“ und „Konto“.',
    'Auf dem Handy liegen unten „Start“, „Projekte“, „Kalender“, „Kunden“ und „Mehr“. Unter „Mehr“ stehen alle übrigen Bereiche.',
    'Zu Beginn sehen Sie nur das Wesentliche. Weitere Bereiche wie Finanzen, Galerien, Verträge, Verknüpfungen oder den KI-Assistenten schalten Sie unter „Einstellungen“, Reiter „Profil“, mit „Menü anpassen“ ein.',
    'Fast alles, was Sie anlegen, lässt sich antippen oder über das Menü mit den drei Punkten bearbeiten und löschen. Vor dem Löschen fragt die App nach.',
  ]),
  HilfeThema('Anfangen', 'Installieren und aktualisieren', 'Die App für Mac, Windows, Android und iPhone.', [
    'Beim ersten Öffnen im Browser sehen Sie den passenden Download für Ihr System, auf iPhone und iPad eine Anleitung mit Bildern. Mit „Im Browser weitermachen“ nutzen Sie die Web-App; den Download finden Sie danach auf der Anmeldeseite.',
    'Am schnellsten über das Terminal, auch zum Aktualisieren. Mac, Programm „Terminal“: curl -fsSL https://raw.githubusercontent.com/laith2727/personal-dashboard/main/tools/install.sh | bash',
    'Windows, Programm „PowerShell“: irm https://raw.githubusercontent.com/laith2727/personal-dashboard/main/tools/install.ps1 | iex',
    'Beenden Sie die App vorher. Ihre Daten bleiben erhalten. Oder laden Sie die Dateien von Hand:',
    'Mac: ZIP-Datei entpacken und „Personal Dashboard“ in „Programme“ ziehen. Beim ersten Start mit Rechtsklick „Öffnen“ wählen. Blockiert macOS die App, gehen Sie in die Systemeinstellungen, „Datenschutz & Sicherheit“, „Dennoch öffnen“.',
    'Windows: ZIP-Datei mit „Alle extrahieren“ entpacken und die EXE-Datei starten. Bei der Warnung „Weitere Informationen“, dann „Trotzdem ausführen“.',
    'Android: Die APK-Datei öffnen und die Installation aus dieser Quelle erlauben.',
    'iPhone und iPad: personaldashboard.duckdns.org/lokal/ in Safari öffnen, „Teilen“ (eventuell im Menü neben der Adresse), „Zum Home-Bildschirm“ (eventuell unter „Mehr anzeigen“).',
    'Welche Version läuft, steht unten im Menü (auf dem Handy unter „Mehr“). Gibt es eine neue Version, zeigt die installierte App auf der Startseite „Update verfügbar“. Laden Sie die neue Datei und ersetzen Sie die alte App; am Mac geht es auch mit dem angezeigten Befehl. Ihre Daten bleiben erhalten. Die Web-Version aktualisiert sich selbst.',
  ], link: (
    'Downloads öffnen',
    'https://github.com/laith2727/personal-dashboard/releases/latest'
  )),
  HilfeThema(
      'Anfangen',
      'Startseite',
      'Ihr Überblick für den Tag.',
      [
        'Oben steht die Begrüßung mit dem Stand des Tages. Darunter folgen „Heute“, die nächsten sieben Tage.',
        'Daneben sehen Sie Reichweite, Ihre Ziele, Fälliges unter „Zu erledigen“, die Zahlen des Monats und laufende Projekte.',
        'Das Kalendersymbol oben öffnet den Wochenrückblick; auf dem Handy liegen daneben Suche und Anleitung. Mit dem Regler-Symbol wählen Sie, welche Abschnitte erscheinen; Ihre Verknüpfungen stehen weiter unten.',
        'In der lokalen App holt die Startseite im Hintergrund neue Instagram-Zahlen, wenn der Stand älter als sechs Stunden ist.',
      ],
      route: '/dashboard'),

  HilfeThema(
      'Anfangen',
      'Suche',
      'Alles an einer Stelle finden.',
      [
        'Öffnen Sie „Suche“ in der Leiste oder über die Lupe auf der Startseite.',
        'Gesucht wird in Kunden, Projekten, Terminen, Angeboten, Rechnungen, Beiträgen, Orten, Geräten, Verträgen und Buchungen. Mehrere Wörter grenzen ein.',
        'Ein Tipp auf den Treffer öffnet den Bereich, bei Projekten direkt das Projekt.',
      ],
      route: '/suche'),
  HilfeThema(
      'Anfangen',
      'Wochenrückblick',
      'Was in den letzten sieben Tagen lief und was kommt.',
      [
        'Der Rückblick vergleicht Beiträge, Aufrufe, Reichweite und Interaktionen mit der Vorwoche.',
        'Darunter stehen erledigte Einträge, erfasste Stunden, Einnahmen, Ausgaben und offene Rechnungen.',
        '„Als Nächstes“ zeigt die Einträge der kommenden Tage.',
      ],
      route: '/woche'),
  HilfeThema(
      'Anfangen',
      'Erinnerungen',
      'Das Gerät meldet sich von selbst (Mac, Windows, Android).',
      [
        'Schalten Sie unter „Einstellungen“, Reiter „Profil“, die „Mitteilungen auf diesem Gerät“ ein und erlauben Sie sie, wenn das System fragt.',
        'Sie werden eine Stunde vor Terminen, um 8 Uhr bei ganztägigen Einträgen, am Vortag einer Projektfrist und zur geplanten Zeit eines Beitrags erinnert.',
        'Geplant werden die nächsten 60 Erinnerungen, jedes Mal neu, wenn Sie die Startseite öffnen. Auf Android können sie sich um einige Minuten verschieben.',
        'In der Web-App und auf dem iPhone gibt es diese Mitteilungen nicht. Nutzen Sie dort den Kalender Ihres Geräts.',
      ],
      route: '/profil',
      nurLokal: true),

  // Arbeit
  HilfeThema(
      'Arbeit',
      'Projekte',
      'Jeder Auftrag von der Idee bis zur Lieferung.',
      [
        'Tippen Sie auf „Neues Projekt“, vergeben Sie einen Titel und wählen Sie Kunde, Projekttyp (Foto, Video, Gespräch, Kombi) und Status.',
        'Die Spalten sind „Konzept“, „Shooting“, „Post-Production“ und „Erledigt“. Ziehen Sie eine Karte in eine andere Spalte oder wählen Sie im Menü „Nach …“.',
        'Im Menü der Karte finden Sie „Öffnen“, „Shotlist“, „Bearbeiten“ und „Löschen“.',
        'Unter „Öffnen“ tragen Sie Budget, Deadline, Lieferlink zur Galerie und Notizen ein und tippen auf „Details speichern“.',
        'Die Checkliste füllen Sie mit eigenen Punkten oder über „Vorlage laden“.',
      ],
      route: '/pipeline'),
  HilfeThema(
      'Arbeit',
      'Shotlist',
      'Die Szenen eines Drehs planen und abhaken.',
      [
        'Öffnen Sie „Shotlists“ und tippen Sie ein Projekt an, oder wählen Sie im Menü eines Projekts „Shotlist“.',
        'Mit „Einstellung“ legen Sie an: Beschreibung, Szene, Ort, Größe, Perspektive, Bewegung, Bildrate, Kamera, Objektiv, Dauer, Priorität, Ton, Notizen und ein Storyboard-Bild. „Speichern und nächste“ erfasst mehrere hintereinander.',
        'Für den Anfang gibt es Vorlagen für Hochzeit, Interview, Produktvideo und Eventfilm.',
        'Wechseln Sie zwischen „Liste“ und „Storyboard“ und filtern Sie nach „Offen“ oder „Muss“. In der Liste ändern Sie die Reihenfolge am Griff rechts, solange „Alle“ gewählt ist.',
        'Legen Sie im Menü „Drehbeginn festlegen“ fest. Aus den Dauern entsteht dann der Zeitplan.',
        '„Am Set“ zeigt eine Einstellung groß. „Im Kasten“ hakt sie ab, und Sie sehen, ob Sie im Plan liegen.',
        'Das PDF-Symbol erstellt eine Tabelle oder ein Storyboard im Querformat. Im Menü exportieren und importieren Sie CSV-Dateien.',
        'Über „Mehr“ an der Einstellung bearbeiten, duplizieren oder löschen Sie sie.',
        'Mehrere auf einmal löschen: Halten Sie eine Einstellung gedrückt oder klicken Sie mit der rechten Maustaste und wählen „Auswählen“. Tippen Sie weitere an und löschen Sie sie oben mit dem Papierkorb-Symbol. Das Kreuz oben links beendet die Auswahl.',
      ],
      route: '/shotlists'),
  HilfeThema(
      'Arbeit',
      'Kunden',
      'Alle Kontakte mit Umsatz an einem Ort.',
      [
        'Tippen Sie auf „Neuer Kunde“. Nur der Name ist Pflicht; Unternehmen, Instagram, E-Mail, Telefon und Notizen sind freiwillig.',
        'Mit „Suchen“ filtern Sie die Liste. Ein Antippen zeigt die Einzelheiten und den bezahlten Umsatz aus Ihren Rechnungen.',
        'Kunden wählen Sie danach bei Projekten, Terminen, Rechnungen und Verträgen aus.',
        'Freiwillig trägt der Kunde seine Daten selbst ein: „Kontaktdaten per Link ausfüllen lassen“ erstellt einen Link zum Versenden. Die Angaben erscheinen von selbst beim Kunden, sobald die App läuft; leer gelassene Felder und Ihre Notizen bleiben. Dafür brauchen Sie ein Konto.',
      ],
      route: '/customers'),
  HilfeThema(
      'Arbeit',
      'Kalender',
      'Termine und Aufgaben in Monatsansicht und Liste.',
      [
        'Legen Sie mit „Eintrag“ einen „Termin“ oder eine „Aufgabe“ an: Titel, Beginn, auf Wunsch Ende oder „Ganztägig“, Kunde, Projekt, Ort und Notizen.',
        'Blättern Sie mit den Pfeilen durch die Monate; „Heute“ führt zurück. Ein Tipp auf einen Tag zeigt dessen Einträge.',
        'Aufgaben haken Sie als „Erledigt“ ab.',
        'Im Menü finden Sie „CSV importieren“, „CSV exportieren“ und „So geht’s“ mit der Anleitung zum Umzug aus Google oder Outlook.',
        'Für den Abgleich mit Google siehe „Google-Kalender und Gmail verbinden“.',
        'Meldet der Abgleich, das Konto habe keinen Google Kalender, öffnen Sie calendar.google.com einmal mit genau diesem Konto.',
      ],
      route: '/calendar'),
  HilfeThema(
      'Arbeit',
      'Zeiterfassung',
      'Arbeitszeit mit Timer oder nachträglich erfassen.',
      [
        'Wählen Sie einen Kunden (Pflicht), am besten auch das Projekt, auf Wunsch Beschreibung und Stundensatz, und tippen Sie auf „Start“. Mit „Pause“ halten Sie an, mit „Fortsetzen“ messen Sie im selben Eintrag weiter, „Stopp“ beendet ihn.',
        'Der Stundensatz aus Ihrer Berechnung im „Rechner“ ist schon eingetragen; Sie können ihn ändern.',
        'In der Android-App steht die laufende Zeit groß als Mitteilung in der Leiste und auf dem Sperrbildschirm, mit den Knöpfen „Pause“ oder „Fortsetzen“ und „Stopp“. Ziehen Sie die Mitteilung auf, wenn die Knöpfe nicht zu sehen sind. „Stopp“ öffnet gleich die Zeiterfassung; auf dem Sperrbildschirm entsperren Sie dafür das Gerät. „Pause“ und „Fortsetzen“ wirken, ohne die App zu öffnen, und werden mit ihrem Zeitpunkt eingetragen.',
        'Vergessene Zeiten tragen Sie über „Manuell hinzufügen“ nach.',
        '„Diesen Monat“ zeigt die Summe. Bei hinterlegtem Stundensatz steht der Betrag beim Eintrag.',
        'Nach „Stopp“ oder über das Stift-Symbol oben erstellen Sie einen Stundennachweis: alle Zeiten des Kunden, die noch auf keinem Nachweis stehen. Sie unterschreiben selbst, der Kunde unterschreibt auf Ihrem Gerät mit „Kunde unterschreibt hier“ oder über „Per Link unterschreiben lassen“ (braucht ein Konto).',
        'Ein Nachweis ist eine feste Abschrift: Spätere Änderungen an den Zeiten ändern ihn nicht. Löschen Sie ihn, um die Zeiten neu zusammenzustellen.',
      ],
      route: '/zeiten'),
  HilfeThema(
      'Arbeit',
      'Locations',
      'Ihre Drehorte mit Kontakt und Kosten.',
      [
        'Legen Sie einen Ort an: Name, Adresse, auf Wunsch Google-Maps-Link, Kontakt, Kosten und Notizen.',
        'Die Suche findet Name, Adresse oder Kontakt. „In Karten öffnen“ zeigt den Ort auf der Karte.',
      ],
      route: '/locations'),
  HilfeThema(
      'Arbeit',
      'Equipment',
      'Ihre Ausrüstung mit Seriennummern und Wert.',
      [
        'Legen Sie ein Gerät an: Name, Kategorie, Hersteller, Seriennummer, Kaufdatum, Kaufpreis, Status und Notizen.',
        'Der Status ist „Verfügbar“, „Verliehen“, „In Reparatur“ oder „Verkauft“.',
        'Oben sehen Sie den Gesamtwert. Die Suche hilft bei Versicherungsfällen, eine Seriennummer schnell zu finden.',
        'Beim Gerät hinterlegen Sie die Rechnung als PDF oder Foto („Rechnung hinterlegen“). Antippen öffnet sie im Vollbild zum Zoomen, das Teilen-Symbol gibt sie wieder aus.',
      ],
      route: '/equipment'),

  HilfeThema(
      'Arbeit',
      'Sonnenstand und goldene Stunde',
      'Das Licht an Ihrem Drehort planen, auch ohne Netz.',
      [
        'Tragen Sie beim Ort unter „Locations“ die Koordinaten ein, zum Beispiel 52.0270, 8.9010. Aus einem vollständigen Google-Maps-Link liest die App sie selbst.',
        'Tippen Sie beim Ort auf das Sonnen-Symbol und wählen Sie den Tag.',
        'Sie sehen Aufgang, Untergang, goldene und blaue Stunde in der Zeitzone Ihres Geräts. Gelände, Gebäude und Wetter sind nicht berücksichtigt.',
      ],
      route: '/locations'),
  HilfeThema(
      'Arbeit',
      'Moodboard und Drehplan',
      'Referenzen sammeln und ein Blatt für alle erzeugen.',
      [
        'Öffnen Sie ein Projekt und fügen Sie unter „Moodboard“ Referenzbilder hinzu.',
        'Tippen Sie oben auf das PDF-Symbol, wählen Sie Drehtag und Ort.',
        'Der Drehplan enthält Ort, Lichtzeiten, Termine des Tages, Shotlist, offene Punkte der Checkliste und das Moodboard.',
      ],
      route: '/pipeline'),

  HilfeThema('Arbeit', 'Wischen in Listen', 'Löschen und mehr mit einer Geste.', [
    'Wischen Sie einen Eintrag nach links: Dahinter erscheinen Knöpfe wie „Bearbeiten“ und „Löschen“.',
    'Wischen Sie ganz durch, fragt die App direkt, ob gelöscht werden soll. Ein Tipp auf den Eintrag schließt die Knöpfe wieder.',
    'Das geht bei Kunden, Angeboten und Rechnungen, Terminen, Zeiten, Buchungen, Equipment, Locations, Verträgen, Galerien, Shotlist-Einstellungen, Verknüpfungen, Textbausteinen und KI-Chats. Projekte ziehen Sie weiterhin zwischen den Spalten; ihr Menü steht an der Karte.',
  ], route: '/customers'),
  HilfeThema('Arbeit', 'Rechnungen und Quittungen scannen', 'Papier direkt am Gerät oder Kunden ablegen.', [
    '„Scannen“ gibt es auf Handy und Tablet: beim Equipment (auch beim Anlegen), beim Kunden unter „Eigene Belege“ und bei Buchungen unter „Belege“.',
    'Android-App: Der Scanner erkennt die Ränder von selbst, richtet das Blatt gerade und nimmt bis zu zehn Seiten. Eine Seite wird als Bild gespeichert, mehrere als PDF.',
    'iPhone und iPad (Web-App): „Scannen“ macht ein Foto ohne Randerkennung. Mit Erkennung scannen Sie in der App „Dateien“ über „Dokumente scannen“ und fügen die PDF mit „Datei hinzufügen“ ein.',
    'Auf Mac und Windows fügen Sie fertige Dateien hinzu.',
  ], route: '/customers'),
  HilfeThema('Arbeit', 'Galerien für Kunden', 'Fotos hochladen, Link senden.', [
    'Einmalig: Öffnen Sie „Galerien“ und tippen Sie unter „Einmal einrichten“ auf „Google Drive verbinden“. Vorher brauchen Sie Ihren Google-Zugang (siehe „Google-Kalender und Gmail verbinden“) mit aktivierter „Google Drive API“; setzen Sie bei der Anmeldung den Haken für Drive.',
    'Danach: „Neue Galerie“, Kunde wählen, Dateien auswählen, „Speichern“. Ohne eigenen Titel heißt die Galerie wie der Kunde. Beim Anlegen eines Kunden entsteht seine Galerie von selbst.',
    'In der Karte der Galerie: „An Kunden senden“, „Link kopieren“, „Ansehen“ oder „Fotos hinzufügen“.',
    'Freiwillig: „Seite einrichten“ gibt Ihren Kunden eine eigene Galerieseite statt des Drive-Ordners. Dafür legen Sie einen auf die Web-Adresse beschränkten API-Schlüssel an; die Schritte stehen im Fenster.',
    'Der Link zur eigenen Seite ist lang. Beim ersten Senden fragt die App, ob sie ihn kürzen soll; ändern lässt sich das unter „Speicher und Einstellungen“, „Kurze Links“. Kurze Links brauchen ein Konto.',
    'Wer den Link hat, sieht die Galerie. Passwort und Ablaufdatum gibt es bei Drive nicht. Der kostenlose Speicher von Google (15 GB) gilt zusammen für Drive, Gmail und Google Fotos.',
    'Statt Drive geht auch Nextcloud oder ownCloud (unter „Speicher und Einstellungen“, mit App-Passwort) mit Passwort und Ablaufdatum. Aus anderen Clouds fügen Sie in „Neue Galerie“ den Freigabelink ein.',
    'Hochladen geht in den installierten Apps; die App muss dabei geöffnet bleiben. Beim Löschen einer selbst erzeugten Galerie sperrt die App den Link, die Dateien bleiben in der Cloud.',
  ], route: '/galerien'),
  // Geschäft
  HilfeThema('Geschäft', 'Rechnung gestalten und Logo', 'Eigene Vorlage für Angebote und Rechnungen.', [
    'Ihr Logo laden Sie bei der Einrichtung, unter „Einstellungen“, „Profil“, oder im Editor hoch. Die App verkleinert es passend.',
    'An denselben Stellen legen Sie mit „Meine Unterschrift hinzufügen“ Ihre Unterschrift fest. Sie steht dann auf jedem Angebot und jeder Rechnung. In „Rechnung gestalten“ verschieben Sie sie über den Baustein „Meine Unterschrift“.',
    'Der Kunde unterschreibt in „Angebote und Rechnungen“ im Menü des Eintrags unter „Kunde unterschreibt“. Auf dem Handy füllt das Feld den Bildschirm im Querformat; drehen Sie das Handy zur Seite. Danach können Sie das PDF gleich weitergeben.',
    'Ändern Sie danach Positionen, Beträge, Datum oder Text, gilt die Unterschrift des Kunden nicht mehr und fehlt im PDF, bis neu unterschrieben wird.',
    'Öffnen Sie „Angebote und Rechnungen“ und tippen Sie oben auf „Rechnung gestalten“.',
    'Ziehen Sie Bausteine mit dem Finger oder der Maus. Am Eckgriff ändern Sie die Größe.',
    'Beim ausgewählten Baustein ändern Sie den Wortlaut, auch bei Überschrift, Anschriften, Summen, Fußzeile und den Spaltenüberschriften, sowie Schriftgröße, Fett, Ausrichtung und Farbe. Mit „Text“ und „Linie“ fügen Sie eigene Elemente hinzu.',
    'Platzhalter wie {nummer}, {kunde} oder {gesamt} ersetzt die App durch die Angaben; die Liste steht unter „Platzhalter“. „Standardtext wiederherstellen“ nimmt Ihre Änderung zurück.',
    '„Rückgängig“ und „Wiederholen“ nehmen einzelne Schritte zurück. Am Rechner geht das auch mit Strg+Z oder ⌘Z, wiederholen mit Strg+Y oder zusätzlich mit der Umschalttaste.',
    'Mit dem Schalter „Gesperrt“ lässt sich ein Baustein nicht mehr verschieben oder ändern. „Alle sperren“ und „Alle entsperren“ gelten für die ganze Seite.',
    'Das PDF-Symbol zeigt eine Vorschau mit Beispieldaten. Erst „Speichern“ übernimmt die Vorlage; das Symbol daneben stellt die Standardvorlage wieder her.',
    'Viele Positionen laufen auf weitere Seiten, was darunter liegt, rückt mit.',
  ], route: '/rechnungsdesign'),

  HilfeThema(
      'Geschäft',
      'Angebote und Rechnungen',
      'Vom Angebot bis zur bezahlten Rechnung.',
      [
        'Prüfen Sie zuerst unter „Firmendaten“ beziehungsweise „Einstellungen“ Ihre Anschrift, Bankverbindung, Steuerangaben und das Rechnungskürzel.',
        'Wählen Sie den Reiter „Angebote“ oder „Rechnungen“ und legen Sie ein Dokument an. Die Nummer vergibt die App.',
        'Wählen Sie Kunde und Projekt, fügen Sie mit „Position hinzufügen“ Beschreibung, Menge und Preis ein und wählen Sie den USt-Satz (0, 7 oder 19 Prozent). Als Kleinunternehmer nach § 19 UStG wird keine Umsatzsteuer ausgewiesen.',
        'Über das Menü erzeugen Sie mit „PDF exportieren“ die Datei zum Verschicken. „Ansehen und drucken“ zeigt das Dokument in der App.',
        'Zum Unterschreiben aus der Ferne wählen Sie „Per Link unterschreiben lassen“ und senden dem Kunden den Link. Er sieht das Dokument, unterschreibt mit Finger oder Maus, und die Unterschrift erscheint in der App auf dem PDF neben Ihrer. Der Link gilt 30 Tage und nur einmal. Es ist eine einfache elektronische Unterschrift, keine qualifizierte; wo das Gesetz die Schriftform verlangt, reicht sie nicht.',
        'Bei einem angenommenen Angebot wählen Sie „In Rechnung umwandeln“. Die Rechnung ist dann in 14 Tagen fällig.',
        'Ist das Geld da, wählen Sie „Bezahlt und Einnahme buchen“. Die Einnahme erscheint in den Finanzen.',
        'Die App ersetzt keine Steuerberatung. Prüfen Sie Pflichtangaben selbst.',
      ],
      route: '/dokumente'),
  HilfeThema(
      'Geschäft',
      'Finanzen',
      'Einnahmen, Ausgaben und Gewinn.',
      [
        'Tippen Sie auf „Buchung“, wählen Sie „Einnahme“ oder „Ausgabe“ und tragen Sie Betrag, Kategorie, Beschreibung und Datum ein. Projekt und Kunde sind freiwillig.',
        'Mit den Pfeilen wechseln Sie den Monat. Sie sehen Gewinn, Verteilung „Nach Kategorie“ und die letzten sechs Monate.',
        '„CSV kopieren“ legt die Buchungen in die Zwischenablage, zum Einfügen in eine Tabelle oder für die Steuerberatung.',
      ],
      route: '/finanzen'),
  HilfeThema(
      'Geschäft',
      'Verträge und Releases',
      'Aufträge und Einverständnisse direkt unterschreiben lassen.',
      [
        'Tippen Sie auf „Neu“ und wählen Sie „Fotografie-Auftrag“, „Videoproduktion“, „Model-Release“ oder „Property-Release“.',
        'Ergänzen Sie Vertragspartner, Projekt, Ort, Termin und Nutzungsrechte und prüfen Sie den Vertragstext.',
        'Mit „Ich unterschreibe“ und „Partner unterschreibt“ wird mit Finger oder Maus unterschrieben.',
        'Mit „Per Link unterschreiben lassen“ bekommt Ihr Vertragspartner einen Link, liest den Vertrag und unterschreibt auf dem eigenen Gerät (braucht ein Konto, Vertrag vorher speichern). Ändern Sie den Text danach, senden Sie einen neuen Link.',
        'Über „PDF“ erhalten Sie das Dokument. Unterschriebene Verträge sind gesperrt; „Entsperren“ entfernt beide Unterschriften.',
        'Die Vorlagen sind allgemeine Muster und keine Rechtsberatung.',
      ],
      route: '/vertraege'),
  HilfeThema(
      'Geschäft',
      'E-Mail-Vorlagen',
      'Häufige Nachrichten in Sekunden.',
      [
        'Wählen Sie oben „Förmlich (Sie)“ oder „Persönlich (Du)“. Die Wahl bleibt gespeichert; beim Du genügt in der Anrede der Vorname.',
        'Wählen Sie eine Vorlage: Anfrage beantworten, Angebot senden, Terminbestätigung, Auslieferung, Rechnung senden, Zahlungserinnerung oder Nachfassen.',
        'Wählen Sie Kunde und Projekt. Anrede, Projektname und Ihr Name werden eingesetzt; Betreff und Text können Sie ändern.',
        '„In Mail-App öffnen“ übergibt die Nachricht an Ihr Mailprogramm, „Text kopieren“ legt sie in die Zwischenablage.',
        'Mit verbundenem Gmail wählen Sie „Über Gmail senden“ und hängen dabei auf Wunsch ein PDF an.',
      ],
      route: '/mail'),

  HilfeThema(
      'Geschäft',
      'E-Rechnung, Mahnungen und Wiederholungen',
      'XRechnung ausgeben, an offene Beträge erinnern, regelmäßig abrechnen.',
      [
        'E-Rechnung: Tragen Sie beim Kunden Straße, PLZ, Ort und E-Mail ein und in den Einstellungen Anschrift, E-Mail, Telefon, IBAN und Steuernummer. Wählen Sie im Menü der Rechnung „E-Rechnung (XRechnung)“. Fehlt etwas, nennt die App es.',
        'Die Datei ist eine XML-Datei nach der Norm EN 16931. Prüfen Sie Ihre erste mit einem Prüfwerkzeug oder Ihrer Steuerberatung, die App ist nicht amtlich geprüft.',
        'Mahnen: Bei überfälligen Rechnungen erzeugt das Menü nacheinander „Zahlungserinnerung“, „1. Mahnung“ und „Letzte Mahnung“ als PDF mit sieben Tagen Frist. Gebühren und Zinsen werden nicht berechnet.',
        'Wiederholen: Wählen Sie „Wiederholen …“ und den Abstand. Zum Termin erscheint die Wiederholung auf der Startseite und über den Rechnungen; „Anlegen“ erstellt einen Entwurf.',
      ],
      route: '/dokumente'),
  HilfeThema(
      'Arbeit',
      'Projektseite',
      'Alles zu einem Auftrag an einem Ort.',
      [
        'Öffnen Sie ein Projekt unter „Projekte“. Sie sehen Termine, Zeiten, Angebote, Rechnungen und Verträge dieses Auftrags und legen sie dort an.',
        'Zeiten mit Stundensatz rechnen Sie mit „… abrechnen“ ab: Es entsteht ein Rechnungsentwurf, die Zeiten sind als berechnet markiert. Löschen Sie die Rechnung, sind sie wieder frei.',
      ],
      route: '/pipeline'),
  HilfeThema(
      'Geschäft',
      'Belege und Jahresübersicht',
      'Quittungen an Ausgaben hängen und das Jahr weitergeben.',
      [
        'Wählen Sie im Menü einer Buchung „Belege“ und dann „Foto oder PDF anhängen“. Fotos werden verkleinert, PDFs dürfen höchstens 1,5 MB groß sein (im Browser 400 KB).',
        'Das Symbol „Jahresübersicht“ in den Finanzen erzeugt ein PDF mit Summen, Kategorien, Buchungen und Fotobelegen oder eine Tabelle als CSV.',
        'PDF-Belege werden in der Übersicht nur genannt; geben Sie sie getrennt weiter.',
        'Bewahren Sie Originalbelege nach den steuerlichen Regeln auf. Die App ist kein revisionssicheres Archiv.',
      ],
      route: '/finanzen'),
  HilfeThema(
      'Geschäft',
      'Preisrechner',
      'Aus Aufwand ein Angebot machen.',
      [
        'Tippen Sie in „Angebote und Rechnungen“ auf das Taschenrechner-Symbol.',
        'Tragen Sie Drehtage, Bearbeitungsstunden, Kilometer und Ihre Sätze ein. Der Aufschlag für Nutzungsrechte rechnet auf Dreh und Bearbeitung.',
        '„Angebot erstellen“ legt einen Entwurf an, den Sie anpassen und einem Kunden zuordnen. Die Sätze merkt sich die App.',
      ],
      route: '/dokumente'),

  // Reichweite
  HilfeThema(
      'Reichweite',
      'Instagram-Statistik',
      'Alle Kennzahlen Ihrer Beiträge im Detail.',
      [
        'Filtern Sie oben nach Zeitraum (30 Tage, 90 Tage, 12 Monate, Gesamt).',
        '„Übersicht“ zeigt Summen, Verlauf und Empfehlungen, „Beiträge“ jede Veröffentlichung mit Sortierung nach Aufrufen, Reichweite, Engagement und mehr.',
        '„Beste Zeiten“ zeigt Wochentage und Uhrzeiten, „Inhalte“ vergleicht Formate, Hashtags und Textlängen, „Publikum“ Länder, Städte, Alter und Geschlecht (Instagram liefert das erst ab 100 Followern).',
        'Unter „Daten“ importieren Sie Dateien oder löschen gespeicherte Beiträge; abgerufen wird im Reiter „Konto“. Mit „Beitrag“ tragen Sie auch von Hand nach.',
        'Die Engagement-Rate ist der Anteil der Interaktionen an der Reichweite, ersatzweise an den Aufrufen.',
      ],
      route: '/social'),
  HilfeThema(
      'Reichweite',
      'Instagram verbinden (eigenes Token)',
      'Damit die App Ihr Konto selbst abrufen kann.',
      [
        'Sie brauchen ein Instagram-Konto vom Typ „Business“ oder „Creator“. Umstellen: Instagram, Einstellungen, „Kontotyp und Tools“.',
        'Öffnen Sie die Meta-Entwicklerseite, melden Sie sich an und legen Sie eine eigene App an. Fügen Sie das Produkt „Instagram“ (API mit Instagram-Anmeldung) hinzu.',
        'Tragen Sie Ihr Instagram-Konto unter den App-Rollen als Tester ein und nehmen Sie die Einladung in Instagram an (Einstellungen, „Website-Berechtigungen“, „Apps und Websites“, „Tester-Einladungen“).',
        'Wählen Sie bei der Instagram-API „Token generieren“ und bestätigen Sie die Rechte für Basisdaten und Insights.',
        'Fügen Sie das Token in der App unter „Einstellungen“, „Zugänge“, Karte „Instagram“ ein und wählen Sie „Prüfen und verbinden“.',
        'Öffnen Sie „Instagram“, Reiter „Konto“, und tippen Sie auf „Instagram jetzt abrufen“. Der erste Abruf dauert bei vielen Beiträgen einige Minuten.',
        'Das Token gilt 60 Tage und wird beim Abruf automatisch verlängert. War die App länger ungenutzt, erzeugen Sie ein neues.',
      ],
      route: '/profil',
      link: ('Meta-Entwicklerseite öffnen', 'https://developers.facebook.com/apps/'),
      nurLokal: true),
  HilfeThema(
      'Reichweite',
      'Was von Instagram geholt wird',
      'Der Umfang des Abrufs und seine Grenzen.',
      [
        'Profil: Name, Biografie, Webseite, Follower, Gefolgte und Zahl der Beiträge.',
        'Bis zu 300 Beiträge und Reels mit Aufrufen, Reichweite, Likes, Kommentaren, Geteilt, Gespeichert und bei Reels der mittleren Wiedergabezeit.',
        'Gerade sichtbare Stories. Instagram gibt sie nur 24 Stunden heraus; was abgerufen wurde, bleibt in der App.',
        'Summen der letzten 30 Tage (zum Beispiel Aufrufe, erreichte Konten, Tipps auf Profil-Links), die Reichweite je Tag und die Zielgruppe.',
        'Die App ruft beim Öffnen ab, wenn der Stand älter als sechs Stunden ist. Die Follower-Kurve wächst deshalb mit jedem Tag, an dem Sie die App nutzen.',
        'Nicht enthalten sind Direktnachrichten, die Texte von Kommentaren und fremde Konten. Welche Werte ankommen, entscheidet Instagram je nach Konto und Beitrag.',
      ],
      route: '/social',
      nurLokal: true),
  HilfeThema(
      'Reichweite',
      'KI-Assistent benutzen',
      'Ihr täglicher Begleiter, der Ihre Zahlen kennt.',
      [
        'Öffnen Sie „KI-Assistent“ und tippen Sie auf einen Vorschlag wie „Welches Video lief am besten und warum?“ oder stellen Sie eine eigene Frage.',
        'Mit jeder Frage gehen Ihre Instagram-Daten und der Content-Plan an den gewählten Anbieter: Summen, Ranglisten und die Liste Ihrer Beiträge mit Kennzahlen und Text.',
        'Schalten Sie „Termine, Projekte und Finanzen mitgeben“ ein, wenn die KI auch Ihren Tag und Ihr Geschäft kennen soll. Kundennamen werden nicht eigens mitgeschickt; Titel von Terminen und Projekten gehen so mit, wie Sie sie geschrieben haben.',
        'Frühere Gespräche finden Sie über das Uhr-Symbol; dort können Sie sie umbenennen und löschen.',
        'Eine KI kann sich irren. Prüfen Sie wichtige Zahlen unter „Instagram“.',
      ],
      route: '/ki'),
  HilfeThema(
      'Reichweite',
      'Eigene KI wählen und Schlüssel hinterlegen',
      'Groq, Claude, ChatGPT, Gemini oder ein eigener Server.',
      [
        'Öffnen Sie „Einstellungen“, „Zugänge“ und wählen Sie bei „KI-Anbieter für den Assistenten“ Ihren Anbieter.',
        'Tippen Sie auf „Schlüssel erstellen“, melden Sie sich beim Anbieter an, erzeugen Sie einen API-Schlüssel und fügen Sie ihn in der App ein.',
        'Wichtig: Ein Abo wie ChatGPT Plus oder Claude Pro enthält keinen API-Zugang. Die Schnittstelle wird beim Anbieter getrennt nach Verbrauch abgerechnet. Setzen Sie dort ein Ausgabenlimit.',
        'Wählen Sie über das Listen-Symbol bei „Modell“ ein Modell. Groq und Claude haben ein voreingestelltes, bei ChatGPT, Gemini und eigenem Server wählen Sie selbst.',
        'Tippen Sie auf „Zugänge speichern“. Sie können jederzeit wechseln; jeder Anbieter behält Schlüssel und Modell.',
        'Eigener Server: Mit Ollama installieren Sie ein Modell auf Ihrem Rechner und tragen als Adresse http://localhost:11434/v1 ein. Dann verlässt nichts das Gerät. Ohne https sind nur Adressen im eigenen Netz erlaubt.',
        'Aus der Web-App im Browser erlauben manche Anbieter und eigene Server keine direkten Anfragen. Nutzen Sie dann die installierte App.',
      ],
      route: '/profil',
      link: ('Ollama herunterladen', 'https://ollama.com'),
      nurLokal: true),
  HilfeThema(
      'Reichweite',
      'Verknüpfungen',
      'Schnellzugriff auf Ihre eigenen Dienste.',
      [
        'Ein Tipp öffnet die Seite im Browser.',
        'Mit „Link“ legen Sie eigene an; im Menü eines Eintrags ändern oder löschen Sie ihn. Sie stehen auch auf der Startseite.',
      ],
      route: '/links'),

  HilfeThema(
      'Reichweite',
      'Ziele',
      'Dranbleiben mit klaren Zahlen.',
      [
        'Auf der Startseite wählen Sie unter „Ziele“ „Ziel setzen“: Follower, Beiträge pro Woche oder Einnahmen im Monat. Ein leeres Feld entfernt das Ziel.',
      ],
      route: '/dashboard'),

  HilfeThema('Konto und Daten', 'Papierkorb und Kunden-Import', 'Gelöschtes zurückholen, Kontakte übernehmen.', [
    'Gelöschtes liegt 30 Tage unter „Einstellungen“, Reiter „Daten“, „Papierkorb“. Dort stellen Sie es wieder her oder löschen es endgültig.',
    'Verschickte Rechnungen stornieren Sie im Menü, statt sie zu löschen. Eine Rechnungsnummer wird nie zweimal vergeben.',
    'Kunden importieren: „Kunden“, Symbol oben rechts, CSV-Datei mit Kopfzeile (Name oder Vorname und Nachname, Firma, E-Mail, Telefon, Straße, PLZ, Ort). Schon vorhandene werden übersprungen.',
  ], route: '/customers'),

  HilfeThema('Geschäft', 'Kosten und Preise kalkulieren', 'Welchen Tages- und Stundensatz Sie brauchen.', [
    'Die Kalkulation ist ein Schritt der Einrichtung. Später öffnen Sie sie unter „Rechner“ im Menü.',
    'Tragen Sie Betriebsausgaben je Monat oder Jahr ein (nach Gruppen wie Räume, Technik, Unterwegs und Versicherungen), ergänzen Sie eigene Posten, den Neuwert Ihrer Ausrüstung, Ihr gewünschtes Netto, Versicherungen, Vorsorge, Steuersatz und Ihre Arbeitszeit.',
    'Unten stehen nötiger Jahresumsatz, abrechenbare Tage, Tagessatz und Stundensatz. Beim Speichern übernimmt der Preisrechner die Sätze.',
    'Das Ergebnis ist eine Orientierung ohne Umsatzsteuer und ersetzt keine Steuerberatung.',
  ], route: '/rechner'),

  HilfeThema('Konto und Daten', 'Instagram, KI und andere Zugänge', 'Auch in der Web-Version.', [
    'Die Einrichtung fragt die Zugänge ab. Später finden Sie sie unter „Einstellungen“, Reiter „Zugänge“: je Dienst eine aufklappbare Karte mit Stand.',
    'KI: Anbieter wählen (Groq, Claude, ChatGPT, Gemini oder eigener Server) und Schlüssel eintragen. Ohne eigenen Schlüssel läuft die Web-Version über den gemeinsamen Groq-Zugang.',
    'Instagram: Karte öffnen, den drei Schritten folgen, Token einfügen und „Prüfen und verbinden“ wählen.',
  ], route: '/profil'),

  HilfeThema('Konto und Daten', 'Speicherort wählen', 'Ihre Daten bleiben bei Ihnen.', [
    'Sie melden sich mit E-Mail und Passwort an. Im Konto liegen nur Einstellungen; Ihre Daten speichert die App auf dem Gerät und in Ihrem eigenen Speicher, am besten Google Drive.',
    'Auf einem weiteren Gerät melden Sie sich mit demselben Konto an und dann bei Google: Speicherort und Kennungen kommen aus dem Konto, die Daten aus Ihrem Google Drive.',
    'Für weitere Geräte wählen Sie unter „Einstellungen“, „Abgleich“ Ihr Google Drive mit eigenem Google-Zugang.',
    'Ihre Schlüssel kommen mit dem Abgleich über Google Drive oder mit Passphrase von selbst auf Ihre anderen Geräte. Sonst nutzen Sie unter „Zugänge“, „Auf andere Geräte übertragen“, „Verschlüsselt ablegen“ und auf dem anderen Gerät „Schlüssel holen“.',
    'Hatten Sie früher ein Konto: unter personaldashboard.duckdns.org/konto/ anmelden, Daten exportieren und hier unter „Einstellungen“, „Daten“, „Wiederherstellen“ einlesen.',
  ], route: '/profil'),

  HilfeThema('Konto und Daten', 'Apple-Kalender verbinden', 'Termine mit iPhone, iPad und Mac abgleichen (in den Apps).', [
    'Erstellen Sie unter account.apple.com, „Anmelden und Sicherheit“, ein app-spezifisches Passwort.',
    'In der App: „Einstellungen“, „Zugänge“, Karte „Apple-Kalender“. Apple-ID und dieses Passwort eintragen, „Verbinden und Kalender wählen“.',
    'Abgeglichen wird in beide Richtungen beim Öffnen des Kalenders und mit dem Abgleich-Knopf, für die letzten 60 Tage und das nächste Jahr. Wiederkehrende Termine kommen als einzelne Einträge herein; ändern Sie Serien im Apple-Kalender.',
    'Andere Kalender wie Nextcloud oder Fastmail verbinden Sie genauso, mit deren CalDAV-Adresse im Feld „Server“. Im Browser lässt Apple diese Verbindung nicht zu.',
  ], route: '/calendar'),

  HilfeThema('Konto und Daten', 'Einstellungen', 'Was Sie wo ändern.', [
    'Profil: Darstellung (Hell, Dunkel, wie das Gerät), Erinnerungen, Name, Rechnungsangaben, Vorgaben für Zahlungsziel, Angebotsdauer und Umsatzsteuer, Abschnitte der Startseite, Kosten und Preise, Menü.',
    'Zugänge: Instagram, Google, Apple-Kalender, KI und Cloud. Abgleich: Speicherort für weitere Geräte.',
    'Daten: Papierkorb, Sicherung erstellen und wiederherstellen, alles endgültig löschen.',
  ], route: '/profil'),

  // Konto und Daten
  HilfeThema(
      'Konto und Daten',
      'Google-Kalender und Gmail verbinden',
      'Ein eigener Google-Zugang für Drive-Abgleich, Kalender und Gmail auf allen Geräten.',
      [
        'Google verlangt für die Cloud-Konsole die Zwei-Faktor-Anmeldung und in der Regel ein volljähriges Konto.',
        'Steht beim Anmelden der Knopf „Mit Google anmelden“, genügt er: Konto, Abgleich über Ihr Google Drive, Kalender und Gmail sind damit eingerichtet. Auf jedem weiteren Gerät melden Sie sich genauso an. Den folgenden eigenen Zugang brauchen Sie dann nicht. Haben Sie früher einen eingerichtet, entfernen Sie ihn unter „Zugänge“, „Google“ mit „Eigenen Zugang entfernen“.',
        'Öffnen Sie „Einstellungen“, „Zugänge“, „Google“. Dort führt eine Anleitung in sechs Schritten durch die Google-Seiten; alle Adressen zum Eintragen können Sie kopieren.',
        'Der Client hat den Typ „Webanwendung“ und gilt für Mac, Windows, Android, iPhone und Browser.',
        'Laden Sie nach dem Anlegen die JSON-Datei herunter und wählen Sie sie mit „Google-Datei auswählen“. Client-ID und Schlüssel müssen Sie nicht abtippen.',
        'Tippen Sie auf „Mit Google anmelden“. Bei „Google hat diese App nicht überprüft“ wählen Sie „Erweitert“ und dann den Weg zu Ihrer App.',
        'Auf weiteren Geräten ist der Zugang schon da, wenn Sie sich mit demselben Konto anmelden. Dort genügt die Google-Anmeldung. Im Browser und auf dem iPhone gilt sie etwa eine Stunde.',
        'Im „Kalender“ wählen Sie im Google-Menü „Jetzt synchronisieren“. Verbinden Sie den Kalender nur auf einem Gerät und gleichen Sie die anderen mit der App ab, sonst können Termine doppelt entstehen.',
      ],
      route: '/profil',
      link: ('Google Cloud öffnen', 'https://console.cloud.google.com/'),
      nurLokal: true),
  HilfeThema(
      'Konto und Daten',
      'Geräte abgleichen',
      'Dieselben Daten auf Rechner und Handy.',
      [
        'Öffnen Sie „Einstellungen“, Reiter „Abgleich“, wählen Sie „Google Drive“ und tippen Sie auf „Mit Google anmelden und abgleichen“, auf jedem Gerät gleich. Einen Ordner wählen Sie nicht.',
        'Unter „Andere Wege anzeigen“ finden Sie „Cloud-Ordner“ (Mac, Windows) und „WebDAV“ (Nextcloud, ownCloud oder ein eigenes NAS mit https-Adresse).',
        'Eine Passphrase verschlüsselt die abgelegte Datei. Ohne sie ist die Datei nicht lesbar.',
        'Klappt der Abgleich auf einem Gerät nicht, zum Beispiel weil die Google-Anmeldung abgelaufen ist, steht das dort auf der Startseite. Bis dahin bleiben dessen Änderungen auf dem Gerät.',
        'Abgeglichen werden alle Daten und Einstellungen, auch Logo, Unterschrift, Vorlagen, Menü, Darstellung und der Schalter für Mitteilungen. Nur die Google-Anmeldung und die Erlaubnis für Mitteilungen gibt jedes Gerät selbst.',
        'Abgeglichen wird beim Start, kurz nach Änderungen und jede Minute. Je Eintrag gewinnt die neuere Änderung. Mit Google Drive oder mit Passphrase werden auch Ihre Zugänge und Schlüssel abgeglichen; die Google-Anmeldung selbst machen Sie auf jedem Gerät einmal. Ordner und Server ohne Passphrase bekommen keine Schlüssel.',
      ],
      route: '/profil',
      nurLokal: true),
  HilfeThema(
      'Konto und Daten',
      'Sichern und wiederherstellen',
      'Damit nach einer Neuinstallation alles zurück ist.',
      [
        'Wählen Sie unter „Einstellungen“ „Sicherung erstellen“.',
        'Mit einer Passphrase (mindestens acht Zeichen) ist die Datei verschlüsselt und enthält auch Ihre Zugänge und die Abgleich-Einstellung. Ohne Passphrase enthält sie nur die Daten.',
        'Bewahren Sie Datei und Passphrase außerhalb des Geräts auf. Eine vergessene Passphrase kann niemand zurücksetzen.',
        'Zurückholen: beim ersten Start „Aus einer Sicherung wiederherstellen“ oder später unter „Einstellungen“ „Wiederherstellen“.',
        'Mac, Windows und Android legen zusätzlich täglich eine Sicherung an und behalten die letzten sieben.',
      ],
      route: '/profil',
      nurLokal: true),
  HilfeThema(
      'Konto und Daten',
      'Einstellungen und Löschen',
      'Ihre Angaben ändern, mitnehmen oder alles entfernen.',
      [
        'Unter „Einstellungen“ ändern Sie Name, Tätigkeit und die Angaben für Rechnungen und tippen auf „Speichern“.',
        'Dort nehmen Sie Ihre Daten auch als Datei mit.',
        'Zum vollständigen Löschen tippen Sie zur Bestätigung LÖSCHEN ein. Bei eingerichtetem Abgleich können Sie wählen, ob auch die anderen Geräte geleert werden.',
      ],
      route: '/profil'),
  HilfeThema(
      'Konto und Daten',
      'Datenschutz: wo liegen meine Daten',
      'Was auf dem Gerät bleibt und was es verlässt.',
      [
        'Die App läuft ohne Konto und ohne unseren Server. Alle Eingaben liegen in einer Datei auf Ihrem Gerät.',
        'Nach außen geht nur etwas, wenn Sie es einrichten: KI-Anbieter, Instagram, Google und Ihr Abgleich-Ziel.',
        'Zugangsschlüssel liegen unverschlüsselt im Programmordner dieses Geräts. Schützen Sie Ihr Gerät mit Passwort und Festplattenverschlüsselung.',
      ],
      route: '/datenschutz',
      nurLokal: true),
  HilfeThema('Konto und Daten', 'Fehler und Wünsche melden', 'Direkt aus der App an den Betreiber.', [
    'Öffnen Sie „Fehler melden“ im Menü, auf dem Handy unter „Mehr“.',
    'Wählen Sie „Fehler“ oder „Wunsch“, beschreiben Sie, was passiert ist oder fehlt, und tippen Sie auf „Senden“.',
    'Ihre E-Mail-Adresse, die Version und die Art des Geräts gehen mit, damit eine Rückfrage möglich ist. Höchstens zehn Meldungen am Tag.',
  ], route: '/melden'),
  HilfeThema('Konto und Daten', 'Wenn etwas nicht klappt', 'Häufige Meldungen und ihre Lösung.', [
    '„Hat den Schlüssel abgelehnt“: Schlüssel neu kopieren, auf Leerzeichen achten und prüfen, ob er zum gewählten Anbieter gehört.',
    '„Grenze erreicht“: kurz warten. Bei kostenpflichtigen Anbietern Guthaben und Limit prüfen.',
    'Instagram meldet ein abgelaufenes Token: in der Meta-App ein neues erzeugen und eintragen.',
    'Google „redirect_uri_mismatch“ oder „invalid_client“: Der Client ist kein Desktop-Client oder der Schlüssel falsch kopiert.',
    'Abgleich „Passphrase stimmt nicht“: auf allen Geräten dieselbe Passphrase eintragen.',
    'Bleibt der Fehler, schicken Sie ihn über „Fehler melden“ (im Menü, auf dem Handy unter „Mehr“). Dort können Sie auch Wünsche senden. Ohne Konto führt der Weg über die Projektseite unter „Issues“. Fügen Sie niemals Schlüssel oder Passwörter ein.',
  ], link: (
    'Fehler melden',
    'https://github.com/laith2727/personal-dashboard/issues'
  )),
];
