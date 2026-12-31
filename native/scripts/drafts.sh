#!/bin/bash
# Proves that a message goes alone into a terminal in whose field somebody has begun to write, and that those words stand there again (Scripts.look, free and back in OracleCore):
# the real Oracle One, the real herdr and the real Claude Code, in a home of their own, with a small stand-in for the model (scripts/real/asks.py). No account; none of your
# oracles is touched, nothing is seen, nothing leaves this computer. Worth a run after every update of Claude Code or herdr.
#   swift build --scratch-path .build-one --product OracleOne && scripts/drafts.sh      about a minute, ends with the number of failures. ONLY="words dialog", KEEP=1 leaves its home
set -uo pipefail
cd "$(dirname "$0")/.."
for x in bun herdr claude python3; do command -v $x > /dev/null || { echo "$x is not there" >&2; exit 2; }; done
exe="${EXE:-.build-one/debug/OracleOne}"; case "$exe" in /*) ;; *) exe="$PWD/$exe";; esac
out="$(mktemp -d /tmp/oc-drafts.XXXXXX)" || exit 2
EXE="$exe" CLAUDE="$(command -v claude)" bun scripts/real/drafts.ts "$out"; n=$?
if [ "$n" = 0 ] && [ -z "${KEEP:-}" ]; then rm -r "$out"; else echo "kept: $out"; fi
exit "$n"
