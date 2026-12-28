#!/bin/bash
# Builds a real .app: scripts/app.sh maus|grok|open|one|desk|all  →  dist/Oracle Maus.app
# Signed with the Apple Development identity when there is one (macOS then remembers what you allowed), else ad hoc.
set -euo pipefail
cd "$(dirname "$0")/.."
[ "${1:-all}" = all ] && set -- maus grok open one desk
# by its fingerprint: a Mac may hold two certificates of one name
sign="$(security find-identity -v -p codesigning | awk '/"Apple Development: /{print $2; exit}')"
# "26.12.27-alpha.2015" (scripts/calver); macOS wants two plain numbers of it, the app shows it whole
ver="$(cat VERSION)"; commit="$(git rev-parse --short HEAD)$(git diff --quiet HEAD -- . || echo +)"
for app in "$@"; do
  style="$(tr '[:lower:]' '[:upper:]' <<< "${app:0:1}")${app:1}"; name="Oracle $style"; exe="Oracle$style"
  swift build -c release --scratch-path .build-release --product "$exe"
  to="dist/$name.app/Contents"
  mkdir -p "$to/MacOS" "$to/Resources"
  # a new file in its place, never the old one overwritten: an app that is open would crash
  cp ".build-release/release/$exe" "$to/MacOS/$exe.new" && mv "$to/MacOS/$exe.new" "$to/MacOS/$exe"
  [ -f "icons/$app.icns" ] && cp "icons/$app.icns" "$to/Resources/app.icns"
  cat > "$to/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>$name</string>
  <key>CFBundleDisplayName</key><string>$name</string>
  <key>CFBundleIdentifier</key><string>com.buildwithoracle.ocnext.$app</string>
  <key>CFBundleExecutable</key><string>$exe</string>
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
  # a locked key chain (a terminal without a login) gives no certificate: ad hoc then, and macOS asks once more for what it had allowed
  # an address of its own: Oracle Desk asks Oracle One for a chat with it, and that one leads back (Boot.open)
  case "$app" in one|desk) plutil -insert CFBundleURLTypes -json "[{\"CFBundleURLName\":\"com.buildwithoracle.ocnext.$app\",\"CFBundleURLSchemes\":[\"oracle-$app\"]}]" "$to/Info.plist" ;; esac
  # the command `desk`, for a terminal and for an AI (Tell.swift)
  if [ "$app" = desk ]; then printf '%s\n' '#!/bin/sh' '# asks the Oracle Desk that is open on this Mac: desk help' 'me="$0"; [ ! -L "$me" ] || me="$(readlink "$me")"' 'exec "$(cd "$(dirname "$me")" && pwd)/../MacOS/OracleDesk" tell "$@"' > "$to/Resources/desk"; chmod +x "$to/Resources/desk"; fi
  codesign --force --sign "${sign:--}" "dist/$name.app" || { echo "signed ad hoc: the key chain gave no certificate" >&2; codesign --force --sign - "dist/$name.app"; }
  echo "dist/$name.app"
done
