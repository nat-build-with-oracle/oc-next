#!/bin/bash
# Makes icons/<app>.icns for the Mac apps, and the icon and the colour of the launch screen for iPhone and iPad
# (ios/Icons), from scripts/icon.swift. Run again after changing a tile or the mark: scripts/icons.sh [maus grok open one desk desk-lab signs]
# signs: the icons one can choose for Oracle Desk in its settings (Sources/OracleDesk/Signs.swift): for the iPad ios/Icons/DeskSigns.xcassets, for the Dock icons/signs
set -euo pipefail
cd "$(dirname "$0")/.."
work="$(mktemp -d)"
mkdir -p icons
[ $# -gt 0 ] || set -- maus grok open one desk desk-lab signs
three() { # the three of an app icon, in a folder: as it is, on a dark home screen, and tinted
  python3 - > "$1/Contents.json" <<'PY'
import json
def one(name, look): return {**({"appearances": [{"appearance": "luminosity", "value": look}]} if look else {}), "filename": name, "idiom": "universal", "platform": "ios", "size": "1024x1024"}
print(json.dumps({"images": [one("icon.png", None), one("dark.png", "dark"), one("tinted.png", "tinted")], "info": {"author": "xcode", "version": 1}}))
PY
}
signs() {
  local cat=ios/Icons/DeskSigns.xcassets s from
  mkdir -p "$cat" icons/signs; echo '{"info":{"author":"xcode","version":1}}' > "$cat/Contents.json"
  for s in kitten gold night teal violet paper grey; do
    case $s in kitten) from=desk ;; night) from=desk-lab ;; *) from=desk-$s ;; esac
    swift scripts/icon.swift "$from" "$work/$s.png"; swift scripts/icon.swift "$from" "$work/$s-phone.png" phone
    sips -s format jpeg -s formatOptions 100 "$work/$s-phone.png" --out "$work/$s.jpg" > /dev/null
    # for the Dock, and for the row in the settings: small ones
    sips -z 256 256 "$work/$s.png" --out "icons/signs/$s.png" > /dev/null
    mkdir -p "$cat/sign-$s.imageset"; sips -s format png -z 192 192 "$work/$s.jpg" --out "$cat/sign-$s.imageset/sign.png" > /dev/null
    echo '{"images":[{"filename":"sign.png","idiom":"universal"}],"info":{"author":"xcode","version":1}}' > "$cat/sign-$s.imageset/Contents.json"
    # (kitten and night are the icons of Oracle Desk and of the Lab, which are there already)
    case $s in kitten | night) continue ;; esac
    local to="$cat/AppIcon$(tr '[:lower:]' '[:upper:]' <<< "${s:0:1}")${s:1}.appiconset"; mkdir -p "$to"
    sips -s format png "$work/$s.jpg" --out "$to/icon.png" > /dev/null
    for kind in dark tinted; do swift scripts/icon.swift "$from" "$to/$kind.png" "$kind"; done
    three "$to"
  done
  echo "$cat, icons/signs"
}
for app in "$@"; do
  [ "$app" != signs ] || { signs; continue; }
  # (on a Mac the Lab is the only one of the two, and wears the same picture; on a device they lie side by side)
  from="$app"; [ "$app" != desk-lab ] || from=desk
  swift scripts/icon.swift "$from" "$work/$app.png"
  set="$work/$app.iconset"; mkdir -p "$set"
  for s in 16 32 128 256 512; do
    sips -z "$s" "$s" "$work/$app.png" --out "$set/icon_${s}x${s}.png" > /dev/null
    sips -z "$((s * 2))" "$((s * 2))" "$work/$app.png" --out "$set/icon_${s}x${s}@2x.png" > /dev/null
  done
  iconutil -c icns "$set" -o "icons/$app.icns"
  cp "$work/$app.png" "icons/$app.png"
  echo "icons/$app.icns"
  [ "$app" != discord ] || continue # (on the Mac alone)
  # iPhone and iPad: one square of 1024 without see-through parts, one for a dark home screen (only the mark: iOS lays its own
  # ground under it) and one in greys for a tinted one; and the ground of the launch screen, light and dark
  look="$(tr '[:lower:]' '[:upper:]' <<< "${app:0:1}")${app:1}"; cat="ios/Icons/$look.xcassets"
  icon=AppIcon; [ "$app" != desk-lab ] || { cat=ios/Icons/DeskLab.xcassets; icon=AppIconLab; } # (it lies beside those of Oracle Desk in one app)
  mkdir -p "$cat/$icon.appiconset" "$cat/Launch.colorset"
  swift scripts/icon.swift "$app" "$work/$app-phone.png" phone
  sips -s format jpeg -s formatOptions 100 "$work/$app-phone.png" --out "$work/$app.jpg" > /dev/null && sips -s format png "$work/$app.jpg" --out "$cat/$icon.appiconset/icon.png" > /dev/null
  for kind in dark tinted; do swift scripts/icon.swift "$app" "$cat/$icon.appiconset/$kind.png" "$kind"; done
  echo '{"info":{"author":"xcode","version":1}}' > "$cat/Contents.json"
  three "$cat/$icon.appiconset"
  [ "$app" != desk-lab ] || { rmdir "$cat/Launch.colorset"; continue; } # (the ground of the launch screen is that of Oracle Desk)
  case "$app" in desk) day="FFFFFF"; night="171717" ;; maus|one) day="F2F1EE"; night="0E0E0E" ;; grok) day="FAFAFA"; night="070707" ;; open) day="F4F5F7"; night="15161A" ;; esac
  python3 - "$day" "$night" > "$cat/Launch.colorset/Contents.json" <<'PY'
import json, sys
def one(h): return {"color-space": "srgb", "components": {"red": "0x" + h[:2], "green": "0x" + h[2:4], "blue": "0x" + h[4:], "alpha": "1.000"}}
print(json.dumps({"colors": [{"idiom": "universal", "color": one(sys.argv[1])}, {"idiom": "universal", "appearances": [{"appearance": "luminosity", "value": "dark"}], "color": one(sys.argv[2])}], "info": {"author": "xcode", "version": 1}}))
PY
  echo "$cat"
done
