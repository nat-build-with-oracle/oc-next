#!/bin/bash
# When the line to its Mac is gone, a device does not know any more who works: 45 seconds later (AccountState.grace) nobody's ring turns, and once the Mac is back they turn again (FarReach.fallsSilent). A ring that
# turns is most of what the page costs (docs/heat.md). Oracle One on made-up computers is the Mac, Oracle Desk the device; the Mac is ended and started again.
#   for p in OracleOne OracleDesk; do swift build -c release --scratch-path .build-release --product $p; done; scripts/lost.sh        a minute and a quarter; ends with the number of failures
set -uo pipefail; cd "$(dirname "$0")/.."
one="${ONE:-.build-release/release/OracleOne}"; desk="${EXE:-.build-release/release/OracleDesk}"; port="${PORT:-4960}"; o="$(mktemp -d)"; bad=0; mac=; pad=
[ -x "$one" ] && [ -x "$desk" ] || { sed -n 4p "$0"; exit 2; }
trap 'kill $mac $pad 2> /dev/null; wait 2> /dev/null' EXIT; trap 'exit 130' INT TERM
check() { if [ "$2" = yes ]; then echo "ok    $1"; else echo "FAIL  $1   (${3:-})"; bad=$((bad + 1)); fi; }
opens() { "$one" --lang en --size 900x700 --limit 150 --door "$port" --do "wait=140" > "$o/mac" 2>&1 & mac=$!; for _ in $(seq 100); do curl -s -o /dev/null "http://127.0.0.1:$port/one/hello" && return; sleep 0.1; done; }
note() { for _ in $(seq "${2:-200}"); do grep -q "^NOTE $1" "$o/pad" && return; sleep 0.2; done; echo "FAIL  the device did not come to: $1"; bad=$((bad + 1)); }
look() { sed -nE 's/^RINGS ([0-9]+) move.*/\1/p' "$o/pad" | sed -n "$1p"; }
opens
OC_NEXT_DATA="$o/data" OC_NEXT_ONE_SOCK="$o/none.sock" "$desk" --lang en --size 1100x900 --limit 140 --plugins none --far "http://127.0.0.1:$port" --do "wait=1;settled;wait=2;rings=turn;note=there;wait=10;rings;note=soon;wait=43;rings;tree=$o/late.tree;note=late;wait=14;rings=turn;note=back" > "$o/pad" 2>&1 & pad=$!
note there; kill "$mac"; wait "$mac" 2> /dev/null; note soon; note late 300; opens; note back 200
a="$(look 1)"; b="$(look 2)"; c="$(look 3)"; d="$(look 4)"
check "with a line the marks of those at work turn: ${a:-none}" "$([ "${a:-0}" -gt 0 ] && echo yes)" "no look"
check "a few seconds without one change nothing: ${b:-none}" "$([ "${b:-0}" = "${a:-x}" ] && echo yes)" "$b, not $a"
check "after 45 s none turns" "$([ "${c:-x}" = 0 ] && echo yes)" "${c:-no look} still turn"
check "the Mac is back, and they turn again: ${d:-none}" "$([ "${d:-0}" -gt 0 ] && echo yes)" "${d:-no look}"
[ $bad = 0 ] && echo "all of it" || echo "$bad failed, $o"; exit $bad
