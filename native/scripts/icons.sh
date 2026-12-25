#!/bin/bash
# Makes icons/<app>.icns for the three Mac apps, and the icon and the colour of the launch screen for iPhone and iPad
# (ios/Icons), from scripts/icon.swift. Run again after changing a tile or the mark.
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
  # iPhone and iPad: one square of 1024, no see-through parts; and the ground of the launch screen, light and dark
  look="$(tr '[:lower:]' '[:upper:]' <<< "${app:0:1}")${app:1}"; cat="ios/Icons/$look.xcassets"
  mkdir -p "$cat/AppIcon.appiconset" "$cat/Launch.colorset"
  swift scripts/icon.swift "$app" "$work/$app-phone.png" phone
  sips -s format jpeg -s formatOptions 100 "$work/$app-phone.png" --out "$work/$app.jpg" > /dev/null && sips -s format png "$work/$app.jpg" --out "$cat/AppIcon.appiconset/icon.png" > /dev/null
  echo '{"info":{"author":"xcode","version":1}}' > "$cat/Contents.json"
  echo '{"images":[{"filename":"icon.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}' > "$cat/AppIcon.appiconset/Contents.json"
  case "$app" in maus) day="F2F1EE"; night="0E0E0E" ;; grok) day="FAFAFA"; night="070707" ;; open) day="F4F5F7"; night="15161A" ;; esac
  python3 - "$day" "$night" > "$cat/Launch.colorset/Contents.json" <<'PY'
import json, sys
def one(h): return {"color-space": "srgb", "components": {"red": "0x" + h[:2], "green": "0x" + h[2:4], "blue": "0x" + h[4:], "alpha": "1.000"}}
print(json.dumps({"colors": [{"idiom": "universal", "color": one(sys.argv[1])}, {"idiom": "universal", "appearances": [{"appearance": "luminosity", "value": "dark"}], "color": one(sys.argv[2])}], "info": {"author": "xcode", "version": 1}}))
PY
  echo "$cat"
done
