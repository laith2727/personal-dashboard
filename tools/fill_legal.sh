#!/usr/bin/env bash
# Ersetzt Platzhalter in den statischen Seiten von build/web (Betreiberdaten, Supabase-Adresse).
# Aufruf: BETREIBER_NAME=… BETREIBER_ANSCHRIFT=… BETREIBER_EMAIL=… SUPABASE_URL=… tools/fill_legal.sh
set -euo pipefail
cd "$(dirname "$0")/../build/web"
for f in impressum.html datenschutz.html nutzungsbedingungen.html oauth/google.html; do
  python3 - "$f" <<'PY'
import os, sys, html
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
for k in ("BETREIBER_NAME", "BETREIBER_ANSCHRIFT", "BETREIBER_EMAIL", "SUPABASE_URL"):
    s = s.replace("{{" + k + "}}", html.escape(os.environ.get(k, "[" + k + "]")))
open(p, "w", encoding="utf-8").write(s)
PY
done
