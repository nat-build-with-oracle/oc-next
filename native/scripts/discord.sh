#!/bin/bash
# Proves Oracle Discord (channel/APP.md) without Discord, without an account and without a token of anybody: the real app, the gateway as it is, the real herdr in homes made up for this, with
# stand-ins for Discord (channel/test/discord.ts) and for Claude Code (scripts/sleep/claude.py). It moves no pointer and takes no focus. No oracle, pane or key chain of yours is touched.
#   swift build --scratch-path .build-discord --product OracleDiscord && scripts/discord.sh      three or four minutes; ends with the number of failures
# EXE=… another build of the app. KEEP=1 leaves the homes there. ONLY=work|restart|sleep|field|buttons|lines|lost|two|kept runs one of the nine. Else they run three at a time.
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-discord/debug/OracleDiscord}"; [ "${exe:0:1}" = / ] || exe="$PWD/$exe"
command -v herdr > /dev/null && command -v bun > /dev/null || { echo "it needs herdr and bun" >&2; exit 2; }
out="$(mktemp -d /tmp/oc-dc.XXXXXX)" || exit 2
"$exe" rules > "$out/rules"; n=$?; grep -v '^ok' "$out/rules" | sed 's/^/rules: /'
round() { # three apps at once and no more: a loaded computer makes a check wait for longer than it does
  local c f x k all=()
  for c in "$@"; do case "$c" in field|buttons|lines) f=harder;; lost|two|kept) f=rarer;; *) f=check;; esac; EXE="$exe" bun "scripts/discord/$f.ts" "$c" "$out/$c" > "$out/$c.txt" 2>&1 & all+=("$c:$!"); done
  for x in "${all[@]}"; do wait "${x#*:}"; k=$?; n=$((n + k)); echo "── ${x%:*}"; cat "$out/${x%:*}.txt"; done
}
if [ -n "${ONLY:-}" ]; then round $ONLY; else round work restart sleep; round field buttons lines; round lost two kept; fi
echo "$n failed, $out"; [ -n "${KEEP:-}" ] || [ "$n" -gt 0 ] || find "$out" -delete
exit "$n"
