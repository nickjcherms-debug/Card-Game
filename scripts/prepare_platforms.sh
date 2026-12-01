#!/usr/bin/env bash
# Generates any missing Android/iOS/web platform files with the official Flutter
# templates (existing customised files are NOT overwritten), then installs the
# app's own icons. Safe to run repeatedly.  Used by CI and by local builds.
set -euo pipefail
cd "$(dirname "$0")/.."
flutter create --org com.nickcherms --project-name card_game_academy --platforms=android,ios,web . >/dev/null
# iOS icons (full-bleed squares, no alpha)
if [ -d ios/Runner/Assets.xcassets/AppIcon.appiconset ]; then
  cp assets/icon/ios/Icon-App-*.png ios/Runner/Assets.xcassets/AppIcon.appiconset/
fi
echo "Platform folders ready."
