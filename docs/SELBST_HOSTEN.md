# Selbst hosten

Personal Dashboard steht unter der AGPL-3.0. Sie dürfen es auf eigenen Konten betreiben und ändern. Im Repository stehen **keine Zugangsdaten und keine Daten des Betreibers**; jede Installation nutzt ihr eigenes Supabase-Projekt und eigene Zugänge. Der Betreiber hat keinen Zugriff auf Ihre Installation und umgekehrt.

## Was öffentlich sein darf
- Die Supabase-Projektadresse und der **anon-Schlüssel** stecken im ausgelieferten Web-Code. Das ist so vorgesehen. Geschützt sind die Daten durch Row Level Security (jede Tabelle erlaubt nur `user_id = auth.uid()`).
- Die Instagram-App-ID und die Google-Client-ID tauchen in den Anmelde-Links auf und sind öffentlich.

## Was geheim bleiben muss
Service-Role-Schlüssel, `IG_APP_SECRET`, `GOOGLE_CLIENT_SECRET`, `GROQ_API_KEY`. Sie liegen nur als Secrets in Supabase (siehe `supabase/functions/.env.example`), nie im Code.

## Schritte
1. **Supabase-Projekt** anlegen (kostenlos) und mit der CLI verknüpfen: `supabase link --project-ref <ref>`.
2. **Datenbank:** `supabase db push` führt `supabase/migrations/*.sql` aus. Danach in der Tabelle `app_geheim` die Adresse der Funktionen eintragen, damit der Zeitplan sie findet: `update app_geheim set wert = 'https://<ref>.supabase.co/functions/v1' where name = 'functions_url';`
3. **Edge Functions** deployen: `supabase functions deploy api|gmail|account|social|melden|kunde --no-verify-jwt --use-api`.
4. **Secrets** setzen (siehe oben). `WEB_APP_URL` ist die Adresse Ihrer Web-App.
5. **Meta-App** (für Instagram): Produkt „Instagram API mit Instagram-Anmeldung“, Weiterleitungs-URL auf die Funktion `api`, Berechtigungen `instagram_business_basic`, `instagram_business_manage_insights`, `instagram_business_content_publish`. Ohne App-Prüfung funktioniert es nur für Konten mit Rolle in der App.
6. **Google-Cloud-Projekt** (für Kalender und Gmail): OAuth-Client „Webanwendung“, Weiterleitung auf `<Ihre-Domain>/oauth/google.html`. Für fremde Nutzer ist die Google-Prüfung nötig (`docs/GOOGLE_VERIFICATION.md`).
7. **Web-App bauen** und veröffentlichen: GitHub Actions (`.github/workflows/pages.yml`) mit den Repository-Variablen `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `BETREIBER_NAME`, `BETREIBER_ANSCHRIFT`, `BETREIBER_EMAIL`; oder lokal `flutter build web --dart-define=…` und `tools/fill_legal.sh`.
8. **E-Mail-Versand:** Der Standard-Versand von Supabase erlaubt nur wenige E-Mails pro Stunde. Für Registrierungen und Passwort-Zurücksetzen tragen Sie in Supabase unter Authentication, SMTP Settings einen eigenen Dienst ein. Stellen Sie außerdem unter Authentication, URL Configuration Ihre Domain als Site URL und Weiterleitung ein.

## Rechtliches (keine Rechtsberatung)
- **AGPL:** Wer eine geänderte Version als Dienst anbietet, muss den geänderten Quellcode den Nutzern zugänglich machen.
- **Impressum und Datenschutz:** Die mitgelieferten Seiten zeigen die Angaben, die Sie beim Bauen übergeben. Verantwortlich für Ihre Installation sind Sie.
- **Daten Dritter:** Nutzer speichern Kundendaten. Als Betreiber verarbeiten Sie diese Daten im Auftrag; prüfen Sie Auftragsverarbeitung und Datenschutz für Ihr Land.
