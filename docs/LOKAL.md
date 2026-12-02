# Lokale Version (Mac, Windows, Android)

Die Desktop-Version läuft **ohne Server und ohne Konto**. Alle Daten liegen in einer Datei auf Ihrem Rechner.

## Herunterladen
Unter [Releases](https://github.com/laith2727/personal-dashboard/releases/latest) die Datei für Ihr System laden:
- `Personal-Dashboard-macOS.zip`
- `Personal-Dashboard-Windows.zip`

## Installieren
- **Mac:** ZIP entpacken, „Personal Dashboard“ in den Ordner „Programme“ ziehen. Beim ersten Start: Rechtsklick auf die App, „Öffnen“, dann „Öffnen“ bestätigen. Die App ist nicht bei Apple signiert (das kostet jährlich Geld), deshalb fragt macOS einmal nach.
- **Windows:** ZIP entpacken (Rechtsklick, „Alle extrahieren“), `personal_dashboard.exe` starten. Erscheint „Der Computer wurde durch Windows geschützt“, auf „Weitere Informationen“ und dann „Trotzdem ausführen“ klicken. Die App ist nicht signiert.

## iPhone und iPad
In Safari [personaldashboard.duckdns.org/lokal/](https://personaldashboard.duckdns.org/lokal/) öffnen, auf „Teilen“ tippen und „Zum Home-Bildschirm“ wählen. Die Daten bleiben im Gerät. Abgleich geht dort nur über einen WebDAV-Server, der Zugriffe aus dem Browser erlaubt (CORS); sonst über „Daten exportieren“ und „Daten importieren“.

## Was drin ist
Pipeline, Kunden, Kalender, Zeiterfassung, Locations, Equipment, Angebote und Rechnungen (PDF), Finanzen, Verträge und Releases (mit Unterschrift), E-Mail-Vorlagen (öffnen in Ihrer Mail-App), Content-Planer, Social-Analyse mit Import von TikTok- und Instagram-Exporten (CSV, JSON).

## KI und Instagram in der lokalen App
Unter Einstellungen, „Zugänge“ tragen Sie eigene Schlüssel ein; die App spricht dann direkt mit dem Anbieter:
- **KI-Assistent:** ein kostenloser Schlüssel von console.groq.com.
- **Instagram-Auswertung:** ein Token aus Ihrer eigenen Meta-App („Instagram API“, „Token generieren“), Business- oder Creator-Konto.

## Google-Kalender und Gmail (Mac, Windows; Android ungetestet)
1. In der [Google Cloud](https://console.cloud.google.com/) ein Projekt anlegen, „Google Calendar API“ und „Gmail API“ aktivieren.
2. Unter „Anmeldedaten“ einen OAuth-Client vom Typ **Desktop-App** erstellen. Beim Zustimmungsbildschirm sich selbst als Testnutzer eintragen oder die App veröffentlichen (im Testmodus läuft die Anmeldung nach sieben Tagen ab).
3. In der App unter Einstellungen, „Zugänge“ Client-ID und Clientschlüssel eintragen und „Mit Google verbinden“.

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
- **Automatische Sicherungen** (Mac, Windows, Android): im Unterordner `sicherungen-personal_dashboard_daten.json`, eine je Tag, die letzten sieben. Zurückholen über „Daten importieren“.
- **Sichern:** Einstellungen, „Daten exportieren“ speichert alles als eine Datei.
- Es werden keine Daten an uns gesendet, und die App lädt nichts nach.
- **Löschen:** Einstellungen, „Alle Daten löschen“. Bei eingerichtetem Abgleich wird das auch auf den anderen Geräten gelöscht.

## Selbst bauen
```bash
flutter build macos --release     # oder: flutter build windows --release
```
Ohne `--dart-define=SUPABASE_URL=…` läuft die App automatisch im lokalen Modus.
