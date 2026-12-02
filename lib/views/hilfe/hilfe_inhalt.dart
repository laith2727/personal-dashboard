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
      ],
      route: '/dashboard'),
  HilfeThema('Anfangen', 'Aufbau und Navigation', 'Wo Sie was finden.', [
    'Auf breiten Fenstern steht links die Leiste mit den Gruppen „Arbeit“, „Geschäft“, „Reichweite“ und „Konto“.',
    'Auf dem Handy liegen unten „Start“, „Projekte“, „Kalender“, „Finanzen“ und „Mehr“. Unter „Mehr“ stehen alle übrigen Bereiche.',
    'Bereiche, die Sie nicht nutzen, blenden Sie unter „Einstellungen“, Reiter „Profil“, mit „Menü anpassen“ aus.',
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
    'Für eine neue Version laden Sie die neue Datei und ersetzen die alte App. Ihre Daten liegen getrennt davon und bleiben erhalten. Erstellen Sie vorher trotzdem eine Sicherung.',
  ], link: (
    'Downloads öffnen',
    'https://github.com/laith2727/personal-dashboard/releases/latest'
  )),
  HilfeThema(
      'Anfangen',
      'Startseite',
      'Ihr Überblick für den Tag.',
      [
        'Oben steht die Begrüßung mit dem Stand des Tages. Darunter folgen „Heute“, die nächsten sieben Tage und die Beiträge dieser Woche.',
        'Daneben sehen Sie Reichweite, Ihre Ziele, Fälliges unter „Zu erledigen“, die Zahlen des Monats und laufende Projekte.',
        'Das Kalendersymbol oben öffnet den Wochenrückblick; auf dem Handy liegen daneben Suche und Anleitung. Unten rechts auf der Seite stehen Ihre Links.',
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
        'Öffnen Sie unter „Projekte“ das Menü eines Projekts und wählen Sie „Shotlist“.',
        'Fügen Sie mit „Szene“ eine Einstellung hinzu: Einstellungsgröße, Kamerabewegung, Beschreibung und Ton.',
        'Haken Sie beim Dreh ab, was im Kasten ist. Oben sehen Sie, wie viele Szenen fertig sind.',
        'Über „Mehr“ bearbeiten oder löschen Sie eine Szene.',
      ],
      route: '/pipeline'),
  HilfeThema(
      'Arbeit',
      'Kunden',
      'Alle Kontakte mit Umsatz an einem Ort.',
      [
        'Tippen Sie auf „Neuer Kunde“. Nur der Name ist Pflicht; Unternehmen, Instagram, E-Mail, Telefon und Notizen sind freiwillig.',
        'Mit „Suchen“ filtern Sie die Liste. Ein Antippen zeigt die Einzelheiten und den bezahlten Umsatz aus Ihren Rechnungen.',
        'Kunden wählen Sie danach bei Projekten, Terminen, Rechnungen und Verträgen aus.',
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
      ],
      route: '/calendar'),
  HilfeThema(
      'Arbeit',
      'Zeiterfassung',
      'Arbeitszeit mit Timer oder nachträglich erfassen.',
      [
        'Wählen Sie auf Wunsch Projekt, Beschreibung und Stundensatz und tippen Sie auf „Start“. „Stop“ beendet den Timer.',
        'Vergessene Zeiten tragen Sie über „Manuell hinzufügen“ nach.',
        '„Diesen Monat“ zeigt die Summe. Bei hinterlegtem Stundensatz steht der Betrag beim Eintrag.',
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

  HilfeThema('Arbeit', 'Galerien für Kunden', 'Bilder über Ihre eigene Cloud teilen.', [
    'Mit eigener Nextcloud oder ownCloud (installierte App): Öffnen Sie „Galerien“, „Cloud verbinden“, und tragen Sie Adresse, Benutzername und ein App-Passwort ein. Das App-Passwort erzeugen Sie in der Cloud unter „Einstellungen“, „Sicherheit“.',
    '„Neue Galerie“: Titel, Kunde und Projekt wählen, Dateien auswählen, auf Wunsch Passwort und Ablaufdatum setzen. Die App lädt in den Ordner „Galerien“ und erzeugt einen Link zum Ansehen und Herunterladen.',
    'Mit Google Drive (Mac und Windows): Richten Sie den Google-Zugang wie unter „Google-Kalender und Gmail verbinden“ ein und aktivieren Sie zusätzlich die „Google Drive API“. Tippen Sie in „Galerien“ auf „Google Drive verbinden“ und setzen Sie bei der Anmeldung den Haken für Drive. War Google schon verbunden, verbinden Sie dort neu.',
    'Die App sieht in Drive nur Dateien, die sie selbst angelegt hat. Sie legt den Ordner „Galerien (Personal Dashboard)“ an. Passwort und Ablaufdatum gibt es bei Drive-Links nicht.',
    'Mit anderen Clouds (Dropbox, pCloud, WeTransfer und weitere): Laden Sie dort hoch, kopieren Sie den Freigabelink und fügen Sie ihn in „Neue Galerie“ ein.',
    'Im Menü der Galerie: „Link kopieren“, „Nachricht kopieren“ oder „Per E-Mail senden“. Die Nachricht enthält Link, Passwort und Ablaufdatum. Sicherer ist es, das Passwort auf einem zweiten Weg zu schicken.',
    'Die Galerien erscheinen auch beim Kunden und auf der Projektseite.',
    'Beim Löschen einer selbst erzeugten Galerie sperrt die App den Link; die Dateien bleiben in der Cloud.',
    'Große Mengen laden Sie besser mit dem Programm Ihrer Cloud hoch und fügen nur den Link ein. Die App muss beim Hochladen geöffnet bleiben.',
  ], route: '/galerien'),
  HilfeThema('Arbeit', 'Ausrüstungsplaner', 'Was Sie für einen Auftrag mitnehmen sollten.', [
    'Öffnen Sie „Ausrüstungsplaner“ oder im Projekt „Ausrüstung planen“.',
    'Wählen Sie Art, Foto oder Video, drinnen oder draußen, Licht, Ton, Drohne, Dauer und Videoqualität.',
    'Die Liste nennt Kameras, Objektive, Licht, Stative, Ton, Karten, Akkus und mehr, mit Begründung und geschätztem Speicherbedarf. Passende Geräte aus Ihrem „Equipment“ werden angezeigt; die Zuordnung läuft über die Gerätenamen und ist ein Hinweis.',
    '„KI fragen“ ergänzt den Vorschlag für Ihren Fall. Wählen Sie, welche Ergänzungen Sie übernehmen.',
    '„In die Projekt-Checkliste übernehmen“ speichert alles zum Abhaken.',
    'Die Mengen sind Faustwerte. Prüfen Sie Vorschriften, etwa für Drohnen, selbst.',
  ], route: '/planer'),

  // Geschäft
  HilfeThema(
      'Geschäft',
      'Angebote und Rechnungen',
      'Vom Angebot bis zur bezahlten Rechnung.',
      [
        'Prüfen Sie zuerst unter „Firmendaten“ beziehungsweise „Einstellungen“ Ihre Anschrift, Bankverbindung, Steuerangaben und das Rechnungskürzel.',
        'Wählen Sie den Reiter „Angebote“ oder „Rechnungen“ und legen Sie ein Dokument an. Die Nummer vergibt die App.',
        'Wählen Sie Kunde und Projekt, fügen Sie mit „Position hinzufügen“ Beschreibung, Menge und Preis ein und wählen Sie den USt-Satz (0, 7 oder 19 Prozent). Als Kleinunternehmer nach § 19 UStG wird keine Umsatzsteuer ausgewiesen.',
        'Über das Menü erzeugen Sie mit „PDF exportieren“ die Datei zum Verschicken.',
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
        'Über „PDF“ erhalten Sie das Dokument. Unterschriebene Verträge sind gesperrt; „Entsperren“ entfernt beide Unterschriften.',
        'Die Vorlagen sind allgemeine Muster und keine Rechtsberatung.',
      ],
      route: '/vertraege'),
  HilfeThema(
      'Geschäft',
      'E-Mail-Vorlagen',
      'Häufige Nachrichten in Sekunden.',
      [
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
        '„Ausrüstung planen“ erstellt die Packliste und übernimmt sie in die Checkliste.',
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
      'Content-Planer',
      'Beiträge von der Idee bis zur Veröffentlichung.',
      [
        'Legen Sie eine Idee an: Titel, Plattform, Format, Status, Termin, Caption, Hashtags, Projekt, Kunde, Link und Notizen.',
        '„Beste Zeit vorschlagen“ nutzt Ihre bisherigen Beiträge für einen Terminvorschlag.',
        'Wechseln Sie zwischen „Board“, „Liste“ und „Agenda“. Der Status ist „Idee“, „Geplant“, „Produziert“ oder „Veröffentlicht“.',
        'Im Menü eines Eintrags finden Sie „Status wechseln“, „In Kalender eintragen“, „Duplizieren“ und „Löschen“.',
      ],
      route: '/content'),
  HilfeThema(
      'Reichweite',
      'Automatisch auf Instagram veröffentlichen',
      'Die Datei wird zum Termin von selbst veröffentlicht.',
      [
        'Verbinden Sie Instagram unter „Statistik“, Reiter „Konto“.',
        'Legen Sie im „Content-Planer“ einen Instagram-Eintrag als Reel, Foto oder Story mit Termin in der Zukunft an.',
        'Laden Sie ein Video (MP4, MOV) oder ein JPEG-Bild bis 50 MB hoch und schalten Sie „Zum Termin automatisch veröffentlichen“ ein.',
        'Der Server prüft alle fünf Minuten. Nach dem Veröffentlichen wird die Datei gelöscht.',
      ],
      route: '/content',
      nurLokal: false),
  HilfeThema(
      'Reichweite',
      'Statistik',
      'Alle Kennzahlen Ihrer Beiträge im Detail.',
      [
        'Filtern Sie oben nach Plattform und Zeitraum (30 Tage, 90 Tage, 12 Monate, Gesamt).',
        '„Übersicht“ zeigt Summen, Verlauf und Empfehlungen, „Beiträge“ jede Veröffentlichung mit Sortierung nach Aufrufen, Reichweite, Engagement und mehr.',
        '„Beste Zeiten“ zeigt Wochentage und Uhrzeiten, „Inhalte“ vergleicht Formate, Hashtags und Textlängen, „Publikum“ Länder, Städte, Alter und Geschlecht (Instagram liefert das erst ab 100 Followern).',
        'Unter „Daten“ rufen Sie Instagram ab, importieren Dateien oder löschen gespeicherte Beiträge. Mit „Beitrag“ tragen Sie auch von Hand nach.',
        'Die Engagement-Rate ist der Anteil der Interaktionen an der Reichweite, ersatzweise an den Aufrufen.',
      ],
      route: '/social'),
  HilfeThema(
      'Reichweite',
      'TikTok und andere Dateien importieren',
      'Zahlen ohne Schnittstelle übernehmen.',
      [
        'Öffnen Sie TikTok Studio im Browser und laden Sie unter „Analysen“ den Export als CSV herunter.',
        'In der App: „Statistik“, Reiter „Daten“, Plattform wählen und „Datei wählen“.',
        'Erkannt werden deutsche und englische Spaltennamen sowie JSON-Dateien. Mit „Importierte Beiträge löschen“ nehmen Sie den Import zurück.',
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
        'Kopieren Sie das Token in der App nach „Einstellungen“, „Zugänge“, „Instagram-Token“ und tippen Sie auf „Zugänge speichern“.',
        'Öffnen Sie „Statistik“, Reiter „Konto“, und tippen Sie auf „Instagram jetzt abrufen“. Der erste Abruf dauert bei vielen Beiträgen einige Minuten.',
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
        'Eine KI kann sich irren. Prüfen Sie wichtige Zahlen unter „Statistik“.',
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
      'Links',
      'Schnellzugriff auf Ihre Dienste.',
      [
        'Ein Tipp öffnet die Seite im Browser.',
        'Mit „Link“ fügen Sie eigene hinzu; im Menü eines Eintrags ändern oder löschen Sie ihn.',
        'Das Symbol oben stellt die Standardliste wieder her.',
      ],
      route: '/links'),

  HilfeThema(
      'Reichweite',
      'Ziele, Textbausteine und Ideen vom Assistenten',
      'Dranbleiben und weniger tippen.',
      [
        'Auf der Startseite wählen Sie unter „Ziele“ „Ziel setzen“: Follower, Beiträge pro Woche oder Einnahmen im Monat. Ein leeres Feld entfernt das Ziel.',
        'Im Eintrag des Content-Planers speichern Sie unter „Caption-Vorlagen“ und „Hashtag-Sets“ wiederkehrende Texte. „Neu“ übernimmt, was im Feld steht; ein Tipp fügt ein.',
        'Unter jeder Antwort des KI-Assistenten legt „Als Idee in den Content-Planer“ eine Idee an. Titel und Text prüfen Sie vorher.',
      ],
      route: '/content'),

  HilfeThema('Reichweite', 'YouTube verbinden', 'Abonnenten und Videozahlen mit eigenem Schlüssel.', [
    'Öffnen Sie die Google Cloud, aktivieren Sie die „YouTube Data API v3“ und erstellen Sie unter „Anmeldedaten“ einen „API-Schlüssel“.',
    'In der App: „Statistik“, Reiter „Konto“, Karte „YouTube“. Kanal (zum Beispiel @name) und Schlüssel eintragen und „YouTube abrufen“ wählen.',
    'Abgerufen werden Abonnenten und bis zu 200 Videos mit Aufrufen, Likes, Kommentaren und Länge. Geteilt-Zahlen, Wiedergabezeit und Zielgruppe sind nicht dabei.',
    'Die Zahlen aktualisieren sich, wenn Sie erneut abrufen. TikTok bietet ohne geprüfte Entwickler-App keine Anbindung; nutzen Sie dort den Datei-Import.',
  ], route: '/social', link: ('Google Cloud öffnen', 'https://console.cloud.google.com/apis/library/youtube.googleapis.com'), nurLokal: true),
  HilfeThema('Konto und Daten', 'Papierkorb und Kunden-Import', 'Gelöschtes zurückholen, Kontakte übernehmen.', [
    'Gelöschtes liegt 30 Tage unter „Einstellungen“, Reiter „Daten“, „Papierkorb“. Dort stellen Sie es wieder her oder löschen es endgültig.',
    'Verschickte Rechnungen stornieren Sie im Menü, statt sie zu löschen. Eine Rechnungsnummer wird nie zweimal vergeben.',
    'Kunden importieren: „Kunden“, Symbol oben rechts, CSV-Datei mit Kopfzeile (Name oder Vorname und Nachname, Firma, E-Mail, Telefon, Straße, PLZ, Ort). Schon vorhandene werden übersprungen.',
  ], route: '/customers'),

  HilfeThema('Geschäft', 'Kosten und Preise kalkulieren', 'Welchen Tages- und Stundensatz Sie brauchen.', [
    'Die Kalkulation ist ein Schritt der Einrichtung. Später öffnen Sie sie unter „Einstellungen“, Reiter „Profil“, oder im Preisrechner mit „Sätze berechnen“.',
    'Tragen Sie Betriebsausgaben je Monat oder Jahr ein (nach Gruppen wie Räume, Technik, Unterwegs und Versicherungen), ergänzen Sie eigene Posten, den Neuwert Ihrer Ausrüstung, Ihr gewünschtes Netto, Versicherungen, Vorsorge, Steuersatz und Ihre Arbeitszeit.',
    'Unten stehen nötiger Jahresumsatz, abrechenbare Tage, Tagessatz und Stundensatz. Beim Speichern übernimmt der Preisrechner die Sätze.',
    'Das Ergebnis ist eine Orientierung ohne Umsatzsteuer und ersetzt keine Steuerberatung.',
  ], route: '/dokumente'),

  HilfeThema('Reichweite', 'Auf Instagram, TikTok und YouTube posten', 'Ein Klick lädt das Video überall hoch.', [
    'Öffnen Sie „Posten“, wählen Sie ein Video, schreiben Sie Beschreibung und Hashtags, kreuzen Sie die Plattformen an und wählen Sie „Hochladen“.',
    'Dafür braucht jede Plattform Ihren eigenen Zugang: YouTube über die Google-Anmeldung unter „Zugänge“ (mit Erlaubnis zum Hochladen), Instagram über ein Token Ihrer Meta-App mit dem Recht „instagram_business_content_publish“, TikTok über Ihre TikTok-App mit dem Recht „video.publish“. Instagram und TikTok laden nur aus den Apps hoch.',
    'Solange Google oder TikTok Ihre eigene App nicht geprüft haben, erscheinen die Videos dort nur privat. Sie schalten sie in YouTube Studio oder in TikTok frei.',
    'Fotos und Plattformen ohne Zugang übergeben Sie mit „Von Hand teilen“. Mit „Im Content-Planer speichern“ bleibt der Beitrag samt Links erhalten.',
  ], route: '/posten'),

  HilfeThema('Konto und Daten', 'Eigene Schlüssel: KI, Meta-API und YouTube', 'Auch in der Web-Version.', [
    'Die Einrichtung fragt die Zugänge ab. Später finden Sie sie unter „Einstellungen“, Reiter „Zugänge“.',
    'KI: Anbieter wählen (Groq, Claude, ChatGPT, Gemini oder eigener Server) und Schlüssel eintragen. Ohne eigenen Schlüssel läuft die Web-Version über den gemeinsamen Groq-Zugang.',
    'Instagram: Token aus Ihrer Meta-App eintragen. In der Web-Version wählen Sie „Token prüfen und hinterlegen“; es gilt dann auf allen Geräten. KI- und YouTube-Schlüssel bleiben im jeweiligen Browser.',
  ], route: '/profil'),

  HilfeThema('Konto und Daten', 'Speicherort wählen', 'Ihre Daten bleiben bei Ihnen.', [
    'Sie melden sich mit E-Mail und Passwort an. Im Konto liegen nur Einstellungen; Ihre Daten speichert die App auf dem Gerät und in Ihrem eigenen Speicher, am besten Google Drive.',
    'Auf einem weiteren Gerät melden Sie sich mit demselben Konto an und dann bei Google: Speicherort und Kennungen kommen aus dem Konto, die Daten aus Ihrem Google Drive.',
    'Für weitere Geräte wählen Sie unter „Einstellungen“, „Abgleich“: einen Cloud-Ordner (iCloud, Google Drive, Dropbox; Mac und Windows), Ihre Nextcloud oder Ihr Google Drive mit eigenem Google-Zugang.',
    'Schlüssel übertragen Sie unter „Zugänge“ mit „Verschlüsselt ablegen“ und auf dem anderen Gerät „Schlüssel holen“.',
    'Hatten Sie früher ein Konto: unter personaldashboard.duckdns.org/konto/ anmelden, Daten exportieren und hier unter „Einstellungen“, „Daten“, „Wiederherstellen“ einlesen.',
  ], route: '/profil'),

  HilfeThema('Konto und Daten', 'Apple-Kalender verbinden', 'Termine mit iPhone, iPad und Mac abgleichen (in den Apps).', [
    'Erstellen Sie unter account.apple.com, „Anmelden und Sicherheit“, ein app-spezifisches Passwort.',
    'In der App: „Einstellungen“, „Zugänge“, Abschnitt „Apple-Kalender“. Apple-ID und dieses Passwort eintragen, „Verbinden und Kalender wählen“.',
    'Abgeglichen wird in beide Richtungen beim Öffnen des Kalenders und mit dem Abgleich-Knopf, für die letzten 60 Tage und das nächste Jahr. Wiederkehrende Termine kommen als einzelne Einträge herein; ändern Sie Serien im Apple-Kalender.',
    'Andere Kalender wie Nextcloud oder Fastmail verbinden Sie genauso, mit deren CalDAV-Adresse im Feld „Server“. Im Browser lässt Apple diese Verbindung nicht zu.',
  ], route: '/calendar'),

  HilfeThema('Konto und Daten', 'Eigener Google-Zugang', 'Für Drive-Abgleich, Google-Kalender und Gmail, ohne Konto bei uns.', [
    'Legen Sie in der Google Cloud ein Projekt an und aktivieren Sie Drive-, Kalender- und Gmail-API.',
    'Apps (Mac, Windows, Android): OAuth-Client vom Typ „Desktop-App“; Client-ID und Clientschlüssel unter „Zugänge“ eintragen.',
    'Browser: OAuth-Client vom Typ „Webanwendung“ mit der Adresse der App als JavaScript-Ursprung und der unter „Zugänge“ angezeigten Weiterleitung. Dort Client-ID eintragen. Die Anmeldung gilt im Browser etwa eine Stunde.',
    'Solange Ihr Google-Projekt im Testmodus ist, tragen Sie Ihre eigene Google-Adresse als Testnutzer ein.',
  ], route: '/profil'),

  HilfeThema('Reichweite', 'TikTok verbinden', 'Follower und Videos mit eigener TikTok-App (in den Apps).', [
    'Legen Sie unter developers.tiktok.com eine App an, mit „Login Kit“ für Desktop und der „Display API“. Rechte: user.info.basic, user.info.stats, video.list, video.publish.',
    'Tragen Sie als Weiterleitung http://localhost:8723/callback/ ein. Solange die App nicht von TikTok geprüft ist, fügen Sie Ihr eigenes TikTok-Konto als Testnutzer hinzu.',
    'In der App: „Statistik“, Reiter „Konto“, Karte „TikTok“: Client Key und Client Secret eintragen und „Mit TikTok verbinden“.',
    'Ohne eigene App geht weiterhin der Import Ihres TikTok-Datenexports unter „Statistik“, Reiter „Daten“.',
  ], route: '/social'),

  HilfeThema('Konto und Daten', 'Einstellungen', 'Was Sie wo ändern.', [
    'Profil: Darstellung (Hell, Dunkel, wie das Gerät), Erinnerungen, Name, Rechnungsangaben, Vorgaben für Zahlungsziel, Angebotsdauer und Umsatzsteuer, Abschnitte der Startseite, Kosten und Preise, Menü.',
    'Zugänge: KI, Instagram, TikTok, YouTube, Google, Apple-Kalender und Cloud. Abgleich: Speicherort für weitere Geräte.',
    'Daten: Papierkorb, Sicherung erstellen und wiederherstellen, alles endgültig löschen.',
  ], route: '/profil'),

  // Konto und Daten
  HilfeThema(
      'Konto und Daten',
      'Google-Kalender und Gmail verbinden',
      'Mit Ihrem eigenen Google-Zugang (Mac und Windows).',
      [
        'Google verlangt für die Cloud-Konsole die Zwei-Faktor-Anmeldung und in der Regel ein volljähriges Konto.',
        'Öffnen Sie die Google Cloud, wählen Sie oben ein Projekt oder legen Sie eines an.',
        'Aktivieren Sie unter „APIs und Dienste“ die „Google Calendar API“, die „Gmail API“ und für Galerien die „Google Drive API“.',
        'Richten Sie unter „Google Auth Platform“ den Zustimmungsbildschirm ein. Firmenkonten mit eigener Domain wählen „Intern“, alle anderen „Extern“ und veröffentlichen die App, sonst läuft die Anmeldung nach sieben Tagen ab.',
        'Legen Sie unter „Clients“ einen Client vom Typ „Desktop-App“ an und sichern Sie Client-ID und Clientschlüssel sofort.',
        'Tragen Sie beide in der App unter „Einstellungen“, „Zugänge“ ein und tippen Sie auf „Mit Google verbinden“. Bei „Google hat diese App nicht überprüft“ wählen Sie „Erweitert“ und dann den Weg zu Ihrer App.',
        'Im „Kalender“ wählen Sie im Google-Menü „Jetzt synchronisieren“.',
        'Verbinden Sie Google nur auf einem Gerät und gleichen Sie die anderen mit der App ab, sonst können Termine doppelt entstehen.',
      ],
      route: '/profil',
      link: ('Google Cloud öffnen', 'https://console.cloud.google.com/apis/credentials'),
      nurLokal: true),
  HilfeThema(
      'Konto und Daten',
      'Geräte abgleichen',
      'Dieselben Daten auf Rechner und Handy.',
      [
        'Öffnen Sie „Einstellungen“, Reiter „Abgleich“ und tragen Sie auf jedem Gerät dasselbe ein.',
        '„Ordner“ (Mac, Windows): ein Ordner, den iCloud Drive, Dropbox, OneDrive, Google Drive oder Syncthing abgleicht.',
        '„WebDAV“ (alle Geräte): Nextcloud, ownCloud oder ein eigenes NAS mit https-Adresse.',
        'Eine Passphrase verschlüsselt die abgelegte Datei. Ohne sie ist die Datei nicht lesbar.',
        'Abgeglichen wird beim Start, kurz nach Änderungen und jede Minute. Je Eintrag gewinnt die neuere Änderung. Zugänge und Schlüssel werden nicht abgeglichen.',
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
  HilfeThema('Konto und Daten', 'Wenn etwas nicht klappt', 'Häufige Meldungen und ihre Lösung.', [
    '„Hat den Schlüssel abgelehnt“: Schlüssel neu kopieren, auf Leerzeichen achten und prüfen, ob er zum gewählten Anbieter gehört.',
    '„Grenze erreicht“: kurz warten. Bei kostenpflichtigen Anbietern Guthaben und Limit prüfen.',
    'Instagram meldet ein abgelaufenes Token: in der Meta-App ein neues erzeugen und eintragen.',
    'Google „redirect_uri_mismatch“ oder „invalid_client“: Der Client ist kein Desktop-Client oder der Schlüssel falsch kopiert.',
    'Abgleich „Passphrase stimmt nicht“: auf allen Geräten dieselbe Passphrase eintragen.',
    'Bleibt der Fehler, beschreiben Sie ihn auf der Projektseite unter „Issues“. Fügen Sie dort niemals Schlüssel oder Passwörter ein.',
  ], link: (
    'Fehler melden',
    'https://github.com/laith2727/personal-dashboard/issues'
  )),
];
