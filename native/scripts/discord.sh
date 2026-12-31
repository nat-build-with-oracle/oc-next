#!/bin/bash
# Proves Oracle Discord (channel/APP.md) without Discord, without an account and without a token of anybody: the real app, the gateway as it is, the real herdr in homes made up for this, with
# stand-ins for Discord (channel/test/discord.ts) and for Claude Code (scripts/sleep/claude.py). It moves no pointer and takes no focus. No oracle, pane or key chain of yours is touched.
#   swift build --scratch-path .build-discord --product OracleDiscord && scripts/discord.sh      about a minute; ends with the number of failures
# EXE=… another build of the app. KEEP=1 leaves the homes there. ONLY=work|restart|sleep runs one of the three, which else run side by side.
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-discord/debug/OracleDiscord}"; [ "${exe:0:1}" = / ] || exe="$PWD/$exe"
command -v herdr > /dev/null && command -v bun > /dev/null || { echo "it needs herdr and bun" >&2; exit 2; }
out="$(mktemp -d /tmp/oc-dc.XXXXXX)" || exit 2
"$exe" rules > "$out/rules"; n=$?; grep -v '^ok' "$out/rules" | sed 's/^/rules: /'
all=(); for c in ${ONLY:-work restart sleep}; do EXE="$exe" bun scripts/discord/check.ts "$c" "$out/$c" > "$out/$c.txt" 2>&1 & all+=("$c:$!"); done
for x in ${all[@]+"${all[@]}"}; do wait "${x#*:}"; k=$?; n=$((n + k)); echo "── ${x%:*}"; cat "$out/${x%:*}.txt"; done
echo "$n failed, $out"; [ -n "${KEEP:-}" ] || [ "$n" -gt 0 ] || find "$out" -delete
exit "$n"
