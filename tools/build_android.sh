#!/usr/bin/env bash
# Builds the signed release APK and AAB into build/.
# Needs: Godot 4.7.1 (+ Android export templates), Android SDK 36, JDK 17+ configured in
# Godot's editor settings, and the upload key supplied through the environment:
#   GODOT_ANDROID_KEYSTORE_RELEASE_PATH, GODOT_ANDROID_KEYSTORE_RELEASE_USER,
#   GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
: "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:?set the upload keystore env vars first}"
VERSION=$(grep -m1 'config/version=' project.godot | cut -d'"' -f2)
mkdir -p build
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
if [ ! -f android/.build_version ]; then   # install Godot's Android build template
  TPL="${GODOT_TEMPLATES:-$HOME/.local/share/godot/export_templates}/$("$GODOT" --version | cut -d. -f1-4)"
  mkdir -p android/build && unzip -q -o "$TPL/android_source.zip" -d android/build
  touch android/build/.gdignore && printf '%s' "$(basename "$TPL")" > android/.build_version
fi
"$GODOT" --headless --path . --export-release "Android" "build/DinoQueens-$VERSION.apk"
"$GODOT" --headless --path . --export-release "Android AAB" "build/DinoQueens-$VERSION.aab"
ls -la build
