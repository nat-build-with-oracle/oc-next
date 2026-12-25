#!/bin/bash
# Makes icons/<app>.icns for the three apps from scripts/icon.swift. Run again after changing a tile or the mark.
set -euo pipefail
cd "$(dirname "$0")/.."
work="$(mktemp -d)"
mkdir -p icons
for app in maus grok open; do
  swift scripts/icon.swift "$app" "$work/$app.png"
  set="$work/$app.iconset"; mkdir -p "$set"
  for s in 16 32 128 256 512; do
    sips -z "$s" "$s" "$work/$app.png" --out "$set/icon_${s}x${s}.png" > /dev/null
    sips -z "$((s * 2))" "$((s * 2))" "$work/$app.png" --out "$set/icon_${s}x${s}@2x.png" > /dev/null
  done
  iconutil -c icns "$set" -o "icons/$app.icns"
  cp "$work/$app.png" "icons/$app.png"
  echo "icons/$app.icns"
done
