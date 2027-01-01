#!/bin/bash
# With Oracle One and Oracle Desk both open each other computer is asked about as often as with one of them, and Oracle Desk goes on by itself when One has ended or stands still (issue #132,
# Sources/OracleCore/Reach/Overheard.swift). First the rules, one by one; then the two real apps on made-up computers that count each look. Nothing is asked of a real computer.
#   for p in ShareTry OracleOne OracleDesk; do swift build --product $p; done; scripts/looks.sh        two minutes and a half; ends with the number of failures
# BIN= where the three are. SPAN= seconds of each count
set -uo pipefail; cd "$(dirname "$0")/.."
bin="${BIN:-.build/debug}"; span="${SPAN:-24}"; o="$(mktemp -d)"; bad=0; one=; desk=
for x in ShareTry OracleOne OracleDesk; do [ -x "$bin/$x" ] || { sed -n 4p "$0"; exit 2; }; done
trap 'kill -CONT $one 2> /dev/null; kill $one $desk 2> /dev/null; wait 2> /dev/null' EXIT; trap 'exit 130' INT TERM
check() { if [ "$2" = yes ]; then echo "ok    $1"; else echo "FAIL  $1   (${3:-})"; bad=$((bad + 1)); fi; }
now() { perl -MTime::HiRes=time -e 'printf "%.2f\n", time'; }
# APP FROM TO: how many looks at other computers it began between these two; with "here", at its own account
looks() { awk -v a="$2" -v b="$3" -v w="${4:-other}" '$1 >= a && $1 < b && (($2 == "here") == (w == "here")) { n++ } END { print n + 0 }' "$o/$1.looks"; }
# APP FROM: seconds until it looks at another computer itself
until_looks() { local t; for _ in $(seq 150); do t="$(awk -v a="$2" '$1 >= a && $2 != "here" { printf "%.1f", $1 - a; exit }' "$o/$1.looks")"; [ -n "$t" ] && { echo "$t"; return; }; sleep 0.2; done; echo none; }
less() { [ "$1" != none ] && awk -v a="$1" -v b="$2" 'BEGIN { print (a < b) ? "yes" : "no" }'; }
app() { local n="$1" x="$2"; shift 2; OC_NEXT_DATA="$o/data" OC_NEXT_ONE_SOCK="$o/one.sock" OC_NEXT_DESK_SOCK="$o/desk.sock" "$bin/$x" --lang en --size 900x700 --limit 400 --looks "$o/$n.looks" "$@" > "$o/$n" 2>&1 & }
opens_one() { : > "$o/one.looks"; app one OracleOne --do "wait=390"; one=$!; for _ in $(seq 100); do [ -s "$o/one.looks" ] && return; sleep 0.1; done; }
there() { for _ in $(seq 150); do grep -q '^NOTE there' "$o/desk" && return; sleep 0.2; done; echo "FAIL  Oracle Desk did not begin"; tail -3 "$o/desk"; exit 1; }
counts() { local from; from="$(now)"; sleep "$span"; A="$(looks one "$from" "$(now)")"; B="$(looks desk "$from" "$(now)")"; H="$(looks desk "$from" "$(now)" here)"; }

"$bin/ShareTry" --looks > "$o/rules" 2>&1; n=$?; grep -E '^(ok|FAIL|──)' "$o/rules"; bad=$((bad + n))
[ "$n" = 0 ] || tail -3 "$o/rules"
echo; echo "── the two apps, $span seconds each, two other computers that answer (and one that never does, which is not counted), a look every four seconds"
# two in each round, and one round may fall outside
least=$(((span / 4 - 1) * 2))
mkdir -p "$o/data"; : > "$o/one.looks"
# (behind another window Oracle Desk looks once a minute: here it shall look as it does in front of somebody)
app desk OracleDesk --do "settled;paces=4;note=there;wait=5;paces=4;wait=380"; desk=$!; there; sleep 6
counts; alone="$B"; check "Oracle Desk alone asks: $B looks" "$([ "$B" -ge $least ] && echo yes)" "$B"
opens_one; sleep 9
counts; check "both open: One $A, Desk $B, together $((A + B)) (Desk alone: $alone)" "$([ "$A" -ge $least ] && [ "$B" -le 1 ] && [ $((A + B)) -le $((alone + 2)) ] && echo yes)" "$A and $B"
check "its own account Oracle Desk goes on looking at itself: $H" "$([ "$H" -ge $((span / 4 - 2)) ] && echo yes)" "$H"
t="$(now)"; kill "$one"; wait "$one" 2> /dev/null; s="$(until_looks desk "$t")"
check "One is quit: Oracle Desk asks itself after $s s" "$(less "$s" 5.5)" "$s"
counts; check "  and goes on as alone: $B looks" "$([ "$B" -ge $least ] && echo yes)" "$B"
opens_one; sleep 9; counts; check "One is back: Desk $B" "$([ "$A" -gt 0 ] && [ "$B" -le 1 ] && echo yes)" "$A and $B"
t="$(now)"; kill -STOP "$one"; s="$(until_looks desk "$t")"
check "One stands still, its last looks grow old: Oracle Desk asks itself after $s s" "$(less "$s" 20)" "$s"
kill -CONT "$one"; kill "$desk"; wait "$desk" 2> /dev/null; sleep 14
t="$(find "$o/data/looks" -type f ! -name reader -exec stat -f %m {} + | sort -n | tail -1)"; sleep 9
check "Oracle Desk is closed: One writes nothing any more" "$([ -n "$t" ] && [ "$t" = "$(find "$o/data/looks" -type f ! -name reader -exec stat -f %m {} + | sort -n | tail -1)" ] && echo yes)" "it still writes"
[ $bad = 0 ] && echo "all of it" || echo "$bad failed, $o"; exit $bad
