# Google-OAuth-Verifizierung (Kalender und Gmail-Versand)

Die App fordert nur diese Rechte an: `calendar.events` (vertraulich), `gmail.send` (vertraulich), `openid`, `email`.
Es gibt keinen Lesezugriff auf E-Mails (`gmail.readonly` wird bewusst nicht angefordert).

## Begründung für das Google-Formular (ein Feld für beide Bereiche, maximal 1000 Zeichen)

> Personal Dashboard is a free open-source web app for photographers and videographers (https://github.com/laith2727/personal-dashboard). calendar.events: users optionally connect their primary Google Calendar so shoots, meetings and deadlines stay in sync both ways. Events created in the app are pushed to Google Calendar; events from the primary calendar are shown in the app and can be updated or deleted there. A read-only scope is not enough because the app creates and edits events. gmail.send: users send business e-mails (quotes, invoices, contracts as PDF) to their own customers from the app. A message is sent only after the user reviews it and clicks send. The app never reads, lists or deletes e-mails, so only the narrow send scope is requested. Users can disconnect at any time in the app (the token is revoked). Data is used only for these features and is never shared, sold, used for ads or AI training.

## Ausführliche Begründungen je Bereich (für Rückfragen von Google)

**https://www.googleapis.com/auth/calendar.events**

> Personal Dashboard is a free, open-source web app for photographers and videographers. Users can optionally connect their Google Calendar to keep shoots, meetings and deadlines in sync between the app and their primary Google calendar. The app creates, updates, reads and deletes calendar events: events created in the app are pushed to Google Calendar, and events from the user's primary calendar are shown in the app's calendar view. The user starts the connection and can disconnect at any time in the app, which also revokes the token. Calendar data is used only for this synchronisation; it is not shared, sold, used for advertising or to train AI models.

**https://www.googleapis.com/auth/gmail.send**

> Users can send business e-mails (quotes, invoices, contracts as PDF attachment, delivery links for photos or videos) to their own customers directly from the app through their Gmail account. A message is only sent when the user composes it, reviews recipient, subject, text and attachment, and explicitly clicks "Über Gmail senden". The app never reads, lists or deletes any e-mails; the narrow gmail.send scope is used so that no access to the mailbox content is possible.

**openid / email**

> Used only to show the connected Google account's e-mail address in the app, so the user can see which account is connected.

## Zusätzliche Informationen

> Source code: https://github.com/laith2727/personal-dashboard (AGPL-3.0). Privacy policy: https://personaldashboard.duckdns.org/datenschutz.html. The Google connection is optional; the app is fully usable without it. Tokens are stored server-side only and are never readable by the browser.

## Drehbuch für das Demovideo (ca. 3 bis 4 Minuten, Englisch gesprochen oder mit Untertiteln)

Das Video muss auf YouTube als „nicht gelistet“ hochgeladen werden. Aufnahme am Mac mit QuickTime (Ablage → Neue Bildschirmaufnahme), Browser in Englisch oder mit Untertiteln.

1. **Startseite:** `https://personaldashboard.duckdns.org` zeigen, die Adresszeile deutlich im Bild. Registrieren oder anmelden.
2. **Kalender öffnen**, oben auf das Wolken-Symbol klicken, „Mit Google verbinden“.
3. **Google-Einwilligungsseite komplett zeigen:** Adresszeile mit `accounts.google.com`, `client_id` sichtbar lassen, App-Name „Personal Dashboard“ und die angeforderten Rechte (Kalender, E-Mails senden). Auf „Erweitert → Weiter zu Personal Dashboard“ und „Zulassen“ klicken.
4. **Zurück in der App:** Oben „Verbunden: <E-Mail>“. Einen Termin in der App anlegen, auf „Jetzt synchronisieren“ klicken, dann **Google Kalender** im Browser öffnen und den Termin dort zeigen. Danach einen Termin in Google Kalender ändern, in der App synchronisieren und die Änderung zeigen.
5. **E-Mail-Versand:** In der App „E-Mail-Vorlagen“ öffnen, Kunden und Vorlage wählen, eine Rechnung als PDF anhängen, auf „Über Gmail senden“ klicken. Danach im Gmail-Konto den Ordner „Gesendet“ öffnen und die Mail mit Anhang zeigen.
6. **Trennen:** In der App im Kalender-Menü „Trennen“ wählen und zeigen, dass die Verbindung weg ist. (Optional: unter myaccount.google.com/permissions zeigen, dass der Zugriff entfernt wurde.)
7. Am Ende kurz sagen: „The app only uses the calendar and send-mail permissions, and never reads e-mails.“

## Nach dem Video

Im Google-Projekt (Google Auth Platform → Überprüfungscenter → „Vorbereitung auf die Überprüfung“) den YouTube-Link bei „Videolink“ eintragen, die Begründungen oben einfügen und bestätigen. Die Prüfung dauert in der Regel einige Tage bis Wochen. Bis dahin können sich bis zu 100 Nutzer mit der Warnung „nicht verifiziert“ verbinden.
