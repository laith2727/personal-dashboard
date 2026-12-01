# Lokale Version (Mac und Windows)

Die Desktop-Version läuft **ohne Server und ohne Konto**. Alle Daten liegen in einer Datei auf Ihrem Rechner.

## Herunterladen
Unter [Releases](https://github.com/laith2727/personal-dashboard/releases/latest) die Datei für Ihr System laden:
- `Personal-Dashboard-macOS.zip`
- `Personal-Dashboard-Windows.zip`

## Installieren
- **Mac:** ZIP entpacken, `personal_dashboard.app` in den Ordner „Programme“ ziehen. Beim ersten Start: Rechtsklick auf die App, „Öffnen“, dann „Öffnen“ bestätigen. Die App ist nicht bei Apple signiert (das kostet jährlich Geld), deshalb fragt macOS einmal nach.
- **Windows:** ZIP entpacken (Rechtsklick, „Alle extrahieren“), `personal_dashboard.exe` starten. Erscheint „Der Computer wurde durch Windows geschützt“, auf „Weitere Informationen“ und dann „Trotzdem ausführen“ klicken. Die App ist nicht signiert.

## Was drin ist
Pipeline, Kunden, Kalender, Zeiterfassung, Locations, Equipment, Angebote und Rechnungen (PDF), Finanzen, Verträge und Releases (mit Unterschrift), E-Mail-Vorlagen (öffnen in Ihrer Mail-App), Content-Planer, Social-Analyse mit Import von TikTok- und Instagram-Exporten (CSV, JSON).

## Was es nur online gibt
Funktionen, die einen Server brauchen: Instagram-Abruf und automatisches Veröffentlichen, Google-Kalender-Abgleich, Kalender-Abo-Link, Versand über Gmail, KI-Assistent. Dafür gibt es die Online-Version (siehe [SELBST_HOSTEN.md](SELBST_HOSTEN.md)).

## Ihre Daten
- Speicherort (die Datei `personal_dashboard_daten.json`, daneben eine Sicherungskopie `.bak`): macOS `~/Library/Containers/com.example.personalDashboard/Data/Library/Application Support/…`, Windows `%APPDATA%\com.example\personal_dashboard`.
- **Sichern:** Einstellungen, „Daten exportieren“ speichert alles als eine Datei. Zum Umzug auf einen anderen Rechner die Datendatei kopieren.
- Es werden keine Daten an uns oder Dritte gesendet. Nur die Schrift wird beim ersten Start online geladen, ohne Netz nutzt die App eine Standardschrift.
- **Löschen:** Einstellungen, „Alle Daten löschen“.

## Selbst bauen
```bash
flutter build macos --release     # oder: flutter build windows --release
```
Ohne `--dart-define=SUPABASE_URL=…` läuft die App automatisch im lokalen Modus.
