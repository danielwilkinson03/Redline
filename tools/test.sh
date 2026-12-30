#!/usr/bin/env bash
# Runs the automated tests. No display needed.
#   tools/test.sh            every test
#   tools/test.sh race       only test files whose path contains "race"
set -euo pipefail
cd "$(dirname "$0")/.."

# Builds Godot's cache, so new class names and assets are found.
tools/godot.sh --headless --import --quiet >/tmp/redline-import.log 2>&1 || {
  cat /tmp/redline-import.log
  exit 1
}
exec timeout 600 tools/godot.sh --headless --script res://tests/support/run_tests.gd -- "$@"
