#!/bin/bash
# Proves Oracle One on made-up computers (Sources/OracleCore/Demo/DemoShell.swift): the real app, the real scripts' answers, no network.
#   swift build --scratch-path .build-one --product OracleOne && scripts/reach.sh      ends with the number of failures
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-one/debug/OracleOne}"; out="$(mktemp -d)"
s() { printf 's:00000000-0000-4000-8000-%012d' "$1"; }
go() { "$exe" --lang en --size 1240x800 --limit 40 --do "$2;tree=$out/$1.tree" > "$out/$1" 2>&1 & }
go list "open=$(s 1);wait=2"
go send "open=$(s 4);wait=2;type=Is the camera on?;key=return;wait=.6;until=answered;wait=1;dump;open=$(s 5);wait=1;dump"
go ask "open=$(s 6);until=ask;wait=1;dump;key=2;wait=5;dump"
go find "wait=2;search=river-oracle;wait=1"
go place "wait=2;team=garden;wait=1"
go twin "open=$(s 7);panel=details;wait=2"
go long "open=$(s 4);wait=2;draft=' && touch /tmp/no \$(id) \`id\`;send;wait=4;dump"
wait
n=0
# the second chat of that run alone
awk '/^DUMP/{d++} d==2' "$out/send" > "$out/other"
check() { if grep -Eq -- "$3" "$out/$2" && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1"; n=$((n + 1)); fi; }
check "one row for an oracle in three places" list.tree 'Button "Solis, studio attic garden'
check "a tab for each place" list.tree 'Button "garden move-db free"'
check "the text field names the place" list.tree 'To Solis at studio · home'
check "a computer that does not answer says why" list.tree 'barn kim: no answer \(ssh: connect'
check "what one waits for stands on top" list.tree 'Homekeeper, garden, waiting for you'
check "a message is typed into that body and answered there" send 'I am at kim@attic.example, in river'
check "the same oracle in the other place heard nothing of it" other 'sends a picture every 5 minutes' 'Is the camera on'
check "a terminal's question becomes a card" ask 'ASK menu:.*What goes up first'
check "and a key answers it" ask 'done as you chose'
check "search finds by repo and shows nobody else" find.tree 'Button "River' 'Button "Solis,'
check "a computer in the rail shows only who lives there" place.tree 'Button "Homekeeper' 'Button "Petkeeper'
check "one conversation in two panes is marked" twin.tree 'open in two places'
check "quotes and dollar signs arrive as they were typed" long "me sent .*' && touch /tmp/no \\\$\(id\) \`id\`"
echo "$n failed, $out"
exit "$n"
