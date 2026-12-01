#!/usr/bin/env bash
# Am Ende einer Antwort: flutter analyze; bei Fehlern oder Warnungen geht die Antwort zurück an Claude.
in=$(cat)
[ "$(echo "$in" | jq -r '.stop_hook_active // false')" = "true" ] && exit 0
cd "$CLAUDE_PROJECT_DIR" || exit 0
# Nur prüfen, wenn Dart-Dateien geändert sind
git status --porcelain 2>/dev/null | grep -q '\.dart$' || exit 0
out=$(flutter analyze 2>&1 | grep -E "^\s*(error|warning) •")
if [ -n "$out" ]; then
  echo "flutter analyze meldet Probleme:" >&2
  echo "$out" >&2
  exit 2
fi
exit 0
