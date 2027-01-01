#!/bin/bash
# Proves that somebody gets another model and thinks harder out of Oracle Desk and out of Oracle One (OracleCore/Reach/Minds.swift), for this one alone: the real apps, the real herdr and the real Claude
# Code, in a home of their own, with a small stand-in for the model (scripts/real/asks.py). At the end Oracle One in the place of an iPad, through the door of another one. No account; none of your oracles
# is touched, nothing is seen, nothing leaves this computer. Worth a run after every update of Claude Code: it reads the list that /model brings up.
#   EXE=…/OracleDesk ONE=…/OracleOne scripts/minds.sh      a minute and a half, ends with the number of failures. KEEP=1 leaves its home
set -uo pipefail
cd "$(dirname "$0")/.."
for x in bun herdr claude python3; do type -P $x > /dev/null || { echo "$x is not there" >&2; exit 2; }; done
exe="${EXE:-.build-release/release/OracleDesk}"; case "$exe" in /*) ;; *) exe="$PWD/$exe";; esac; one="${ONE:-$(dirname "$exe")/OracleOne}"; case "$one" in /*) ;; *) one="$PWD/$one";; esac
for x in "$exe" "$one"; do [ -x "$x" ] || { echo "$x is not there" >&2; exit 2; }; done
out="$(mktemp -d /tmp/oc-minds.XXXXXX)" || exit 2
EXE="$exe" ONE="$one" CLAUDE="$(type -P claude)" bun scripts/real/minds.ts "$out"; n=$?
if [ "$n" = 0 ] && [ -z "${KEEP:-}" ]; then rm -r "$out"; else echo "kept: $out"; fi
exit "$n"
