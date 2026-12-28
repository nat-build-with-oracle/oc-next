#!/bin/bash
# Proves Oracle Desk on made-up computers (Sources/OracleCore/Demo/DemoShell.swift): the real app, no network. On an iPad the same steps go through the
# door of Oracle One; scripts/far.sh asks that one.
#   swift build --scratch-path .build-one --product OracleDesk && scripts/desk.sh [DEVICE]      ends with the number of failures
# With a simulator's name also the iPad app, through the door of a Mac app on made-up computers (scripts/ios.sh build desk one; about a minute more).
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-one/debug/OracleDesk}"; out="$(mktemp -d)"; n=0
go() { "$exe" --lang en --size 760x900 --limit 40 --do "wait=2;$2" > "$out/$1" 2>&1 & }
go all "desk;tree=$out/first.tree;press=library;wait=.3;tree=$out/team.tree;level=sessions;wait=.3;tree=$out/all.tree"
go fold "press=Computers;wait=.3;desk;press=garden, 2 teams;wait=.3;tree=$out/fold.tree;press=Session;wait=.3;tree=$out/fold2.tree"
go find "new=attic/library;wait=.6;oracle=night;desk;tree=$out/find.tree"
go trust "new=attic/library;wait=.6;oracle=night;first=Say hello;go;desk;tree=$out/trust.tree;yes;wait=1.4;desk"
go no "new=attic/library;wait=.6;oracle=night;go;no;desk;leave;wait=1.2;note=after;desk"
go known "new=garden/spare;wait=.6;oracle=homekeeper;first=What is left from last night?;go;wait=1.4;desk"
go same "new=attic;wait=.8;oracle=solis;computer=studio;wait=.8;desk;tree=$out/same.tree"
go keys "key=cmd+n;wait=.8;type=ridge;wait=.3;tree=$out/keys1.tree;key=esc;wait=.3;desk"
wait
check() { if grep -Eq -- "$3" "$out/$2" && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1"; n=$((n + 1)); fi; }
check "it counts computers and sessions" all '^DESK 38 sessions on 4 computers, needs 1 works 7 done 16 free 14'
check "at first every computer shows its teams, folded" first.tree 'Button "river , 7 session"' 'Button "Homekeeper'
check "a click opens one of them" team.tree 'Button "Harbor, working' 'Button "Homekeeper'
check "and one level further everybody is there" all.tree 'Button "Homekeeper, waiting for you'
check "with what it is about" all.tree 'Button "Harbor, working, Translating the oven'
check "a computer that does not answer says why" all 'barn lost: ssh: connect to host barn port 22'
check "folded, the computers alone are left" fold.tree 'Button "attic, 3 teams, 20 session"' 'Button "library'
check "and one of them unfolds by itself" fold.tree 'Button "studio ada, 2 session"' 'Button "library'
check "the switch brings all of them back" fold2.tree 'Button "Homekeeper, waiting for you'
check "a new session begins with the computer it was asked for" find.tree 'Open on attic'
check "a folder Claude Code was never in is asked about, and not answered for the person" trust.tree 'Yes, go on'
check "after a yes it is there, at work on its first task" trust 'DESK 39 sessions .*works 8 .* FRESH'
check "and stands in that herdr session" trust 'library kim 12 open: .*Night Watch/works'
check "after a no nothing is left behind" no 'STEP choosing'
awk '/^NOTE after/{on=1} on' "$out/no" > "$out/no2"; check "not in the list either" no2 '^DESK 38 sessions'
check "a herdr session without anybody can be chosen" known 'spare ada 1 open: Homekeeper/works'
check "another computer keeps the oracle that was chosen" same.tree 'demo-co/solis-oracle' 'Find an oracle'
check "Cmd-N opens the page, Esc leaves it" keys '^DESK 38 sessions on 4 computers, needs 1 works 7 done 16 free 14$'
if [ $# -gt 0 ]; then
  port="${PORT:-4796}"; .build-one/debug/OracleOne --lang en --size 1000x700 --limit 170 --door "$port" --do "wait=160" > "$out/mac" 2>&1 & mac=$!
  for _ in $(seq 60); do curl -s -o /dev/null "http://127.0.0.1:$port/one/hello" && break; sleep 0.1; done
  scripts/ios.sh shot desk "$1" "$out/pad.png" "" --lang en --server "http://127.0.0.1:$port/?pair=stage" --do "until=listed;wait=1.5;desk;new=attic/river;wait=1;oracle=night;first=Good evening;go;shot=$out/ask.png;yes;wait=2.5;desk" > "$out/pad" 2>&1; kill $mac 2> /dev/null
  check "the iPad has every session, through the Mac" pad '^DESK 9 sessions on 4 computers'
  check "and opens one there" pad '^DESK 10 sessions .* FRESH'
  s4=s%3A00000000-0000-4000-8000-000000000004
  scripts/ios.sh shot one "$1" "$out/back.png" "" --lang en --do "wait=2;url=oracle-one://chat/$s4?from=oracle-desk;wait=1.5;nav" > "$out/one" 2>&1
  check "a session opens in Oracle One by its address" one 'NAV chat=s:00000000-0000-4000-8000-000000000004'
fi
echo "$n failed, $out"
exit "$n"
