#!/bin/bash
# Makes icons/<app>.icns for the Mac apps, and the icon and the colour of the launch screen for iPhone and iPad
# (ios/Icons), from scripts/icon.swift. Run again after changing a tile or the mark: scripts/icons.sh [maus grok open one desk]
set -euo pipefail
cd "$(dirname "$0")/.."
work="$(mktemp -d)"
mkdir -p icons
[ $# -gt 0 ] || set -- maus grok open one desk
for app in "$@"; do
  swift scripts/icon.swift "$app" "$work/$app.png"
  set="$work/$app.iconset"; mkdir -p "$set"
  for s in 16 32 128 256 512; do
    sips -z "$s" "$s" "$work/$app.png" --out "$set/icon_${s}x${s}.png" > /dev/null
    sips -z "$((s * 2))" "$((s * 2))" "$work/$app.png" --out "$set/icon_${s}x${s}@2x.png" > /dev/null
  done
  iconutil -c icns "$set" -o "icons/$app.icns"
  cp "$work/$app.png" "icons/$app.png"
  echo "icons/$app.icns"
  # iPhone and iPad: one square of 1024 without see-through parts, one for a dark home screen (only the mark: iOS lays its own
  # ground under it) and one in greys for a tinted one; and the ground of the launch screen, light and dark
  look="$(tr '[:lower:]' '[:upper:]' <<< "${app:0:1}")${app:1}"; cat="ios/Icons/$look.xcassets"
  mkdir -p "$cat/AppIcon.appiconset" "$cat/Launch.colorset"
  swift scripts/icon.swift "$app" "$work/$app-phone.png" phone
  sips -s format jpeg -s formatOptions 100 "$work/$app-phone.png" --out "$work/$app.jpg" > /dev/null && sips -s format png "$work/$app.jpg" --out "$cat/AppIcon.appiconset/icon.png" > /dev/null
  for kind in dark tinted; do swift scripts/icon.swift "$app" "$cat/AppIcon.appiconset/$kind.png" "$kind"; done
  echo '{"info":{"author":"xcode","version":1}}' > "$cat/Contents.json"
  python3 - > "$cat/AppIcon.appiconset/Contents.json" <<'PY'
import json
def one(name, look): return {**({"appearances": [{"appearance": "luminosity", "value": look}]} if look else {}), "filename": name, "idiom": "universal", "platform": "ios", "size": "1024x1024"}
print(json.dumps({"images": [one("icon.png", None), one("dark.png", "dark"), one("tinted.png", "tinted")], "info": {"author": "xcode", "version": 1}}))
PY
  case "$app" in desk) day="FFFFFF"; night="171717" ;; maus|one) day="F2F1EE"; night="0E0E0E" ;; grok) day="FAFAFA"; night="070707" ;; open) day="F4F5F7"; night="15161A" ;; esac
  python3 - "$day" "$night" > "$cat/Launch.colorset/Contents.json" <<'PY'
import json, sys
def one(h): return {"color-space": "srgb", "components": {"red": "0x" + h[:2], "green": "0x" + h[2:4], "blue": "0x" + h[4:], "alpha": "1.000"}}
print(json.dumps({"colors": [{"idiom": "universal", "color": one(sys.argv[1])}, {"idiom": "universal", "appearances": [{"appearance": "luminosity", "value": "dark"}], "color": one(sys.argv[2])}], "info": {"author": "xcode", "version": 1}}))
PY
  echo "$cat"
done
