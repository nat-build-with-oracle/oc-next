#!/bin/bash
# By hand, after every update of Claude Code or herdr: whether Oracle Discord (channel/APP.md) is right about the Claude Code that is installed here. The real one, in a herdr session and a home made up
# for this, with stand-ins for Discord (channel/test/discord.ts) and for the model (scripts/discord/model.py): no account, no token of anybody, nothing leaves this computer, no pointer, no focus.
# It proves that letters arrive and are answered word for word; that an empty field, half-written words, a turn, a question and a shell in the background are told apart, each beside a picture of the
# terminal; which line in permissions.allow lets the command of the app run; that @/some/file from Discord brings no file; and that /clear and /compact lose nothing.
#   swift build --scratch-path .build-discord --product OracleDiscord && scripts/discord-real.sh      about a minute; ends with the number of failures. It needs herdr, bun and claude
# EXE=… another build of the app. CLAUDE=… another Claude Code. KEEP=1 leaves the home and the screens there. ONLY="fern otter moth wren": only some of the four oracles, each with its own questions.
set -uo pipefail
cd "$(dirname "$0")/.."
export EXE="${EXE:-.build-discord/debug/OracleDiscord}" CLAUDE="${CLAUDE:-$(command -v claude)}"; [ "${EXE:0:1}" = / ] || EXE="$PWD/$EXE"
command -v herdr > /dev/null && command -v bun > /dev/null && [ -x "$CLAUDE" ] || { echo "it needs herdr, bun and claude" >&2; exit 2; }
out="$(mktemp -d /tmp/oc-dr.XXXXXX)" || exit 2
bun scripts/discord/real.ts "$out"; n=$?
echo "$n failed, $out"; [ -n "${KEEP:-}" ] || [ "$n" -gt 0 ] || find "$out" -delete
exit "$n"
