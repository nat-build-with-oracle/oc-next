#!/bin/bash
# An app for one oracle alone, with its name and its picture: Oracle Desk in which nobody else is (Sources/OracleKit/Solo.swift).
#   scripts/solo.sh ORG/REPO [--name NAME] [--picture FILE] [--install]    →  dist/NAME.app, or ~/Applications/NAME.app, too
#   scripts/solo.sh solis-oracle        the repository alone does as well: of any owner
# Name and picture are those the oracle has set itself (~/.config/oc-next/avatars); without a picture it wears the mark of Oracle Desk.
# Run it again for a newer version, or after the oracle has another picture. An app that is no solo app is never written over.
set -euo pipefail
cd "$(dirname "$0")/.."
solo="${1:-}"; [[ "$solo" =~ ^[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)?$ ]] || { sed -n '2,6p' "$0" | cut -c3- >&2; exit 2; }; shift
name=""; picture=""; install=""
while [ $# -gt 0 ]; do case "$1" in --name) name="$2"; shift 2 ;; --picture) picture="$2"; shift 2 ;; --install) install=1; shift ;; *) echo "solo.sh: what is $1?" >&2; exit 2 ;; esac; done
repo="${solo##*/}"; own="${OC_NEXT_DATA:-$HOME/.config/oc-next}/avatars"
if [ -z "$name" ] && [ -f "$own/$repo.name" ]; then IFS= read -r name < "$own/$repo.name" || true; fi
# "solis-oracle" is Solis
if [ -z "$name" ]; then name="$(awk '{ sub(/-oracle$/, ""); gsub(/[-_]/, " "); for (i = 1; i <= NF; i++) $i = toupper(substr($i, 1, 1)) substr($i, 2); print }' <<< "$repo")"; fi
case "$name" in ""|.*|*/*|*:*) echo "solo.sh: \"$name\" cannot be the name of an app: say another one with --name" >&2; exit 2 ;; esac
if [ -z "$picture" ]; then for e in png jpg jpeg webp; do [ ! -f "$own/$repo.$e" ] || { picture="$own/$repo.$e"; break; }; done; fi
id() { plutil -extract CFBundleIdentifier raw "$1/Contents/Info.plist" 2> /dev/null || echo unknown; }
mine="com.buildwithoracle.ocnext.solo.$(tr '[:upper:]' '[:lower:]' <<< "$solo" | tr -c 'a-z0-9\n' '-')"
free() { [ ! -e "$1" ] || [ "$(id "$1")" = "$mine" ] || { echo "solo.sh: $1 is another app ($(id "$1")), and stays. Say another name with --name" >&2; exit 3; }; }
free "dist/$name.app"; [ -z "$install" ] || free "$HOME/Applications/$name.app"
icon="$PWD/icons/desk.icns"
if [ -n "$picture" ]; then
  work="$(mktemp -d)"; trap 'rm -r "$work"' EXIT
  # (an absolute path: that is how icon.swift knows a picture from a name)
  swift scripts/icon.swift "$(cd "$(dirname "$picture")" && pwd)/$(basename "$picture")" "$work/icon.png"
  mkdir "$work/app.iconset"
  for s in 16 32 128 256 512; do for k in 1 2; do sips -z $((s * k)) $((s * k)) "$work/icon.png" --out "$work/app.iconset/icon_${s}x${s}$([ $k = 1 ] || echo @2x).png" > /dev/null; done; done
  icon="$work/app.icns"; iconutil -c icns "$work/app.iconset" -o "$icon"
fi
SOLO="$solo" SOLO_NAME="$name" SOLO_ICON="$icon" scripts/app.sh desk
[ -n "$install" ] || exit 0
to="$HOME/Applications/$name.app"; mkdir -p "$HOME/Applications"
# (beside it first, then in its place: one that is open keeps its own files until it is closed)
new="$HOME/Applications/.$name.new.app"; [ ! -e "$new" ] || rm -r "$new"
ditto "dist/$name.app" "$new"
if [ -e "$to" ]; then old="$HOME/.tombstones/oc-next/solo-$(date +%d%b-%H%M%S)"; mkdir -p "$old"; mv "$to" "$old/"; echo "the one before is in $old"; fi
mv "$new" "$to"; echo "$to"
