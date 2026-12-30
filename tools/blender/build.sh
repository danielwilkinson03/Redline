#!/usr/bin/env bash
# Rebuilds the 3D models in assets/models from the scripts in this folder.
#   tools/blender/build.sh                     everything
#   tools/blender/build.sh car                 one script: car, pit, scenery or textures
#   tools/blender/build.sh track cinder_quay   one or more tracks, from data/tracks
# Needs Python 3.13. Downloads Blender's Python module (about 430 MB) on first use.
set -euo pipefail
cd "$(dirname "$0")"

VERSION="5.3.1"
env="${REDLINE_CACHE:-$HOME/.cache/redline}/blender-$VERSION"
if [ ! -x "$env/bin/python" ] || ! "$env/bin/python" -c "import bpy" 2>/dev/null; then
  python3.13 -m venv "$env"
  "$env/bin/pip" install --quiet "bpy==$VERSION"
fi

run() { PYTHONDONTWRITEBYTECODE=1 "$env/bin/python" "$@"; }
if [ $# -eq 0 ]; then
  for part in textures car pit scenery; do run "build_$part.py"; done
  # Every track that already has a model
  for model in ../../assets/models/tracks/*.glb; do run build_track.py "$(basename "$model" .glb)"; done
else
  part="$1"; shift
  run "build_$part.py" "$@"
fi
