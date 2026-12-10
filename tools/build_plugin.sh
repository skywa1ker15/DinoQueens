#!/usr/bin/env bash
# Rebuilds the native ad/billing bridge (android_plugin/) into addons/dino_monetize/bin/.
# Needs JDK 17+, the Android SDK (ANDROID_HOME) and Godot's Android build template in
# android/build (tools/build_android.sh installs it).
set -euo pipefail
cd "$(dirname "$0")/.."
android/build/gradlew -p android_plugin --no-daemon -q assembleRelease
cp android_plugin/build/outputs/aar/DinoMonetize-release.aar addons/dino_monetize/bin/
ls -la addons/dino_monetize/bin
