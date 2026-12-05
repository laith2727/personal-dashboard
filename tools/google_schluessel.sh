#!/usr/bin/env bash
# Prüft den Schlüssel des Google-Clients „Desktop-App“ bei Google und legt ihn erst dann als GitHub-Secret ab.
# Der Schlüssel wird verdeckt eingegeben, nicht angezeigt und nicht gespeichert.
set -euo pipefail
cd "$(dirname "$0")/.."
id="$(gh variable get GOOGLE_ID)"
echo "Client: $id"
read -rsp "Schlüssel dieses Clients einfügen und Return drücken: " schluessel
echo
schluessel="$(printf %s "$schluessel" | tr -d '[:space:]')"
[ -n "$schluessel" ] || { echo "Nichts eingegeben."; exit 1; }
# mit erfundenem Code: „invalid_grant“ heißt, ID und Schlüssel passen zusammen
antwort="$(curl -s -m 30 https://oauth2.googleapis.com/token \
  --data-urlencode "client_id=$id" --data-urlencode "client_secret@"<(printf %s "$schluessel") \
  -d grant_type=authorization_code -d code=pruefung --data-urlencode redirect_uri=http://127.0.0.1:53682)"
case "$antwort" in
  *invalid_grant*) printf %s "$schluessel" | gh secret set GOOGLE_GEHEIMNIS; echo "Der Schlüssel passt und ist gespeichert." ;;
  *invalid_client*) echo "Dieser Schlüssel gehört nicht zu diesem Client oder ist deaktiviert. Es wurde nichts geändert."; exit 1 ;;
  *) echo "Unerwartete Antwort von Google, nichts geändert: $antwort"; exit 1 ;;
esac
