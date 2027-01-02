#!/bin/bash
# One table says what runs an oracle and what it can do: Sources/OracleCore/Reach/AgentKind.swift. Nothing else asks for an agent by its name, or the next kind would have to be put into twenty places again.
# What is allowed besides stands here, each with its reason and the number of its lines: fewer is fine, one more fails.   scripts/kinds.sh
set -uo pipefail
cd "$(dirname "$0")/.."
allowed() {
  case $1 in
    */Reach/AgentKind.swift|*/Demo/*) echo 999;; # the table, and the made-up computers, which play an agent
    */Reach/Sleeping.swift) echo 3;;             # #185: whom it looks for among the processes, and how somebody comes up again
    */Reach/Starting.swift) echo 1;;             # #186: what a new session starts
    *) echo 0;;
  esac
}
# (a file is read by what it is, and in Perl: `eq "codex"` there is the format of a file, and no agent)
all=$(grep -rnE '(==|!=|case|contains\(|hasPrefix\()[[:space:]]*"(claude|codex|omp|omx)"|--kind (claude|codex|omp)' Sources --include='*.swift') || true
bad=0
for f in $(printf '%s\n' "$all" | cut -d: -f1 | sort -u); do
  n=$(printf '%s\n' "$all" | grep -cF "$f:"); may=$(allowed "$f")
  [ "$n" -le "$may" ] || { bad=$((bad + 1)); echo "FAIL  $f asks $n times for an agent by its name, $may allowed: ask for what it can do, b.can(.sleeps)"; printf '%s\n' "$all" | grep -F "$f:" | cut -c1-200; }
done
[ $bad -gt 0 ] || echo "ok    nobody asks for an agent by its name outside the table"
exit $bad
