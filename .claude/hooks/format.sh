#!/usr/bin/env bash
# Formatiert geänderte Dart-Dateien.
f=$(jq -r '.tool_input.file_path // empty')
case "$f" in *.dart) dart format "$f" >/dev/null 2>&1 ;; esac
exit 0
