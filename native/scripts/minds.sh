#!/bin/bash
# Proves that somebody gets another model and thinks harder out of Oracle Desk (OracleCore/Reach/Minds.swift), for this one alone: the real Oracle Desk, the real herdr and the real Claude Code, in a home
# of their own, with a small stand-in for the model (scripts/real/asks.py). No account; none of your oracles is touched, nothing is seen, nothing leaves this computer. Worth a run after every update of
# Claude Code: it reads the list that /model brings up.
#   EXE=…/OracleDesk scripts/minds.sh      about a minute, ends with the number of failures. KEEP=1 leaves its home
set -uo pipefail
cd "$(dirname "$0")/.."
for x in bun herdr claude python3; do type -P $x > /dev/null || { echo "$x is not there" >&2; exit 2; }; done
exe="${EXE:-.build-release/release/OracleDesk}"; case "$exe" in /*) ;; *) exe="$PWD/$exe";; esac
out="$(mktemp -d /tmp/oc-minds.XXXXXX)" || exit 2
EXE="$exe" CLAUDE="$(type -P claude)" bun scripts/real/minds.ts "$out"; n=$?
if [ "$n" = 0 ] && [ -z "${KEEP:-}" ]; then rm -r "$out"; else echo "kept: $out"; fi
exit "$n"
