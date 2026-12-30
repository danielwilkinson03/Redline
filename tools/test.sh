#!/usr/bin/env bash
# Runs the automated tests. No display needed.
#   tools/test.sh            every test
#   tools/test.sh race       only test files whose path contains "race"
set -euo pipefail
cd "$(dirname "$0")/.."

python3 tools/world/build_tracks.py --check
tools/import.sh
log="$(mktemp)"
trap 'rm -f "$log"' EXIT
timeout 600 tools/godot.sh --headless --script res://tests/support/run_tests.gd -- "$@" 2>&1 | tee "$log"
# Godot can also exit early without an error, so only a finished run counts.
if ! grep -qE "^[0-9]+ passed, 0 failed$" "$log"; then
  echo "The tests did not finish cleanly."
  exit 1
fi
