#!/usr/bin/env bash
# Photographs every scene in tests/screens at Pixel 9 Pro size, into shots/.
#   tools/shots.sh           every scene
#   tools/shots.sh garage    only scenes whose name contains "garage"
# Needs xvfb and a Vulkan driver: sudo apt-get install -y xvfb mesa-vulkan-drivers
set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v xvfb-run >/dev/null; then
  echo "Missing xvfb. See the top of tools/shots.sh."
  exit 1
fi
if ! ls /usr/share/vulkan/icd.d/lvp_icd*.json >/dev/null 2>&1; then
  echo "Missing the software Vulkan driver. See the top of tools/shots.sh."
  exit 1
fi

rm -rf shots
mkdir -p shots
touch shots/.gdignore
tools/godot.sh --headless --import --quiet >/tmp/redline-import.log 2>&1 || {
  cat /tmp/redline-import.log
  exit 1
}
exec timeout 600 xvfb-run -a -s "-screen 0 1280x2856x24" \
  tools/godot.sh --audio-driver Dummy --resolution 1280x2856 --script res://tests/support/take_shots.gd -- "$@"
