#!/bin/bash
# Installiert oder aktualisiert Personal Dashboard auf dem Mac. Ihre Daten liegen getrennt und bleiben unberührt.
#   curl -fsSL https://raw.githubusercontent.com/laith2727/personal-dashboard/main/tools/install.sh | bash
# Wahlweise: VERSION=v0.9.0 (bestimmte Version), ZIEL=<Ordner>, OHNE_START=1
set -euo pipefail

# alles in einer Funktion: bricht der Download des Skripts ab, läuft nichts halb
installiere() {
  local app="Personal Dashboard.app"
  local quelle="https://github.com/laith2727/personal-dashboard/releases"
  local url="$quelle/latest/download/Personal-Dashboard-macOS.zip"
  [ -n "${VERSION:-}" ] && url="$quelle/download/$VERSION/Personal-Dashboard-macOS.zip"

  [ "$(uname)" = "Darwin" ] || { echo "Dieses Skript ist für den Mac. Für Windows: tools/install.ps1" >&2; return 1; }

  local ziel="${ZIEL:-/Applications}"
  if [ ! -w "$ziel" ]; then
    ziel="$HOME/Applications"
    mkdir -p "$ziel"
  fi

  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT

  echo "Lade Personal Dashboard …"
  curl -fL --proto '=https' --retry 2 --progress-bar -o "$tmp/app.zip" "$url"
  ditto -x -k "$tmp/app.zip" "$tmp/neu"
  [ -d "$tmp/neu/$app" ] || { echo "Das Archiv enthält die App nicht. Nichts wurde geändert." >&2; return 1; }

  if [ -d "$ziel/$app" ] && pgrep -f "$ziel/$app/Contents/MacOS/" >/dev/null; then
    echo "Bitte beenden Sie Personal Dashboard (cmd+Q) und starten Sie den Befehl noch einmal. Nichts wurde geändert." >&2
    return 1
  fi

  # die alte App erst entfernen, wenn die neue an ihrem Platz liegt
  [ -d "$ziel/$app" ] && mv "$ziel/$app" "$tmp/alt.app"
  if ! ditto "$tmp/neu/$app" "$ziel/$app"; then
    rm -rf "${ziel:?}/$app"
    [ -d "$tmp/alt.app" ] && mv "$tmp/alt.app" "$ziel/$app"
    echo "Kopieren fehlgeschlagen. Die bisherige App wurde wiederhergestellt." >&2
    return 1
  fi

  local version
  version="$(defaults read "$ziel/$app/Contents/Info" CFBundleShortVersionString 2>/dev/null || echo '?')"
  echo "Installiert: Version $version in $ziel"
  [ -n "${OHNE_START:-}" ] || open "$ziel/$app"
}

installiere
