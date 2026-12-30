#!/bin/bash
# guest-point.sh APP: says in a bundle that programs of others may draw in it (docs/plan-guests.md). Its point is called after its id: com.example.app.guest
# (Xcode writes this file out of the @Definition in GuestHouse.swift; without Xcode's project we do.) Before the bundle is signed
set -euo pipefail
id="$(plutil -extract CFBundleIdentifier raw "$1/Contents/Info.plist")"; mkdir -p "$1/Contents/Extensions"
cat > "$1/Contents/Extensions/guest.appexpt" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>EXVersion</key><integer>2</integer><key>$id.guest</key><dict>
  <key>EXExtensionPointName</key><string>guest</string><key>EXPresentsUserInterface</key><true/><key>EXRequiresEnhancedSecurity</key><false/><key>_EXScopeRestriction</key><string>none</string>
</dict></dict></plist>
PLIST
