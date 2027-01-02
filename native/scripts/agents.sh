#!/bin/bash
# Proves that an oracle in omx (oh-my-codex, over the Codex CLI) or in omp (oh-my-pi) is one like any other: the real Oracle One, the real herdr and the real omx and omp, in a home of their own, with a
# stand-in for the model (scripts/real/model.ts). No account; none of your oracles is touched, nothing is installed, nothing leaves this computer. What is not there is left out, and that is said.
# Worth a run after every update of omx, Codex, omp or herdr. What was found out by hand: docs/plan-other-agents.md
#   swift build --scratch-path .build-one --product OracleOne && scripts/agents.sh      ends with the number of failures
# Nine lanes side by side, about two minutes: what is read and sent, what it asks, and sleep and waking. ONLY="omp", or some of them: "omx-asks omx-rest" (real/agents.ts). KEEP=1 leaves its home there.
# OMP=/where/it/is/bin/omp takes an omp that is not in the path, and HERDR=/another/herdr another herdr
set -uo pipefail
cd "$(dirname "$0")/.."
for x in bun herdr; do command -v $x > /dev/null || { echo "$x is not there" >&2; exit 2; }; done
exe="${EXE:-.build-one/debug/OracleOne}"; case "$exe" in /*) ;; *) exe="$PWD/$exe";; esac
out="$(mktemp -d /tmp/oc-agents.XXXXXX)" || exit 2
EXE="$exe" OMP="${OMP:-$(command -v omp)}" bun scripts/real/agents.ts "$out"; n=$?
# (omp writes a last thing down while it ends)
if [ "$n" = 0 ] && [ -z "${KEEP:-}" ]; then rm -r "$out" 2> /dev/null || { sleep 2; rm -r "$out"; }; else echo "kept: $out"; fi
exit "$n"
