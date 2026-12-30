#!/usr/bin/env bash
# Runs the project's pinned version of Godot, downloading it on first use.
#   tools/godot.sh <godot arguments>
#   tools/godot.sh --redline-version     prints the pinned version
set -euo pipefail

VERSION="4.7.2-stable"
SHA512="9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65"

if [ "${1:-}" = "--redline-version" ]; then
  echo "$VERSION"
  exit 0
fi

name="Godot_v${VERSION}_linux.x86_64"
dir="${REDLINE_CACHE:-$HOME/.cache/redline}/godot-$VERSION"
if [ ! -x "$dir/$name" ]; then
  mkdir -p "$dir"
  tmp="$(mktemp -d "$dir/download.XXXXXX")"
  trap 'rm -rf "$tmp"' EXIT
  curl -fsSL --retry 4 -o "$tmp/godot.zip" \
    "https://github.com/godotengine/godot/releases/download/$VERSION/$name.zip"
  echo "$SHA512  $tmp/godot.zip" | sha512sum --check --quiet
  unzip -q "$tmp/godot.zip" -d "$tmp"
  mv "$tmp/$name" "$dir/$name"
  rm -rf "$tmp"
  trap - EXIT
fi
exec "$dir/$name" "$@"
