#!/usr/bin/env bash
# Builds the phone download, build/Redline.apk, and checks it.
#   android/build_apk.sh                signed with a throwaway key, to prove it builds
#   REDLINE_SIGNING_KEY=... android/build_apk.sh
#                                       signed with the real key, so it installs over the last one
# REDLINE_SIGNING_KEY is one line: the key's password, a colon, then the PKCS12 key in base64.
# Needs Java 17 or later. Downloads the Android tools on first use.
set -euo pipefail
cd "$(dirname "$0")/.."

# Checksum of the export templates for the Godot version pinned in tools/godot.sh.
TEMPLATES_SHA512="ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079"
# The real key's certificate. Not a secret: it is inside every download. A build with
# any other key could not update the game on Daniel's phone.
REAL_CERTIFICATE="aeba9c8b01b5af109c499f097c121dc1a2622263920649b89359f6e0ebd612b8"

cache="${REDLINE_CACHE:-$HOME/.cache/redline}"
version="$(tools/godot.sh --redline-version)"
work="$(mktemp -d)"
cp export_presets.cfg project.godot "$work/"
# Puts both back, since the version is written into them below.
trap 'cp "$work/export_presets.cfg" "$work/project.godot" .; rm -rf "$work"' EXIT

if [ "$(git rev-parse --is-shallow-repository)" = true ]; then
  echo "This copy of the repo is missing history, so the version number would be wrong."
  exit 1
fi

# --- Android tools ---
# Always the same version, even where another is installed: newer ones word their answers
# differently, which the checks at the end depend on.
export ANDROID_HOME="$cache/android-sdk"
tools="$ANDROID_HOME/build-tools/36.1.0"
if [ ! -d "$tools" ]; then
  site="https://dl.google.com/android/repository"
  curl -fsSL --retry 4 -o "$work/build-tools.zip" "$site/build-tools_r36.1_linux.zip"
  curl -fsSL --retry 4 -o "$work/platform-tools.zip" "$site/platform-tools_r37.0.4-linux.zip"
  echo "936a0d6bd5ae3e2118a7567dddbc95ff67ed46e9  $work/build-tools.zip" | sha1sum --check --quiet
  echo "ea47cb02c83c6194957d618fe62c3d68bccd7f38  $work/platform-tools.zip" | sha1sum --check --quiet
  mkdir -p "$ANDROID_HOME/build-tools"
  unzip -qo "$work/platform-tools.zip" -d "$ANDROID_HOME"
  unzip -q "$work/build-tools.zip" -d "$work/build-tools"
  mv "$work/build-tools/"* "$tools"
fi

# --- Godot's Android template and settings, kept apart from any personal Godot setup ---
export XDG_DATA_HOME="$cache/android-data" XDG_CONFIG_HOME="$work/config"
templates="$XDG_DATA_HOME/godot/export_templates/${version/-/.}"
if [ ! -f "$templates/android_release.apk" ]; then
  curl -fsSL --retry 4 -o "$work/templates.tpz" \
    "https://github.com/godotengine/godot/releases/download/$version/Godot_v${version}_export_templates.tpz"
  echo "$TEMPLATES_SHA512  $work/templates.tpz" | sha512sum --check --quiet
  mkdir -p "$templates"
  unzip -qoj "$work/templates.tpz" templates/android_release.apk templates/version.txt -d "$work/unpacked"
  rm "$work/templates.tpz"
  mv "$work/unpacked/"* "$templates/"
fi
java_home="$(dirname "$(dirname "$(readlink -f "$(command -v javac)")")")"
mkdir -p "$XDG_CONFIG_HOME/godot"
cat > "$XDG_CONFIG_HOME/godot/editor_settings-$(cut -d. -f1,2 <<<"$version").tres" <<SETTINGS
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$java_home"
export/android/android_sdk_path = "$ANDROID_HOME"
SETTINGS

# --- Signing key ---
key="$work/key.p12"
if [ -n "${REDLINE_SIGNING_KEY:-}" ]; then
  password="${REDLINE_SIGNING_KEY%%:*}"
  if [ -n "${GITHUB_ACTIONS:-}" ]; then echo "::add-mask::$password"; fi
  printf '%s' "${REDLINE_SIGNING_KEY#*:}" | tr -d '[:space:]' | base64 -d > "$key" || {
    echo "REDLINE_SIGNING_KEY is damaged. Paste the whole line from the backup again."
    exit 1
  }
else
  echo "No signing key given, so this uses a throwaway one. It can't update an installed game."
  password="throwaway"
  keytool -genkeypair -keystore "$key" -storetype PKCS12 -alias redline -keyalg EC \
    -groupname secp256r1 -validity 30 -storepass "$password" -dname "CN=Redline test build" 2>/dev/null
fi
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$key"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="redline"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$password"

# --- Build ---
# Android only installs an update whose code is higher. Commits on main only ever add up.
code="$(git rev-list --count HEAD)"
name="1.0.$code"
sed -i -e "s|^version/code=.*|version/code=$code|" -e "s|^version/name=.*|version/name=\"$name\"|" \
  export_presets.cfg
# Shown in the game's settings and kept in each saved game.
sed -i "s|^config/name=.*|&\nconfig/version=\"$name\"|" project.godot
mkdir -p build
touch build/.gdignore
rm -f build/Redline.apk
tools/import.sh
tools/godot.sh --headless --export-release Android build/Redline.apk >"$work/export.log" 2>&1 || {
  cat "$work/export.log"
  exit 1
}
if [ ! -f build/Redline.apk ]; then cat "$work/export.log"; exit 1; fi

# --- Check ---
certificate="$("$tools/apksigner" verify --print-certs build/Redline.apk |
  sed -n 's/^Signer #1 certificate SHA-256 digest: //p')"
if [ -z "$certificate" ]; then echo "The download is not signed."; exit 1; fi
if [ -n "${REDLINE_SIGNING_KEY:-}" ] && [ "$certificate" != "$REAL_CERTIFICATE" ]; then
  echo "Signed with the wrong key, so it could not update the installed game."
  exit 1
fi
badging="$("$tools/aapt2" dump badging build/Redline.apk 2>/dev/null)"
if ! grep -q "^package: name='app.redline.racestrategy' versionCode='$code' versionName='$name'" <<<"$badging"; then
  echo "The app ID or version is wrong."
  exit 1
fi
if grep "^uses-permission" <<<"$badging"; then
  echo "The app asks for the permissions above. See docs/SECURITY.md before allowing any."
  exit 1
fi
echo "build/Redline.apk: version $name, $(du -h build/Redline.apk | cut -f1)"
if [ -n "${GITHUB_OUTPUT:-}" ]; then echo "version=$name" >> "$GITHUB_OUTPUT"; fi
