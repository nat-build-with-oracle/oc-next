#!/bin/bash
# Makes the built apps open on any Mac without a warning: signs them with a Developer ID, lets Apple look at them (notarytool), and fastens Apple's answer to them.
#   scripts/app.sh desk one; scripts/notarize.sh look            what would stop it; signs copies only, sends nothing
#   NOTARY="--keychain-profile NAME" scripts/notarize.sh send    sends them to Apple; the zips then lie in dist/out
# The certificate "Developer ID Application" can only be made by the account's holder: Xcode > Settings > Accounts > Manage Certificates
set -euo pipefail
cd "$(dirname "$0")/.."
what="${1:-look}"; case "$what" in look|send) ;; *) sed -n 2,5p "$0"; exit 2 ;; esac
if [ -n "${APPS:-}" ]; then IFS=, read -ra apps <<< "$APPS"; else apps=("Oracle Desk" "Oracle One"); fi; out="$(mktemp -d)"; n=0
say() { if [ "$2" = 0 ]; then echo "ok    $1"; else echo "FAIL  $1"; n=$((n + 1)); fi; }
id="$(security find-identity -v -p codesigning | awk '/"Developer ID Application: /{print $2; exit}')"
with="$id"
if [ -z "$id" ]; then
  echo "FAIL  no certificate \"Developer ID Application\" in this key chain"; n=$((n + 1)); [ "$what" = look ] || exit 1
  with="$(security find-identity -v -p codesigning | awk '/"Apple Development: /{print $2; exit}')"
fi
[ "$what" = look ] || [ -n "${NOTARY:-}" ] || { echo "NOTARY says how to sign in, e.g. --keychain-profile NAME" >&2; exit 2; }
for a in "${apps[@]}"; do
  [ -d "dist/$a.app" ] || { say "dist/$a.app is there" 1; continue; }
  ditto "dist/$a.app" "$out/$a.app"; to="$out/$a.app"
  # everything that runs and lies inside is signed before what holds it
  while IFS= read -r f; do
    case "$(file -b "$f")" in *Mach-O*) [ "$f" = "$to/Contents/MacOS/$(plutil -extract CFBundleExecutable raw "$to/Contents/Info.plist")" ] || codesign --force --options runtime --timestamp --sign "${with:--}" "$f" ;; esac
  done < <(find "$to/Contents" -type f)
  codesign -d --entitlements - --xml "$to" 2> /dev/null > "$out/rights.plist" || true
  rights=(); [ ! -s "$out/rights.plist" ] || rights=(--entitlements "$out/rights.plist")
  ok=0; codesign --force --options runtime --timestamp ${rights[@]+"${rights[@]}"} --sign "${with:--}" "$to" 2> "$out/said" || ok=1; say "$a: signed" $ok; [ $ok = 0 ] || sed 's/^/        /' "$out/said"
  ok=0; codesign --verify --deep --strict "$to" 2> "$out/said" || ok=1; say "$a: the signature holds for all that is in it" $ok
  codesign -dvv "$to" > "$out/told" 2>&1 || true
  ok=0; grep -q 'flags=.*runtime' "$out/told" || ok=1; say "$a: hardened runtime" $ok
  ok=0; grep -q '^Timestamp=' "$out/told" || ok=1; say "$a: Apple's time is in the signature" $ok
  ok=0; if [ -s "$out/rights.plist" ] && grep -q 'get-task-allow' "$out/rights.plist"; then ok=1; fi; say "$a: no debugger may hold on to it" $ok
done
[ "$n" = 0 ] || { echo "$n stand in the way   $out"; exit 1; }
[ "$what" = send ] || { echo "nothing stands in the way   $out"; exit 0; }
mkdir -p dist/out
for a in "${apps[@]}"; do
  ditto -c -k --keepParent "$out/$a.app" "$out/$a.zip"
  # shellcheck disable=SC2086
  xcrun notarytool submit "$out/$a.zip" $NOTARY --wait --output-format json > "$out/answer.json"
  [ "$(plutil -extract status raw "$out/answer.json")" = Accepted ] || { echo "Apple said no to $a:"; cat "$out/answer.json"; exit 1; }
  xcrun stapler staple "$out/$a.app"; spctl --assess --type execute -v "$out/$a.app"
  ditto -c -k --keepParent "$out/$a.app" "dist/out/$a.zip"; echo "dist/out/$a.zip"
done
