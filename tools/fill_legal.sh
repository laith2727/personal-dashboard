#!/usr/bin/env bash
# Ersetzt die Betreiber-Platzhalter in den statischen Rechtsseiten von build/web.
# Aufruf: BETREIBER_NAME=… BETREIBER_ANSCHRIFT=… BETREIBER_EMAIL=… tools/fill_legal.sh
set -euo pipefail
cd "$(dirname "$0")/../build/web"
for f in impressum.html datenschutz.html nutzungsbedingungen.html; do
  python3 - "$f" <<'PY'
import os, sys, html
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
for k in ("BETREIBER_NAME", "BETREIBER_ANSCHRIFT", "BETREIBER_EMAIL"):
    s = s.replace("{{" + k + "}}", html.escape(os.environ.get(k, "[" + k + "]")))
open(p, "w", encoding="utf-8").write(s)
PY
done
