#!/bin/bash
# Proves that two who answer the same question at the same moment do not answer for each other (Scripts.alone and Reach.choose in OracleCore): a Mac and an iPad, or two people. Two apps beside one Claude
# Code, each with a data folder of its own, 0 to 150 ms apart. What it hears is what the one chose who was not told of a failure; the other one is told that nothing was sent; a second yes never answers the
# question that comes after; an Esc that comes too late never stops the work; and whoever was refused sees the very same question when it is asked again. The real Oracle Desk and Oracle One, the real herdr
# and the real Claude Code, in a home of their own, with a small stand-in for the model (scripts/real/asks.py). No account; none of your oracles is touched, nothing is seen, nothing leaves this computer.
# Worth a run after every update of Claude Code or herdr.
#   EXE=…/OracleDesk scripts/both.sh      a minute and a half, ends with the number of failures. ONE=…/OracleOne when it does not lie beside that one: it has the door for the iPad, and it cancels
#   APART="0 10 -20" so many ms, a round for each. SLOW=0.3 a slow herdr: every look is so many seconds old. ONLY="one two esc", KEEP=1 leaves its home
set -uo pipefail
cd "$(dirname "$0")/.."
for x in bun herdr claude python3; do type -P $x > /dev/null || { echo "$x is not there" >&2; exit 2; }; done
exe="${EXE:-.build-release/release/OracleDesk}"; case "$exe" in /*) ;; *) exe="$PWD/$exe";; esac
one="${ONE:-$(dirname "$exe")/OracleOne}"; case "$one" in /*) ;; *) one="$PWD/$one";; esac; [ -x "$one" ] || one=
out="$(mktemp -d /tmp/oc-both.XXXXXX)" || exit 2
EXE="$exe" ONE="$one" CLAUDE="$(type -P claude)" bun scripts/real/both.ts "$out"; n=$?
if [ "$n" = 0 ] && [ -z "${KEEP:-}" ]; then rm -r "$out"; else echo "kept: $out"; fi
exit "$n"
