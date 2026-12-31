#!/usr/bin/env bash
# Plays the real game a step at a time, touching the screen where its buttons are.
#   tools/play.sh start [seed]        opens the game in the background; the same seed gives the same career
#   tools/play.sh "tap New career" see "shot /tmp/new.png"        does each step, then prints what happened
#   tools/play.sh quit                saves and closes
# Steps:
#   see             everything readable on screen, with buttons in [brackets]
#   tap NAME        touches the last button whose spoken name starts this way ("tap 1:NAME" the first)
#   back            Android's back button
#   type WORDS      types into the box on screen, replacing what is there
#   scroll PIXELS   moves the page
#   shot FILE       saves a picture, at an absolute path
#   wait SECONDS    lets time pass
#   run SECONDS     runs the race or qualifying on quickly. "run call" stops at the next question, "run end" at the finish
#   week COUNT      lets weeks pass, settling races from the ratings
#   reopen          as if Android had ended the game and it was opened again
#   eval CODE       the value of an expression using app, game, career or team
# Each PLAY=name is a separate game with its own saved career. Needs the same as tools/shots.sh.
set -euo pipefail
cd "$(dirname "$0")/.."

name="${PLAY:-main}"
folder="${TMPDIR:-/tmp}/redline-play/$name"
mkdir -p "$folder"
if [ $# -eq 0 ]; then
  sed -n '2,/^set/p' "$0" | grep '^#'
  exit 1
fi

running() { [ -s "$folder/pid" ] && kill -0 "$(cat "$folder/pid")" 2>/dev/null; }

if [ "$1" = start ]; then
  if running; then
    echo "Already open. Close it first with: tools/play.sh quit"
    exit 1
  fi
  tools/import.sh
  : >"$folder/in"
  : >"$folder/out"
  PLAY_IN="$folder/in" PLAY_OUT="$folder/out" PLAY_NAME="$name" PLAY_SEED="${2:-}" \
    nohup xvfb-run -a -s "-screen 0 1280x2856x24" tools/godot.sh --audio-driver Dummy --resolution 1280x2856 \
    --script res://tools/play/play.gd >"$folder/log" 2>&1 </dev/null &
  echo $! >"$folder/pid"
  until grep -q '^ready$' "$folder/out"; do
    running || { cat "$folder/log"; echo "The game did not open."; exit 1; }
    sleep 0.2
  done
  echo "ready"
  exit
fi

running || { echo "Not open. Start it with: tools/play.sh start"; exit 1; }
for step in "$@"; do
  if [[ -z "$step" || "$step" == *$'\n'* ]]; then
    echo "Each step must be one line, and not empty."
    exit 1
  fi
done
shown="$(wc -l <"$folder/out")"
printf '%s\n' "$@" >>"$folder/in"
last="$(wc -l <"$folder/in")"
until grep -q "^done $last\$" "$folder/out"; do
  running || { echo "(the game closed)"; break; }
  sleep 0.1
done
tail -n "+$((shown + 1))" "$folder/out" | grep -v '^done ' || true
