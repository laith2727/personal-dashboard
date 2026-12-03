# Anleitung: Personal Dashboard auf Mac, Windows, Android, iPhone

Die lokale Version läuft **ohne Server und ohne Konto**. Alle Daten liegen in einer Datei auf Ihrem Rechner.

## Herunterladen
Unter [Releases](https://github.com/laith2727/personal-dashboard/releases/latest) die Datei für Ihr System laden:
- `Personal-Dashboard-macOS.zip`
- `Personal-Dashboard-Windows.zip`

## Installieren oder aktualisieren über das Terminal
Ein Befehl lädt die neueste Version, ersetzt die alte und startet die App. Ihre Daten bleiben erhalten. Beenden Sie die App vorher.

Mac (Programm „Terminal“):
```bash
curl -fsSL https://raw.githubusercontent.com/laith2727/personal-dashboard/main/tools/install.sh | bash
```
Windows (Programm „PowerShell“, ohne Administratorrechte):
```powershell
irm https://raw.githubusercontent.com/laith2727/personal-dashboard/main/tools/install.ps1 | iex
```
Die Befehle führen ein Skript aus diesem Repository aus ([install.sh](../tools/install.sh), [install.ps1](../tools/install.ps1)). Auf diesem Weg erscheint die Sicherheitsabfrage beim ersten Start in der Regel nicht, weil die Datei nicht über den Browser kommt. Nutzen Sie die Befehle nur, wenn Sie diesem Projekt vertrauen.

## Von Hand installieren
- **Mac:** ZIP entpacken, „Personal Dashboard“ in den Ordner „Programme“ ziehen. Beim ersten Start: Rechtsklick auf die App, „Öffnen“, dann „Öffnen“ bestätigen. Die App ist nicht bei Apple signiert (das kostet jährlich Geld), deshalb fragt macOS einmal nach.
- **Windows:** ZIP entpacken (Rechtsklick, „Alle extrahieren“), `personal_dashboard.exe` starten. Erscheint „Der Computer wurde durch Windows geschützt“, auf „Weitere Informationen“ und dann „Trotzdem ausführen“ klicken. Die App ist nicht signiert.

## iPhone und iPad
In Safari [personaldashboard.duckdns.org/lokal/](https://personaldashboard.duckdns.org/lokal/) öffnen, auf „Teilen“ tippen und „Zum Home-Bildschirm“ wählen. Die Daten bleiben im Gerät. Abgleich geht dort nur über einen WebDAV-Server, der Zugriffe aus dem Browser erlaubt (CORS); sonst über „Sicherung erstellen“ und „Wiederherstellen“.

## Was drin ist
Posten, Projekte, Kunden, Kalender, Zeiterfassung, Locations, Equipment, Angebote und Rechnungen (PDF), Finanzen, Verträge und Releases (mit Unterschrift), E-Mail-Vorlagen (öffnen in Ihrer Mail-App), Content-Planer, Social-Analyse mit Import von TikTok- und Instagram-Exporten (CSV, JSON).

## Hilfe in der App
Der Punkt **„Hilfe und Anleitung“** in der Navigation (auf dem Handy das Fragezeichen auf der Startseite) erklärt jeden Bereich Schritt für Schritt und ist durchsuchbar.

## Neu in 0.7
- **Startseite „Heute“** mit Terminen, Beiträgen, Reichweite, Zielen und Fälligem; **Suche** und **Wochenrückblick**.
- **Statistik** (Instagram, TikTok, YouTube) ist eine Seite (Reiter „Konto“ für die Verbindung).
- **Projektseite**: Termine, Zeiten (als Rechnung abrechnen), Angebote, Rechnungen, Verträge, Packliste, Moodboard, **Drehplan als PDF**.
- **Rechnungen**: E-Rechnung (XRechnung, nicht amtlich geprüft: erste Datei mit dem KoSIT-Validator kontrollieren), Mahnungen, Wiederholungen, Preisrechner.
- **Finanzen**: Belege an Buchungen, Jahresübersicht als PDF und CSV.
- **Locations**: Sonnenaufgang, goldene und blaue Stunde (Koordinaten eintragen).
- **Mitteilungen** auf Mac, Windows und Android (Einstellungen, „Profil“).
- Menü anpassbar, eigene Links, Caption-Vorlagen und Hashtag-Sets, Ideen aus dem Assistenten.

Belege und Bilder liegen in derselben Datei wie Ihre Daten und wandern beim Abgleich mit. Im Browser (iPhone) fasst der Speicher nur etwa 5 MB.

## Neu in 0.8
- **Galerien:** eigene Nextcloud/ownCloud verbinden (App-Passwort), Dateien hochladen, Link mit Passwort und Ablauf erzeugen; oder Freigabelinks jeder anderen Cloud einfügen. Verknüpft mit Kunden und Projekten. Hochladen nur in der installierten App.

## Neu in 0.9
- **Galerien direkt zu Google Drive** (Mac, Windows): im Google-Cloud-Projekt zusätzlich die „Google Drive API“ aktivieren, in „Galerien“ auf „Google Drive verbinden“ tippen und den Drive-Haken setzen. Die App erhält nur das Recht `drive.file` (eigene Dateien). Kein Passwort und Ablaufdatum bei Drive-Links.

## Neu in 0.10
- **Einrichtung mit allem:** Rechnungsangaben, Kosten- und Preiskalkulation, Zugänge (KI, Instagram, YouTube, Google, Cloud), Abgleich und Mitteilungen. Erneut aufrufbar unter Einstellungen, „Profil“.
- **Kosten und Preise:** Betriebsausgaben, Ausrüstung, Lebensunterhalt und Arbeitszeit ergeben Tages- und Stundensatz.
- **YouTube** anbinden (eigener API-Schlüssel, „YouTube Data API v3“): Abonnenten, Videos, Aufrufe, Likes, Kommentare. TikTok weiterhin per Datei-Import.
- **Papierkorb** (30 Tage), **Stornieren** statt Löschen bei verschickten Rechnungen, Rechnungsnummern werden nie neu vergeben.
- **Kunden aus CSV** importieren.
- Aufgeräumt: gleiche Namen, „Neu“ immer unten rechts, Links und Wochenrückblick auf der Startseite.
- Behoben: Speichern-Knopf in den Einstellungen, keine Android-Cloud-Sicherung der Schlüssel mehr, deutsche Zahlen.

## Neu in 0.19

- **Aufs Wesentliche:** Menü mit Projekten, Kalender, Kunden, Shotlists, Equipment, Zeiterfassung, Angeboten und Rechnungen, Rechner und Instagram; alles Weitere schaltet man unter „Menü anpassen“ ein.
- **TikTok und YouTube entfernt.** Gespeicherte Zahlen bleiben erhalten.
- **Zugänge** als aufklappbare Karten je Dienst, Instagram in drei Schritten.
- **Startseite** direkt anpassbar; Verknüpfungen legt man selbst an.

## Nicht mehr enthalten

„Auf Instagram posten“ und der Content-Planer sind entfernt. Vorhandene Einträge bleiben in Daten und Sicherung erhalten. Die Instagram-Statistik bleibt.

## Neu in 1.2.1

- Die Google-Anmeldung wartet bei fehlender Verbindung, bis die App wieder im Vordergrund ist, und erklärt Netzfehler verständlich.
- Abgeschnittene Beschriftungen im Abgleich und die Schrift der Seitentitel berichtigt.

## Neu in 1.2

- **Rechnung gestalten:** Bausteine verschieben, Größe, Schrift und Farben anpassen, eigene Texte und Linien, eigenes Logo (Einrichtung, Einstellungen, Editor).

## Neu in 1.1

- **Stoppuhr als Mitteilung (Android):** Der laufende Timer steht mit mitlaufender Zeit in der Mitteilungsleiste.

## Startseite

Unter der Startadresse liegt eine Startseite mit Funktionen und Download-Seite (`site/`); die App liegt unter `/app/`. `tools/web_aufbau.sh` setzt beides zusammen.

## Version 1.0.0: erste öffentliche Version

- Die Version steht im Menü, auf der Anmeldung und auf der Download-Seite.
- „Erste Schritte“ prüft Anschrift und Bankverbindung getrennt.

## Neu in 0.22

- **Update-Hinweis:** Die installierten Apps zeigen auf der Startseite „Update verfügbar“, sobald ein neueres Release bereitliegt. Eigene Instanzen setzen `--dart-define=UPDATE_REPO=<name>/<repo>`. Bei jeder Version `Aktualisierung.version` in `lib/services/aktualisierung.dart` mit anheben.

## Neu in 0.21

- **Ein Google-Zugang für alle Geräte** (Typ „Webanwendung“, Weiterleitungen `http://127.0.0.1:53682` und `<Web-Adresse>/oauth/token.html`): Anleitung mit Kopierknöpfen in der App, die heruntergeladene JSON-Datei wird eingelesen. Bestehende Desktop-Zugänge funktionieren in den Apps weiter. Eigene Instanzen setzen `--dart-define=WEB_ADRESSE=https://…`.
- **Abgleich:** Google Drive steht vorn; Cloud-Ordner und WebDAV unter „Andere Wege anzeigen“.

## Neu in 0.20

- **Shotlist neu:** Szenen, Technik, Storyboard-Bilder, Zeitplan, Vorlagen, Ansicht „Am Set“, CSV und PDF (Tabelle oder Storyboard).
- **Eigenes Teilen-Fenster** für PDFs: ansehen, speichern, E-Mail, WhatsApp, drucken.
- **Rechnungen beim Equipment** hinterlegen.
- „Erste Schritte“ verschwindet, wenn alles erledigt ist; Google-Fehler erklären, was zu tun ist.

## Neu in 0.18

- **Konto mit E-Mail und Passwort** (Startadresse und Apps): Im Konto (Supabase) liegen nur Einstellungen, die Daten auf dem Gerät und im eigenen Google Drive. Ältere Kontodaten holt jedes Gerät, das noch keine eigenen Daten hat (seit 0.19.1); neuere Stände aus dem Abgleich haben Vorrang. Selbst gebaute Apps: `--dart-define=KONTO_URL=… --dart-define=KONTO_KEY=…`.

## Neu in 0.12

- **Kein Server des Betreibers:** Auch die Web-Version speichert auf dem Gerät. Die frühere Version mit Konto bleibt vorerst unter `/konto/`, um Daten zu exportieren.
- **Abgleich über den eigenen Speicher:** Cloud-Ordner, Nextcloud oder Google Drive (eigener Google-Zugang).
- **Ein Klick postet überall:** Videos gehen mit den eigenen Zugängen direkt zu YouTube, Instagram und TikTok.
- **TikTok:** Follower und Videos über die eigene TikTok-Entwickler-App (in den Apps).
- **Hell und Dunkel:** unter Einstellungen, „Darstellung“.
- **Google im Browser und auf Android:** Drive-Abgleich, Google-Kalender und Gmail mit eigenem Google-Zugang (im Browser Typ „Webanwendung“).
- **Apple-Kalender:** Abgleich in beide Richtungen über CalDAV (app-spezifisches Passwort), auch Nextcloud und andere.
- **Schlüssel übertragen:** verschlüsselt mit eigener Passphrase zwischen Geräten.

## Neu in 0.11

- **Posten:** Video oder Foto und Text einmal vorbereiten und nacheinander an Instagram, TikTok und YouTube übergeben; Einträge landen im Content-Planer.
- **Einfacheres Menü:** Selteneres liegt unter „Weitere Werkzeuge“, die Startseite zeigt nur Abschnitte mit Inhalt.

## Erste Einrichtung
Beim ersten Start lesen Sie die Hinweise zu Ihren Daten, tragen Ihren Namen und Ihre Tätigkeit ein und, wenn Sie möchten, die Angaben für Rechnungen. Alles lässt sich später unter „Einstellungen“ ändern. Nutzen Sie die App schon auf einem anderen Gerät, tippen Sie bei der Namensfrage auf „Ich nutze die App schon auf einem anderen Gerät“.

## Zugänge für KI, Instagram und Google
Unter **Einstellungen, „Zugänge“** tragen Sie eigene Schlüssel ein. Die App spricht damit direkt mit dem Anbieter. Die Schlüssel werden mit dem Abgleich über Google Drive oder mit Passphrase auf Ihre anderen Geräte gebracht (nie unverschlüsselt in Ordner oder Server) und beim vollständigen Löschen entfernt.

### KI-Assistent: eigene KI wählen
Unter „KI-Anbieter für den Assistenten“ wählen Sie, wer antwortet. Jeder Anbieter behält Schlüssel und Modell, Sie können jederzeit wechseln.

| Anbieter | Schlüssel | Kosten |
|---|---|---|
| Groq (voreingestellt) | [console.groq.com/keys](https://console.groq.com/keys) | kostenlos mit Mengenbegrenzung |
| Claude (Anthropic) | [platform.claude.com](https://platform.claude.com/settings/keys) | nach Verbrauch |
| ChatGPT (OpenAI) | [platform.openai.com/api-keys](https://platform.openai.com/api-keys) | nach Verbrauch |
| Gemini (Google) | [aistudio.google.com/apikey](https://aistudio.google.com/apikey) | kostenloses Kontingent, dann nach Verbrauch |
| Eigener Server | [Ollama](https://ollama.com), Adresse `http://localhost:11434/v1` | keine, das Modell läuft bei Ihnen |

Ein Abo wie ChatGPT Plus oder Claude Pro enthält **keinen** API-Zugang. Setzen Sie beim Anbieter ein Ausgabenlimit. Das Modell wählen Sie über das Listen-Symbol; Groq und Claude haben ein voreingestelltes.

**Was die KI bekommt:** mit jeder Frage Ihre Instagram-Daten (Konto, 30-Tage-Summen, Verlauf, Zielgruppe, Ranglisten, Beiträge mit Kennzahlen und Text) und den Content-Plan. Termine, Projekttitel, offene Rechnungsbeträge und Finanzsummen nur, wenn Sie „Termine, Projekte und Finanzen mitgeben“ einschalten. Groq und lokale Modelle bekommen wegen ihrer Grenzen eine gekürzte Fassung.

### Instagram-Auswertung
Nötig ist ein Instagram-Konto vom Typ „Business“ oder „Creator“.
1. Auf [developers.facebook.com/apps](https://developers.facebook.com/apps/) eine eigene App anlegen und das Produkt „Instagram“ („API mit Instagram-Anmeldung“) hinzufügen.
2. Ihr Instagram-Konto unter den App-Rollen als Tester hinzufügen und die Einladung in Instagram annehmen.
3. Bei der Instagram-API „Token generieren“ wählen und die Rechte für Basisdaten und Insights bestätigen.
4. Das Token in der App bei „Instagram-Token“ eintragen. Danach im Bereich „Instagram“ auf „Instagram jetzt abrufen“ tippen.

Abgerufen werden Profil, bis zu 300 Beiträge mit Kennzahlen (bei Reels auch die mittlere Wiedergabezeit), gerade sichtbare Stories, Summen der letzten 30 Tage, Reichweite je Tag und Zielgruppe. Beim Öffnen der App holt sie neu, wenn der Stand älter als sechs Stunden ist. Direktnachrichten und Kommentartexte werden nicht geholt.

Das Token gilt 60 Tage. Die App verlängert es beim Abruf selbst; wer länger als 60 Tage nicht abruft, erzeugt ein neues.

### Google-Kalender und Gmail (Mac und Windows; Android ungetestet, nicht in der iPhone-Web-App)
Google verlangt für die Cloud-Konsole die **Zwei-Faktor-Anmeldung** und in der Regel ein volljähriges Konto.
1. [console.cloud.google.com](https://console.cloud.google.com/) öffnen, oben ein Projekt wählen oder neu anlegen.
2. Unter „APIs und Dienste“ die **Google Calendar API** und die **Gmail API** aktivieren.
3. Unter „Google Auth Platform“ den Zustimmungsbildschirm einrichten (App-Name, Ihre E-Mail). Bei „Zielgruppe“: Firmenkonten mit eigener Domain wählen „Intern“ (keine Warnung, nur Adressen der Domain). Sonst „Extern“ und die App veröffentlichen; im Testmodus läuft die Anmeldung nach sieben Tagen ab.
4. Unter „Clients“, „Client erstellen“, Anwendungstyp **Webanwendung** mit den Adressen, die die App unter „Zugänge“, „Google“ anzeigt.
5. **Client-ID und Clientschlüssel sofort sichern** (Passwort-Manager). Google zeigt den Schlüssel meist nur einmal; geht er verloren, legen Sie einen neuen Client an.
6. In der App unter „Zugänge“ beide Werte eintragen und **„Mit Google verbinden“** wählen. Im Browser Ihr Konto wählen. Bei „Google hat diese App nicht überprüft“ auf „Erweitert“ und „Zu … gehen“: es ist Ihre eigene App.
7. Im Kalender über das Wolken-Symbol „Jetzt synchronisieren“.

Ein neuer Client kann einige Minuten brauchen, bis er funktioniert. Verbinden Sie Google nur auf **einem** Gerät und gleichen Sie die anderen mit der App ab, sonst können Termine doppelt entstehen.

## Was es nur online gibt
Funktionen, die dauerhaft einen Server brauchen: automatisches Veröffentlichen zum Termin und der Kalender-Abo-Link (siehe [SELBST_HOSTEN.md](SELBST_HOSTEN.md)).

## Geräte abgleichen
Unter Einstellungen, „Geräte abgleichen“, auf jedem Gerät dasselbe eintragen:
- **Ordner** (Mac, Windows): ein Ordner, den iCloud Drive, Dropbox, OneDrive, Google Drive oder Syncthing abgleicht.
- **WebDAV** (alle Geräte, auch Android): Nextcloud, ownCloud oder ein eigenes NAS, Adresse mit `https://`.
- **Passphrase** (empfohlen): verschlüsselt die abgelegte Datei mit AES-256. Ohne die Passphrase ist sie nicht lesbar.

Abgeglichen wird beim Start, kurz nach jeder Änderung und jede Minute. Je Eintrag gewinnt die neuere Änderung, die Uhren der Geräte sollten also stimmen. Grenzen: Wer auf zwei Geräten ohne Abgleich Rechnungen anlegt, kann dieselbe Rechnungsnummer doppelt vergeben. Ein Gerät, das länger als 90 Tage nicht abgeglichen hat, kann gelöschte Einträge zurückbringen. Eine bereits geöffnete Ansicht zeigt neue Daten erst nach erneutem Öffnen oder Aktualisieren.

## Ihre Daten
- Speicherort (die Datei `personal_dashboard_daten.json`, daneben eine Sicherungskopie `.bak`): macOS `~/Library/Application Support/io.github.laith2727.personaldashboard/`, Windows `%APPDATA%\personaldashboard\personal_dashboard\`.
- **Automatische Sicherungen** (Mac, Windows, Android): im Unterordner `sicherungen-personal_dashboard_daten.json`, eine je Tag, die letzten sieben. Zurückholen über „Wiederherstellen“.
- **Sicherung erstellen:** Einstellungen, „Sicherung erstellen“. Mit einer Passphrase (mindestens 8 Zeichen) ist die Datei verschlüsselt und enthält auch Ihre Zugänge (KI, Instagram, Google) und die Abgleich-Einstellung. Ohne Passphrase nur die Daten.
- **Wiederherstellen** nach Neuinstallation oder auf einem neuen Gerät: beim ersten Start bei der Namensfrage „Aus einer Sicherung wiederherstellen“, später unter Einstellungen „Wiederherstellen“. Bewahren Sie Datei und Passphrase außerhalb des Geräts auf.
- Es werden keine Daten an uns gesendet, und die App lädt nichts nach.
- **Löschen:** Einstellungen, „Alle Daten löschen“. Bei eingerichtetem Abgleich wird das auch auf den anderen Geräten gelöscht.

## Wenn etwas nicht klappt
| Problem | Lösung |
|---|---|
| Mac: „App ist beschädigt“ oder lässt sich nicht öffnen | Rechtsklick, „Öffnen“; sonst Systemeinstellungen, „Datenschutz & Sicherheit“, „Dennoch öffnen“ |
| Windows: Warnung beim Start | „Weitere Informationen“, „Trotzdem ausführen“ |
| Google: „redirect_uri_mismatch“ oder „invalid_client“ | Der Client ist kein Desktop-Client, oder Schlüssel falsch kopiert |
| Google: „access_blocked“ | Konto nicht als Testnutzer eingetragen oder bei „Intern“ eine Adresse außerhalb der Domain |
| Google-Anmeldung läuft nach einer Woche ab | Projekt steht auf „Testen“: App veröffentlichen |
| Gmail: „kein Gmail-Postfach“ | Ein Konto mit Gmail verbinden |
| Abgleich: „Passphrase stimmt nicht“ | Auf allen Geräten dieselbe Passphrase eintragen |

Fehler gefunden? Melden Sie ihn unter [Issues](https://github.com/laith2727/personal-dashboard/issues).

## Selbst bauen
```bash
flutter build macos --release     # oder: flutter build windows --release
```
Ohne `--dart-define=SUPABASE_URL=…` läuft die App automatisch im lokalen Modus.
