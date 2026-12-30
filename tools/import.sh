#!/usr/bin/env bash
# Builds Godot's cache, so new class names and assets are found. Fails if an asset is damaged.
# The other tools run this for you.
set -euo pipefail
cd "$(dirname "$0")/.."

log="$(mktemp)"
trap 'rm -f "$log"' EXIT
if ! timeout 600 tools/godot.sh --headless --import --quiet >"$log" 2>&1 || grep -q "Error importing" "$log"; then
  cat "$log"
  echo "Importing the project's files failed."
  exit 1
fi
# Godot reports a damaged asset only once, then marks its .import file.
if damaged="$(grep -rl --include=*.import --exclude-dir=.godot '^valid=false' .)"; then
  echo "These assets are damaged:"
  echo "$damaged"
  exit 1
fi
