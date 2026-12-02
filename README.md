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

Installation und Abgleich: [docs/LOKAL.md](docs/LOKAL.md). Daneben gibt es die Online-Version mit Supabase zum Selbst-Hosten: [docs/SELBST_HOSTEN.md](docs/SELBST_HOSTEN.md).

*English: a free, open-source all-in-one dashboard for photographers and videographers (Flutter + Supabase). Self-hostable. AGPL-3.0.*

## Funktionen

- **Projekte:** Kanban-Pipeline, Projekt-Details mit Budget, Deadline, Checkliste und Lieferlink, manueller Shotlist-Editor (am Set auf dem Handy nutzbar)
- **Kunden** (CRM), **Locations**, **Equipment**, **Zeiterfassung**
- **Angebote und Rechnungen** mit PDF-Export, Kleinunternehmer-Regelung und automatischer Nummerierung
- **Verträge und Releases:** Foto-/Video-Auftrag, Model- und Property-Release mit digitaler Unterschrift und PDF
- **Finanzen:** Einnahmen und Ausgaben, Monatsübersicht
- **Kalender:** Aufgaben und Termine, CSV-Import/-Export, Kalender-Abo (ICS) für Google, Apple und Outlook, optional zweiseitiger Google-Sync
- **E-Mail:** Vorlagen in förmlicher Anrede, optional Versand über Gmail mit PDF-Anhang
- **Instagram-Kennzahlen** (optional) und **KI-Assistent** mit Chat-Verlauf
- **Datenschutz:** Konto löschen und Datenexport in der App, Row Level Security für jeden Nutzer

## Selbst betreiben

Voraussetzungen: [Flutter](https://flutter.dev), [Supabase CLI](https://supabase.com/docs/guides/cli), ein kostenloses Supabase-Projekt.

> **Eigene Installation:** Ausführliche Anleitung in [docs/SELBST_HOSTEN.md](docs/SELBST_HOSTEN.md). Im Repository stehen keine Zugangsdaten.

1. **Datenbank:** `supabase link --project-ref <ref>` und `supabase db push`, oder den Inhalt von `supabase/migrations/0001_init.sql` im SQL-Editor ausführen.
2. **Edge Functions:**
   ```bash
   supabase functions deploy api --no-verify-jwt
   supabase functions deploy gmail --no-verify-jwt
   supabase functions deploy account --no-verify-jwt
   ```
3. **Secrets** (`supabase secrets set NAME=…`):

   | Name | Zweck |
   |---|---|
   | `WEB_APP_URL` | öffentliche URL deiner App (für Weiterleitungen) |
   | `GROQ_API_KEY` | KI-Assistent (kostenloser Key von console.groq.com), optional `GROQ_MODEL` |
   | `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET` | optional: Google-Kalender-Sync und Gmail-Versand |
   | `IG_APP_ID`, `IG_APP_SECRET` | optional: Instagram-Kennzahlen (Meta-App mit „Instagram API mit Instagram-Login“) |

   Die Weiterleitungs-URI für Google und Instagram ist `https://<ref>.supabase.co/functions/v1/api`.
4. **Auth** (Supabase-Dashboard): Site URL und Redirect URL auf deine App-URL setzen, „Confirm email“ und „Leaked password protection“ aktivieren und für viele Nutzer einen eigenen SMTP-Dienst eintragen.
5. **Betreiberdaten:** Impressum und Datenschutz zeigen die Angaben, die du beim Bauen übergibst (`--dart-define=BETREIBER_NAME=…`, `BETREIBER_ANSCHRIFT`, `BETREIBER_EMAIL`, siehe `lib/config/betreiber.dart`). Ohne Angaben zeigen die Rechtsseiten eine Warnung.
6. **Bauen und hosten:**
   ```bash
   flutter build web --release \
     --dart-define=SUPABASE_URL=https://<ref>.supabase.co \
     --dart-define=SUPABASE_ANON_KEY=<publishable key>
   ```
   Der Ordner `build/web` lässt sich bei jedem Static-Hosting veröffentlichen (Cloudflare Pages, GitHub Pages, Netlify). Die App nutzt Hash-Routing und braucht keine Rewrite-Regeln. Für Android: `flutter build apk` mit denselben `--dart-define`-Werten.

## Hinweise für den öffentlichen Betrieb

- **Google-Zugang für fremde Nutzer** braucht eine verifizierte OAuth-App (eigene Domain, Datenschutzerklärung, Prüfung durch Google). Im Testmodus sind nur eingetragene Testnutzer möglich. Es werden nur die Rechte `calendar.events` und `gmail.send` angefordert (kein Lesezugriff auf Mails), damit keine kostenpflichtige Sicherheitsprüfung nötig ist.
- **Instagram** funktioniert für fremde Nutzer erst nach der Meta-App-Prüfung.
- Der KI-Assistent teilt sich einen API-Key; Tageslimits pro Nutzer stehen in der Tabelle `plan_limits`.
- Vertragsvorlagen und Rechtstexte sind **Muster und keine Rechtsberatung**.

## Lizenz

[GNU AGPL-3.0](LICENSE). Wer die Software als Dienst im Netz anbietet, muss den Quellcode seiner Änderungen ebenfalls bereitstellen.
