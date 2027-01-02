#!/bin/bash
# Builds a real .app: scripts/app.sh maus|grok|open|one|desk|all  →  dist/Oracle Maus.app
# discord: Oracle Discord, a prototype and not among "all" (../channel/APP.md)  →  dist/Oracle Discord.app
# desk-lab: a second Oracle Desk beside the first, to try what is new (Lab.swift)  →  dist/Oracle Desk Lab.app
# Signed with the Apple Development identity when there is one (macOS then remembers what you allowed), else ad hoc.
# For one oracle alone scripts/solo.sh calls it: SOLO (its repository), SOLO_NAME, SOLO_ICON (an .icns)  →  dist/<its name>.app
set -euo pipefail
cd "$(dirname "$0")/.."
[ "${1:-all}" = all ] && set -- maus grok open one desk
# by its fingerprint: a Mac may hold two certificates of one name
sign="$(security find-identity -v -p codesigning | awk '/"Apple Development: /{print $2; exit}')"
# "26.12.27-alpha.2015" (scripts/calver); macOS wants two plain numbers of it, the app shows it whole
ver="$(cat VERSION)"; commit="$(git rev-parse --short HEAD)$(git diff --quiet HEAD -- . || echo +)"
for app in "$@"; do
  id="${app/-/.}"; scheme="oracle-$app"; icon="$app"; lab=""; [ "$app" != desk-lab ] || { app=desk; lab=" Lab"; }
  style="$(tr '[:lower:]' '[:upper:]' <<< "${app:0:1}")${app:1}"; name="Oracle $style$lab"; exe="Oracle$style"; run="$exe"
  # the app of one oracle: Oracle Desk with a name, a bundle id and a picture of its own (Solo.swift)
  solo="${SOLO:-}"; [ "$app" = desk ] && [ -z "$lab" ] || solo=""
  if [ -n "$solo" ]; then name="$SOLO_NAME"; run=OracleSolo; id="solo.$(tr '[:upper:]' '[:lower:]' <<< "$solo" | tr -c 'a-z0-9\n' '-')"; fi
  swift build -c release --scratch-path .build-release --product "$exe"
  to="dist/$name.app/Contents"
  mkdir -p "$to/MacOS" "$to/Resources"
  cp THIRD-PARTY-NOTICES.txt ../LICENSE "$to/Resources/"
  # a new file in its place, never the old one overwritten: an app that is open would crash
  cp ".build-release/release/$exe" "$to/MacOS/$run.new" && mv "$to/MacOS/$run.new" "$to/MacOS/$run"
  if [ -n "$solo" ]; then cp "$SOLO_ICON" "$to/Resources/app.icns"; elif [ -f "icons/$icon.icns" ]; then cp "icons/$icon.icns" "$to/Resources/app.icns"; fi
  # the icons one can choose for the Dock (Signs.swift)
  [ "$app" != desk ] || [ -n "$solo" ] || { mkdir -p "$to/Resources/signs"; cp icons/signs/*.png "$to/Resources/signs/"; }
  cat > "$to/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>$([ -n "$solo" ] && echo solo || echo "$name")</string>
  <key>CFBundleDisplayName</key><string>$([ -n "$solo" ] && echo solo || echo "$name")</string>
  <key>CFBundleIdentifier</key><string>com.buildwithoracle.ocnext.$id</string>
  <key>CFBundleExecutable</key><string>$run</string>
  <key>CFBundleIconFile</key><string>app</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${ver%%-*}</string>
  <key>CFBundleVersion</key><string>${ver##*.}</string>
  <key>CalVer</key><string>v$ver</string>
  <key>GitCommit</key><string>$commit</string>
  <key>LSMinimumSystemVersion</key><string>26.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
  <key>CFBundleDevelopmentRegion</key><string>th</string>
  <key>CFBundleLocalizations</key><array><string>th</string><string>en</string></array>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict>
</dict></plist>
PLIST
  # (by plutil: a name may have any letter in it)
  if [ -n "$solo" ]; then plutil -insert OracleSolo -string "$solo" "$to/Info.plist"; for k in CFBundleName CFBundleDisplayName; do plutil -replace $k -string "$SOLO_NAME" "$to/Info.plist"; done; fi
  # the field of a chat and the voice orb hear the microphone after a press (VoiceIn.swift, VoicePage.swift). The hardened runtime wants to be told so, and macOS shows the sentence when it asks
  rights=()
  if [ "$app" = desk ]; then
    plutil -insert NSMicrophoneUsageDescription -string "When you press the microphone: what you say becomes words in the field of a chat, for you to read first, or the voice orb moves with it. No recording is kept. พูดแล้วกลายเป็นข้อความในช่องแชทให้อ่านก่อนส่ง หรือให้ลูกแก้วขยับตาม ไม่เก็บเสียงไว้" "$to/Info.plist"
    rights=(--entitlements scripts/desk.entitlements)
  fi
  # a locked key chain (a terminal without a login) gives no certificate: ad hoc then, and macOS asks once more for what it had allowed
  # a chat that is shared goes straight to the friend's device: macOS asks for the local network when that one stands in the same (ShareDirect.swift), and shows this. After a no it goes over the server
  case "$app" in one|desk) plutil -insert NSLocalNetworkUsageDescription -string "When you share a chat with somebody in the same network, it goes straight to their device. ใช้ตอนแชร์แชทกับคนที่อยู่เน็ตเดียวกัน จะได้ส่งถึงเครื่องเขาตรง ๆ" "$to/Info.plist" ;; esac
  # an address of its own: Oracle Desk asks Oracle One for a chat with it, and that one leads back (Boot.open)
  # (not the app of one oracle: that address is Oracle Desk's)
  case "$app$solo" in one|desk) plutil -insert CFBundleURLTypes -json "[{\"CFBundleURLName\":\"com.buildwithoracle.ocnext.$id\",\"CFBundleURLSchemes\":[\"$scheme\"]}]" "$to/Info.plist" ;; esac
  # the apps that come with it (Plugin.ours), with their sources; its signature seals them, too
  if [ "$app" = one ]; then
    [ ! -d "$to/Resources/apps" ] || find "$to/Resources/apps" -type f -delete
    for p in plan-left who-waits deploys one-thing ready-words remind-me bud bring mascot; do
      [ -f "plugins/$p/plugin.wasm" ] || { echo "plugins/$p is not there: the app goes out without it" >&2; continue; }
      mkdir -p "$to/Resources/apps/$p"; cp plugins/$p/plugin.json plugins/$p/plugin.wasm plugins/$p/*.ts "$to/Resources/apps/$p/"
    done
  fi
  if [ "$app" = one ] || [ -n "${solo:-}" ]; then mkdir -p "$to/Resources/mascot"; cp icons/mascot/*.png "$to/Resources/mascot/"; fi
  # the command `desk`, for a terminal and for an AI (Tell.swift)
  if [ "$app" = desk ] && [ -z "$solo" ]; then printf '%s\n' '#!/bin/sh' '# asks the Oracle Desk that is open on this Mac: desk help' 'me="$0"; [ ! -L "$me" ] || me="$(readlink "$me")"' 'exec "$(cd "$(dirname "$me")" && pwd)/../MacOS/OracleDesk" tell "$@"' > "$to/Resources/desk"; chmod +x "$to/Resources/desk"; fi
  # the gateway it runs, as it is
  if [ "$app" = discord ]; then mkdir -p "$to/Resources/gateway"; cp ../channel/gateway/*.ts "$to/Resources/gateway/"; cp ../channel/NOTICE ../channel/LICENSE-APACHE-2.0 "$to/Resources/gateway/"; fi
  # programs of oracles may draw in it (docs/plan-guests.md)
  [ "$app" != desk ] || [ -n "$solo" ] || scripts/guest-point.sh "dist/$name.app"
  # the widget of an oracle's own app (Sources/OracleWidget): a program inside it, in a closed room that may read what the app wrote down for it, and nothing else
  if [ -n "$solo" ]; then
    swift build -c release --scratch-path .build-release --product OracleWidget
    w="$to/PlugIns/OracleWidget.appex/Contents"; mkdir -p "$w/MacOS"; cp .build-release/release/OracleWidget "$w/MacOS/OracleWidget.new" && mv "$w/MacOS/OracleWidget.new" "$w/MacOS/OracleWidget"
    plutil -create xml1 "$w/Info.plist"
    for kv in "CFBundleIdentifier=com.buildwithoracle.ocnext.$id.widget" CFBundleExecutable=OracleWidget CFBundleName=OracleWidget "CFBundleDisplayName=$SOLO_NAME" 'CFBundlePackageType=XPC!' "CFBundleShortVersionString=${ver%%-*}" "CFBundleVersion=${ver##*.}" LSMinimumSystemVersion=26.0 CFBundleInfoDictionaryVersion=6.0 CFBundleDevelopmentRegion=en "OracleSolo=$solo"; do plutil -insert "${kv%%=*}" -string "${kv#*=}" "$w/Info.plist"; done
    plutil -insert CFBundleSupportedPlatforms -json '["MacOSX"]' "$w/Info.plist"; plutil -insert NSExtension -json '{"NSExtensionPointIdentifier":"com.apple.widgetkit-extension"}' "$w/Info.plist"
    codesign --force --options runtime --entitlements scripts/widget.entitlements --sign "${sign:--}" "$to/PlugIns/OracleWidget.appex" || codesign --force --options runtime --entitlements scripts/widget.entitlements --sign - "$to/PlugIns/OracleWidget.appex"
  fi
  # (--options runtime: no variable of whoever starts it can put other code into it, and no debugger holds on to it. Oracle One's item in the Keychain is open to whatever runs in there)
  codesign --force --options runtime ${rights[@]+"${rights[@]}"} --sign "${sign:--}" "dist/$name.app" || { echo "signed ad hoc: the key chain gave no certificate" >&2; codesign --force --options runtime --sign - "dist/$name.app"; }
  echo "dist/$name.app"
done
