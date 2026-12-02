#!/usr/bin/env bash
# Einmalig vom Besitzer des Repos auszuführen: legt den Signierschlüssel der Android-App an
# und hinterlegt ihn als GitHub-Secret. Den Ordner danach sicher aufbewahren: ohne den Schlüssel
# lassen sich keine Updates mehr über eine installierte App einspielen.
set -euo pipefail
D="$HOME/personal-dashboard-signierschluessel"
[ -e "$D/release.p12" ] && { echo "Es gibt schon einen Schlüssel in $D"; exit 1; }
umask 077
mkdir -p "$D"
openssl rand -hex 24 | tr -d '\n' > "$D/passwort.txt"
openssl req -x509 -newkey rsa:3072 -sha256 -days 10000 -nodes -subj "/CN=Personal Dashboard" \
  -keyout "$D/key.pem" -out "$D/cert.pem" 2>/dev/null
openssl pkcs12 -export -inkey "$D/key.pem" -in "$D/cert.pem" -name dashboard -out "$D/release.p12" -passout "file:$D/passwort.txt"
rm "$D/key.pem"
base64 -i "$D/release.p12" | gh secret set ANDROID_KEYSTORE_BASE64
gh secret set ANDROID_KEYSTORE_PASSWORD < "$D/passwort.txt"
echo "Fertig. Bewahren Sie den Ordner $D sicher auf."
