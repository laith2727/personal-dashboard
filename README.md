# Personal Dashboard

Kostenloses Open-Source-Dashboard für **Foto- und Videografen**: Kunden, Projekte, Shotlists, Kalender, Angebote und Rechnungen, Verträge und Releases, Finanzen, Zeiten, Equipment, Locations, E-Mail-Vorlagen und ein KI-Assistent in einer App für Mac, Windows, Android, iPhone und Web (gebaut mit Flutter).

## Herunterladen
Die lokale Version läuft ohne Konto und ohne Server, die Daten bleiben auf Ihrem Gerät. Optional gleichen sich Geräte über Ihren eigenen Cloud-Ordner oder WebDAV ab.

| Gerät | Download |
|---|---|
| Mac | [Personal-Dashboard-macOS.zip](https://github.com/laith2727/personal-dashboard/releases/latest/download/Personal-Dashboard-macOS.zip) |
| Windows | [Personal-Dashboard-Windows.zip](https://github.com/laith2727/personal-dashboard/releases/latest/download/Personal-Dashboard-Windows.zip) |
| Android | [Personal-Dashboard-Android.apk](https://github.com/laith2727/personal-dashboard/releases/latest/download/Personal-Dashboard-Android.apk) |
| iPhone, iPad | [Web-App öffnen](https://personaldashboard.duckdns.org/lokal/), dann „Zum Home-Bildschirm“ |

**Installation über das Terminal** (auch zum Aktualisieren):

```bash
curl -fsSL https://raw.githubusercontent.com/laith2727/personal-dashboard/main/tools/install.sh | bash
```
```powershell
irm https://raw.githubusercontent.com/laith2727/personal-dashboard/main/tools/install.ps1 | iex
```

**[Anleitung](docs/LOKAL.md):** Installation, erste Einrichtung, Abgleich zwischen Geräten, KI, Instagram, Google-Kalender und Gmail, Hilfe bei Problemen.

*English: a free, open-source all-in-one app for photographers and videographers (Flutter). Runs locally without any server; optional sync via your own folder or WebDAV. AGPL-3.0.*

## Funktionen

- **Startseite** mit Begrüßung, heutigen Terminen, Fristen, Monatszahlen und laufenden Projekten
- **Projekte:** Kanban-Pipeline mit Fristen, Budget, Checkliste, Lieferlink und Shotlist für den Dreh
- **Kunden** mit Detailansicht (Kontakt, Projekte, Termine, Rechnungen), **Locations**, **Equipment**, **Zeiterfassung**
- **Angebote und Rechnungen** als PDF mit Kleinunternehmer-Regelung und fortlaufender Nummer
- **Verträge und Releases** mit digitaler Unterschrift und PDF
- **Finanzen** mit Monatsübersicht und Verlauf
- **Kalender** mit Monatsansicht, CSV, optional Google-Kalender in beide Richtungen
- **E-Mail-Vorlagen**, optional Versand über Gmail mit PDF-Anhang
- **Content-Planer** und **Social-Analyse** (Instagram-Abruf, TikTok-Import, beste Zeiten, Hashtags, Publikum)
- **KI-Assistent**, der Ihre Instagram-Daten kennt, mit eigenem Schlüssel (Groq kostenlos, Claude, ChatGPT, Gemini oder Ihr eigener Server)
- **E-Rechnung, Mahnungen, Belege, Preisrechner, Jahresübersicht**
- **Kundengalerien** über Ihre eigene Cloud und **Ausrüstungsplaner** mit KI
- **Drehplan, Moodboard, Packliste, goldene Stunde**
- **Hilfe in der App:** jeder Bereich Schritt für Schritt erklärt
- **Ihre Daten:** lokal gespeichert, tägliche Sicherungen, Export, Import, Abgleich (auch verschlüsselt), vollständiges Löschen

## Online-Version und Entwicklung

Zusätzlich gibt es eine Online-Version mit Konto (Supabase), die auch automatisch auf Instagram veröffentlicht und ein Kalender-Abo bietet. Selbst betreiben: [docs/SELBST_HOSTEN.md](docs/SELBST_HOSTEN.md). Im Repository stehen keine Zugangsdaten.

Entwickeln:
```bash
flutter pub get
flutter test
flutter run -d chrome        # ohne --dart-define läuft die App im lokalen Modus
```
Ein Release für alle Plattformen baut ein Tag `v*` (siehe `.github/workflows/release.yml`).

Vertragsvorlagen und Rechtstexte sind **Muster und keine Rechtsberatung**.

## Lizenz

[GNU AGPL-3.0](LICENSE). Wer die Software als Dienst im Netz anbietet, muss den Quellcode seiner Änderungen ebenfalls bereitstellen.
