#!/bin/bash
# The line with the speed in Oracle Desk (Sources/OracleKit/Speed.swift), where a sideways swipe leads, and pictures that are here already, on made-up computers. After a release build of both apps:
#   scripts/speed.sh        EXE= and ONE= other binaries. Four runs at the same time, about 20 seconds; ends with the number of failures
set -uo pipefail
cd "$(dirname "$0")/.."
desk="${EXE:-.build-release/release/OracleDesk}"; one="${ONE:-.build-release/release/OracleOne}"; out="$(mktemp -d)"; n=0; bad=0
check() { n=$((n + 1)); if grep -qE -- "$3" "$out/$2" 2> /dev/null && { [ -z "${4:-}" ] || ! grep -qE -- "$4" "$out/$2"; }; then echo "ok   $1"; else echo "NOT  $1"; grep -vE '^$|PRESSED' "$out/$2" 2> /dev/null | tail -3 | cut -c1-220; bad=$((bad + 1)); fi; }
go() { local exe="$1" f="$2" lang="$3"; (OC_NEXT_DATA="$out/$f.data" perl -e 'alarm 60; exec @ARGV' "$exe" --lang "$lang" --size 1000x900 --limit 50 --do "$4;wait=.1" > "$out/$f" 2>&1) & }
go "$desk" on en "settled;speedline;tree=$out/off.tree;speedline=on;wait=3.4;speedline;tree=$out/on.tree;speedline=off;wait=.4;tree=$out/again.tree"
go "$desk" thai th "settled;speedline=on;wait=2.5;speedline"
go "$desk" swipe en "settled;swipe=tabs;swipe=off;swipe=places"
# (a picture from the disk of a computer: its step opened, closed, and opened again)
s7="s:00000000-0000-4000-8000-000000000007"
go "$one" shots en "open=$s7;wait=1.5;steps;wait=.4;press=Read sketch.png;press=Ran render --draft 2;wait=1.4;tree=$out/shots1.tree;asked;press=Ran render --draft 2;wait=.4;press=Ran render --draft 2;wait=.15;tree=$out/shots2.tree;wait=1;asked"
wait
check "nobody asked for it: there is no line" on '^SPEEDLINE off$' && check "  and none on the page" off.tree '^' 'fps'
check "switched on it says pictures a second, processor, memory and network" on '^SPEEDLINE [0-9]+/[0-9]+ fps.* [|] CPU [0-9.]+% [|] [1-9][0-9]* MB [|] net [0-9]+× ' && check "  over the page" on.tree ' fps.*, CPU [0-9]'
check "  off again it is gone" again.tree '^' ' fps.*, CPU [0-9]'
check "in Thai, too" thai '^SPEEDLINE .*fps.*เน็ต [0-9]+ ครั้ง'
check "a sideways swipe leads where the person says" swipe '^SWIPE tabs$' && check "  or nowhere" swipe '^SWIPE off$' && check "  and to the next worktree" swipe '^SWIPE places$'
check "a picture on a disk is fetched once" shots '^ASKED 1$' 'ASKED [2-9]' && check "  and stands there" shots1.tree 'Look at two.png'
check "opened again it stands there at once, without a ring" shots2.tree 'Look at two.png' 'Loading two.png'
echo "$n checks, $bad failed"; exit $bad
