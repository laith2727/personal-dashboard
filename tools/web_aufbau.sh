#!/usr/bin/env bash
# Setzt die Webseite zusammen: Startseite und Download-Seite aus site/ nach oben, die App (gebaut mit --base-href /app/) nach /app/.
# Rechtliche Seiten, Google-Rückweg und Symbole bleiben zusätzlich unter der Startadresse.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
mv build/web "$tmp/app"
mkdir -p build/web/schrift
mv "$tmp/app" build/web/app
rmdir "$tmp"
for f in impressum.html datenschutz.html nutzungsbedingungen.html oauth icons favicon.png sw.js manifest.json; do cp -R "build/web/app/$f" build/web/; done
cp build/web/app/google*.html build/web/
cp site/seite.css site/index.html site/download.html site/galerie.html site/kunde.html build/web/
# kurze Galerielinks heißen /g.html#…
cp site/galerie.html build/web/g.html
# die Kundenseiten sprechen mit dem Server dieser Instanz; seine Adresse steht nicht im Code
server="${KONTO_URL:-$(grep -ohE 'https://[a-z0-9]{20}\.supabase\.co' build/web/app/main.dart.js | head -1 || true)}"
for f in build/web/kunde.html build/web/galerie.html build/web/g.html; do sed "s|{{SUPABASE}}|$server|g" "$f" > "$f.neu" && mv "$f.neu" "$f"; done
cp assets/google_fonts/InstrumentSans-Regular.ttf build/web/schrift/regular.ttf
cp assets/google_fonts/InstrumentSans-Medium.ttf build/web/schrift/medium.ttf
version="$(sed -n 's/^version: *\([0-9.]*\).*/\1/p' pubspec.yaml)"
for f in build/web/index.html build/web/download.html; do sed "s/{{VERSION}}/$version/g" "$f" > "$f.neu" && mv "$f.neu" "$f"; done
