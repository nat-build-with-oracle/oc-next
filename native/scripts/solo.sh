#!/bin/bash
# An app for one oracle alone, with its name and its picture: Oracle Desk in which nobody else is (Sources/OracleKit/Solo.swift).
#   scripts/solo.sh ORG/REPO [--name NAME] [--picture FILE] [--install]    →  dist/NAME.app, or ~/Applications/NAME.app, too
#   scripts/solo.sh ORG/REPO --ios DIR  for an iPad and an iPhone: DIR (a new or an empty folder) gets the project, ready to build, and build.sh, which makes the signed app and puts it on a device:
#                                       TEAM=ABCDE12345 DIR/build.sh [DEVICE]     (any account that holds the certificate may run it)
#   scripts/solo.sh ORG/REPO --ipad     makes it and puts it on the person's own iPad, paired with this Mac. How that is done here stands in ~/.config/oc-next/ipad.env:
#                                       TEAM=… DEVICE=… and AS=user@host, when another account holds the certificate. Goes together with --install
#                                       (FAST='$HOME/bin/keyed.sh': a command to go before xcodebuild there, one that adds a key for Apple, say). The widget and "Share" need the app group: docs/design-solo.md
#   scripts/solo.sh solis-oracle        the repository alone does as well: of any owner
# Name and picture are those the oracle has set itself (~/.config/oc-next/avatars); without a picture it wears the mark of Oracle Desk.
# Run it again for a newer version, or after the oracle has another picture. An app that is no solo app is never written over.
set -euo pipefail
cd "$(dirname "$0")/.."
solo="${1:-}"; [[ "$solo" =~ ^[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)?$ ]] || { sed -n '2,10p' "$0" | cut -c3- >&2; exit 2; }; shift
name=""; picture=""; install=""; ios=""; ipad=""
while [ $# -gt 0 ]; do case "$1" in --name) name="$2"; shift 2 ;; --picture) picture="$2"; shift 2 ;; --install) install=1; shift ;; --ios) ios="$2"; shift 2 ;; --ipad) ipad=1; shift ;; *) echo "solo.sh: what is $1?" >&2; exit 2 ;; esac; done
repo="${solo##*/}"; own="${OC_NEXT_DATA:-$HOME/.config/oc-next}/avatars"
if [ -z "$name" ] && [ -f "$own/$repo.name" ]; then IFS= read -r name < "$own/$repo.name" || true; fi
# "solis-oracle" is Solis
if [ -z "$name" ]; then name="$(awk '{ sub(/-oracle$/, ""); gsub(/[-_]/, " "); for (i = 1; i <= NF; i++) $i = toupper(substr($i, 1, 1)) substr($i, 2); print }' <<< "$repo")"; fi
case "$name" in ""|.*|*/*|*:*) echo "solo.sh: \"$name\" cannot be the name of an app: say another one with --name" >&2; exit 2 ;; esac
if [ -z "$picture" ]; then for e in png jpg jpeg webp; do [ ! -f "$own/$repo.$e" ] || { picture="$own/$repo.$e"; break; }; done; fi
if [ -n "$ipad" ]; then
  conf="$HOME/.config/oc-next/ipad.env"; TEAM=""; DEVICE=""; AS=""; FAST=""; [ ! -f "$conf" ] || . "$conf"
  # (the Mac first, when both are wanted: whoever has no iPad set up gets that one all the same. One after the other for the iPad, whoever asks: they share the folder, so that the next one is made in a minute)
  [ -z "$install" ] || "$0" "$solo" --name "$name" ${picture:+--picture "$picture"} --install
  [ -n "$TEAM" ] && [ -n "$DEVICE" ] || { echo "solo.sh: not on an iPad: $conf does not say TEAM and DEVICE (docs/design-solo.md)" >&2; [ -n "$install" ] && exit 0; exit 2; }
  exec 9> /tmp/oc-solo-ios.lock; for _ in $(seq 1200); do lockf -s -t 0 9 && got=1 && break; sleep 2; done; [ -n "${got:-}" ] || { echo "solo.sh: somebody else has been making one for 40 minutes" >&2; exit 4; }
  make="$("$0" "$solo" --name "$name" ${picture:+--picture "$picture"} --ios /tmp/oc-solo-ios | tail -1)"
  run="mkdir -p /tmp/oc-solo-out; f=${FAST:-\$HOME/.local/share/oc-next/fast.sh}; [ -x \$f ] || f=; TEAM=$TEAM OUT=/tmp/oc-solo-out FAST=\$f $make $DEVICE"
  there() { if [ -n "$AS" ]; then ssh -o BatchMode=yes "$AS" "$1"; else bash -c "$1"; fi; }
  there "$run" < /dev/null
  id="com.buildwithoracle.ocnext.solo.$(tr '[:upper:]' '[:lower:]' <<< "$solo" | tr -c 'a-z0-9\n' '-')"
  there "xcrun devicectl device info apps --device $DEVICE --timeout 40 2>&1" < /dev/null | grep -F "$id " || { echo "solo.sh: it is not on the iPad" >&2; exit 1; }
  # paired with the Oracle One of this Mac. The key goes through a pipe, and nobody prints it. The app starts behind what is open
  python3 -I -c 'import json, os, subprocess
d = json.load(open(os.path.expanduser("~/.config/oc-next/door.json"))); assert d["isOn"], "the door for an iPad is off: Oracle One, Settings > iPad"
print("https://" + json.loads(subprocess.run(["tailscale", "status", "--json"], capture_output=True).stdout)["Self"]["DNSName"].rstrip(".") + ":4749/?pair=" + d["key"])' \
    | there "read -r L; export DEVICECTL_CHILD_OC_NEXT_PAIR=\"\$L\"; xcrun devicectl device process launch --no-activate --timeout 40 --device $DEVICE $id > /dev/null 2>&1 && echo paired || echo 'not paired: open it once and scan the code in Oracle One'"
  exit 0
fi
whole() { echo "$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"; }
if [ -n "$ios" ]; then
  # (the folder is filled anew each time, so it has to be one of ours)
  [ ! -e "$ios" ] || [ -f "$ios/build.sh" ] || [ -z "$(ls -A "$ios")" ] || { echo "solo.sh: there is something else in $ios" >&2; exit 3; }
  mkdir -p "$ios/native"; ios="$(cd "$ios" && pwd)"
  rsync -a --delete --exclude '.build*' Package.swift Package.resolved VERSION Sources ios "$ios/native/"
  # (Xcode asks here for the versions of the packages)
  pins="$ios/native/ios/OracleChat.xcodeproj/project.xcworkspace/xcshareddata/swiftpm"; mkdir -p "$pins/configuration"; cp Package.resolved "$pins/"
  if [ -n "$picture" ]; then
    set="$ios/native/ios/Icons/Desk.xcassets/AppIcon.appiconset"; work="$(mktemp -d)"; trap 'rm -r "$work"' EXIT
    swift scripts/icon.swift "$(whole "$picture")" "$work/icon.png" phone
    # (without see-through parts)
    sips -s format jpeg -s formatOptions 100 "$work/icon.png" --out "$work/icon.jpg" > /dev/null; sips -s format png "$work/icon.jpg" --out "$set/icon.png" > /dev/null
    for kind in dark tinted; do swift scripts/icon.swift "$(whole "$picture")" "$set/$kind.png" "$kind"; done
  fi
  v="$(cat VERSION)"; slug="$(tr '[:upper:]' '[:lower:]' <<< "$solo" | tr -c 'a-z0-9\n' '-')"
  { echo '#!/bin/bash'; echo '# made by scripts/solo.sh: TEAM=ABCDE12345 build.sh [DEVICE]. OUT= where it is built, FAST= a command to go before xcodebuild'
    echo 'set -uo pipefail; out="${OUT:-$(cd "$(dirname "$0")" && pwd)/out}"; mkdir -p "$out"; cd "$(dirname "$0")/native" || exit 2'
    printf 'own=(OC_SOLO=%q OC_SOLO_ID=%q OC_SOLO_NAME=%q MARKETING_VERSION=%q CURRENT_PROJECT_VERSION=%q CALVER=%q)\n' "$solo" "$slug" "$name" "${v%%-*}" "${v##*.}" "v$v"
    cat <<'B'
make() { ${FAST:-} xcodebuild -project ios/OracleChat.xcodeproj -scheme "$1" -configuration Release -destination 'generic/platform=iOS' -derivedDataPath "$out" -skipMacroValidation DEVELOPMENT_TEAM="${TEAM:?your team}" CODE_SIGN_STYLE=Automatic COMPILER_INDEX_STORE_ENABLE=NO "${own[@]}" build > "$out/log.txt" 2>&1; }
# (its app id may have no app group at Apple's yet: then without the widget, and without "Share" in other apps)
make OracleSolo || { grep -qiE 'app.?groups|application-groups' "$out/log.txt" && echo "without the widget and Share: this app id has no app group (docs/design-solo.md)" && make OracleSoloBare; } || { grep -oE 'error: .*' "$out/log.txt" | sort -u | head -8; exit 1; }
app="$out/Build/Products/Release-iphoneos/OracleSolo.app"; codesign --verify --deep --strict "$app" || exit 1
for k in CFBundleDisplayName CFBundleIdentifier OracleSolo CFBundleVersion; do echo "$k $(plutil -extract $k raw "$app/Info.plist")"; done; echo "$app"
[ $# = 0 ] || xcrun devicectl device install app --device "$1" --timeout 120 "$app" 2>&1 | grep -iE 'bundleID|error' | head -4
B
  } > "$ios/build.sh"; chmod +x "$ios/build.sh"; chmod -R a+rX "$ios"; chmod -R a+rwX "$ios/native/ios/OracleChat.xcodeproj"; echo "$ios/build.sh"; exit 0
fi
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
