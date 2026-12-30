#!/bin/bash
# keeper.sh APP on|off : launchd keeps `OracleOne keeper` of this app, which opens Oracle One again when it did not end by a person's hand (Sources/OracleOne/Keeper.swift).
# `rest` before a newer version is put in its place: the note goes, and nobody opens the old one meanwhile
set -u; app="$1"; l=com.buildwithoracle.ocnext.one.keeper; f="$HOME/Library/LaunchAgents/$l.plist"; note="$HOME/.config/oc-next/one.alive"
case "$2" in
  rest) [ ! -e "$note" ] || rm "$note"; launchctl bootout "gui/$(id -u)/$l" 2>/dev/null; true ;;
  off) launchctl bootout "gui/$(id -u)/$l" 2>/dev/null; [ ! -e "$f" ] || rm "$f" ;;
  on)
    mkdir -p "$(dirname "$f")"; cat > "$f" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$l</string>
  <key>ProgramArguments</key><array><string>$app/Contents/MacOS/OracleOne</string><string>keeper</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><dict><key>SuccessfulExit</key><false/></dict>
  <key>ProcessType</key><string>Background</string>
</dict></plist>
P
    launchctl bootout "gui/$(id -u)/$l" 2>/dev/null; launchctl bootstrap "gui/$(id -u)" "$f" ;;
esac
