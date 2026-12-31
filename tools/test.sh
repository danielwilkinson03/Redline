#!/usr/bin/env bash
# Runs the automated tests. No display needed.
#   tools/test.sh            every test
#   tools/test.sh race       only test files whose path contains "race"
# The tests are shared out between several copies of the game that run at once.
set -euo pipefail
cd "$(dirname "$0")/.."

parts=4
python3 tools/world/build_tracks.py --check
tools/import.sh
work="$(mktemp -d)"
running=()
# Ctrl-C doesn't reach the copies by itself.
trap 'kill "${running[@]}" 2>/dev/null || true; rm -rf "$work"' EXIT
for part in $(seq $parts); do
  # Each copy gets its own folder for saved games and settings, so none disturbs another.
  PART="$part/$parts" XDG_DATA_HOME="$work/data-$part" timeout 600 tools/godot.sh --headless \
    --script res://tests/support/run_tests.gd -- "$@" >"$work/$part.log" 2>&1 &
  running+=($!)
done
ok=1
for part in $(seq $parts); do
  wait "${running[part - 1]}" || ok=0
  cat "$work/$part.log"
  # Godot can also exit early without an error, so only a finished run counts.
  grep -qE "^[0-9]+ passed, 0 failed$" "$work/$part.log" || ok=0
done
passed="$(cat "$work"/*.log | sed -nE 's/^([0-9]+) passed, [0-9]+ failed$/\1/p' | awk "{ sum += \$1 } END { print sum + 0 }")"
if [ "$ok" = 0 ] || [ "$passed" = 0 ]; then
  echo "The tests did not finish cleanly."
  exit 1
fi
echo "All parts together: $passed passed, 0 failed"
