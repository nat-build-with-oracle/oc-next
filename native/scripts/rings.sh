#!/bin/bash
# rings.sh: on a Mac the marks of those at work stand still within a second once Reduce Motion is switched on, and turn again once it is off (OracleKit/Mac/Motion.swift). In both apps, on
# made-up computers. Only the app is told so, in the way macOS tells it: the setting of this Mac stays as it is. EXE=…/OracleDesk scripts/rings.sh      ends with the number of failures
set -u; cd "$(dirname "$0")/.."; exe="${EXE:-$PWD/.build-release/release/OracleDesk}"; one="${ONE:-$(dirname "$exe")/OracleOne}"; o="$(mktemp -d)"; bad=0
check() { if [ "$2" = yes ]; then echo "ok    $1"; else echo "FAIL  $1   ($2)"; bad=$((bad + 1)); fi; }
# the Nth look of a run: how many move, have an order to, stand, are other ones than before, and how long after the switch it began
look() { sed -nE 's/^RINGS ([0-9]+) move, ([0-9]+) told to, ([0-9]+) stand, ([0-9]+) new, ([0-9]+) ms .*/\1 \2 \3 \4 \5/p' "$o/$1" | sed -n "$2p"; }
app() { # NAME, WHICH, the steps until somebody is at work there
  OC_NEXT_DATA="$o/$1.data" OC_NEXT_ONE_SOCK="$o/$1.sock" "$2" --lang en --size 1100x900 --limit 90 --plugins none --do "$3;motion=full;rings=turn;motion=less;rings=still;motion=full;rings=turn;motion=full;rings" > "$o/$1" 2>&1
  local a b c d; a="$(look "$1" 1)"; b="$(look "$1" 2)"; c="$(look "$1" 3)"; d="$(look "$1" 4)"
  check "$1: the marks of those at work turn" "$(awk '{ print ($1 > 0 && $2 == $1) ? "yes" : $0 }' <<< "${a:-no look}")"
  check "  Reduce Motion on, and all of them stand still, within a second" "$(awk '{ print ($6 == 0 && $7 == 0 && $8 == $1 + $3 && $10 <= 1000) ? "yes" : $0 }' <<< "${a:-no look} ${b:-no look}")"
  check "  off, and as many turn again" "$(awk '{ print ($6 == $1 && $7 == $1 && $8 == $3 && $10 <= 1000) ? "yes" : $0 }' <<< "${a:-no look} ${c:-no look}")"
  check "  told of something else that was set there, none of them begins anew" "$(awk '{ print ($6 == $1 && $9 == 0) ? "yes" : $0 }' <<< "${a:-no look} ${d:-no look}")"
  echo "      $(/usr/bin/grep '^RINGS' "$o/$1" | cut -c7- | tr '\n' ';')"
}
app "Oracle Desk" "$exe" settled; app "Oracle One" "$one" "until=listed;wait=1"
[ $bad = 0 ] && echo "all of it" || echo "$bad failed, $o"; exit $bad
