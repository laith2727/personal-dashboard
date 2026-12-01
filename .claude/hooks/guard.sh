#!/usr/bin/env bash
# Blockiert gefährliche Befehle und Schreibzugriffe auf Secret-Dateien.
in=$(cat)
tool=$(echo "$in" | jq -r '.tool_name')
if [ "$tool" = "Bash" ]; then
  cmd=$(echo "$in" | jq -r '.tool_input.command // empty')
  if echo "$cmd" | grep -Eq 'supabase[[:space:]]+config[[:space:]]+push'; then
    echo "Blockiert: 'supabase config push' überschreibt die Auth-Konfiguration." >&2; exit 2
  fi
  if echo "$cmd" | grep -Eq 'git[[:space:]]+push.*(--force|[[:space:]]-f([[:space:]]|$))'; then
    echo "Blockiert: kein Force-Push." >&2; exit 2
  fi
else
  f=$(echo "$in" | jq -r '.tool_input.file_path // empty')
  case "$(basename "$f")" in .env|.env.*) echo "Blockiert: .env-Dateien enthalten Secrets." >&2; exit 2 ;; esac
fi
exit 0
