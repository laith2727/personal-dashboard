# Personal Dashboard

Kostenloses Open-Source-Dashboard (AGPL-3.0) für Foto- und Videografen. Flutter (Mac, Windows, Android, Web). Es ist ein öffentliches Produkt: Jeder darf sich registrieren, also immer für fremde Nutzer bauen, nie nur für den Betreiber.

## Befehle
- `flutter analyze` (keine Fehler oder Warnungen; Hinweise zu `material.dart` und `withOpacity` sind bekannt)
- `flutter test`
- `./deploy.local.sh` baut und veröffentlicht auf Cloudflare (lokal, nicht im Repo). Ein Push auf `main` deployt zusätzlich über GitHub Pages (`personaldashboard.duckdns.org`).
- Edge Function deployen: `supabase functions deploy <name> --no-verify-jwt --use-api --yes` (Projekt vorher mit `supabase link` verknüpfen oder `--project-ref` angeben; Funktionen: api, gmail, account, social, melden, kunde)
- Der Browser cached die Web-Dateien 10 Minuten; zum Prüfen `main.dart.js` mit `cache: 'reload'` neu laden.

## Regeln
- Alle Texte für Nutzer in der Sie-Form, deutsch, ohne Ausrufezeichen.
- Alles, was angelegt wird, muss bearbeitbar und löschbar sein (Löschen mit `confirmDelete`).
- Datumsformate nur mit Locale `'de_DE'`; initialisiert ist nur diese.
- Neue Tabellen: RLS mit `user_id = auth.uid()`, Datei in `supabase/migrations/` (fortlaufend nummeriert), Tabelle in `supabase/functions/account/index.ts` (Export) aufnehmen. Live-Änderungen per MCP immer auch als Migrationsdatei ins Repo.
- Supabase-Abfragen liefern höchstens 1000 Zeilen; bei großen Tabellen seitenweise laden.
- Niemals `supabase config push` ausführen (überschreibt die Auth-Konfiguration).
- Secrets nur über `supabase secrets set --env-file` aus einer temporären Datei, danach löschen; nie in Ausgaben oder Commits.
- Design: graphitfarbene Flächen, Bernstein (`0xFFE8A33D`) als einziger Akzent, Gewichte 400 und 500, Abstände auf dem 4er-Raster. Farben kommen aus dem Theme in `lib/main.dart`.

## Links für Kunden
Tabelle `kundenlinks` (Kontaktformular `kontakt`, Unterschrift `rechnung`, kurzer Galerielink `galerie`), öffentlich nur über die Funktion `kunde`; Seiten `site/kunde.html` und `site/galerie.html` (auch als `g.html`), die Server-Adresse setzt `tools/web_aufbau.sh` ein. Die App holt Antworten mit `lib/services/kundenlink.dart` ab. Braucht ein Konto. Verträge und Stundennachweise (`lib/services/nachweis.dart`, Extra `nachweis`) nutzen ebenfalls die Art `rechnung`, unterschieden am `bezug` (`vertrag:<id>`, `nachweis:<id>`).

## Automatisch veröffentlichen
Content-Planer lädt Medien in den Speicher `content-medien` (öffentlich, Pfad `<user_id>/<zeit>.<ext>`). Ein pg_cron-Job ruft alle 5 Minuten `social` mit `publish_due` auf (Geheimnis in Tabelle `app_geheim`, nur Service-Schlüssel). Status wird nur vom Server gesetzt (`publish_status`); ein Trigger setzt ihn beim Ändern von Schalter, Termin oder Datei zurück. Nach dem Veröffentlichen wird die Datei gelöscht. Braucht die Instagram-Berechtigung `instagram_business_content_publish` (Konten müssen sich neu verbinden).

## Zwei Betriebsarten
- **Online** (Web auf `/app/`; `/` ist die Startseite aus `site/`): Supabase, Anmeldung. Build mit `--dart-define=SUPABASE_URL=…`.
- **Lokal** (Mac, Windows, Android, Web unter `/lokal/`): ohne `SUPABASE_URL` (`Betrieb.lokal`). Datenbank ist `lib/services/local_db.dart` hinter denselben Methoden in `supabase_service.dart`. Jede neue Datenbank-Funktion in `test/lokaler_dienst_test.dart` aufnehmen; Supabase-Serverstandards (Spaltenvorgaben, Trigger) gibt es lokal nicht.
- Abgleich zwischen Geräten: `abgleich.dart` (Ordner, WebDAV, verschlüsselt).
- Version an zwei Stellen anheben: `pubspec.yaml` und `Aktualisierung.version` (Test prüft das; daran hängt „Update verfügbar“).
- Release: Tag `v*` pushen baut alle Apps (`.github/workflows/release.yml`). Android braucht die Signier-Secrets (`tools/android_schluessel.sh`).
- App-Symbol: `python3 tools/app_symbol.py`.

## Aufbau
- `lib/main.dart`: Theme und Routen (`onGenerateRoute`); Kacheln des Dashboards in `lib/views/dashboard.dart`
- `lib/services/supabase_service.dart` (Datenbank), `edge_api.dart` (Edge Functions)
- `lib/views/tools/`: eine Ansicht je Werkzeug; `lib/models/`: Datenmodelle
- `lib/views/hilfe/hilfe_inhalt.dart`: Anleitung in der App; bei neuen Funktionen oder geänderten Beschriftungen mitpflegen
- Kleine Dinge ohne eigene Tabelle (Links, Ziele, Vorlagen, Serien, Belege, Bilder) liegen in `extras` (`SupabaseService.getExtras/saveExtra`)
- `lib/services/ki.dart` (KI-Anbieter mit eigenem Schlüssel), `ki_kontext.dart` (Daten, die an die KI gehen)
- `supabase/functions/`: Edge Functions (Deno), Anmeldung wird in der Funktion selbst geprüft
- `docs/`: Google-Verifizierung, Roadmap

## Offen (Stand 2026-12-01)
Demo-Video für die Google-Prüfung (`docs/GOOGLE_VERIFICATION.md`), Meta-Freigabe für fremde Instagram-Konten, Site-URL in Supabase-Auth auf die neue Domain.
