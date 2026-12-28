#!/bin/bash
# Proves Oracle Desk on made-up computers (Sources/OracleCore/Demo/DemoShell.swift): the real app, no network. On an iPad the same steps go through the
# door of Oracle One; scripts/far.sh asks that one.
#   swift build --scratch-path .build-one --product OracleDesk && scripts/desk.sh [DEVICE]      ends with the number of failures
# With a simulator's name also the iPad app, through the door of a Mac app on made-up computers (scripts/ios.sh build desk one; about two minutes more).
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
go pins "pin=Homekeeper;pin=Solis;wait=.3;desk;tree=$out/pins.tree;unpin=Homekeeper;wait=.2;note=less;desk"
go work "tree=$out/work.tree;press=At work;wait=.3;tree=$out/work2.tree"
# an AI works the app, over a socket of its own
export OC_NEXT_DESK_SOCK="$out/ai.sock"; go ai "wait=9;tree=$out/ai.tree;desk"; unset OC_NEXT_DESK_SOCK
tell() { OC_NEXT_DESK_SOCK="$out/ai.sock" "$exe" tell "$@"; echo "rc=$?"; }
{ for _ in $(seq 50); do [ -S "$out/ai.sock" ] && break; sleep 0.1; done; sleep 2; ls -l "$out/ai.sock" > "$out/sock"
  tell list > "$out/list"; tell pin homekeeper > "$out/pin"; tell pin harbor > "$out/many"; tell pin nobody > "$out/none"; tell show lantern@attic > "$out/show"; tell level x > "$out/level"
  tell new --on attic --oracle night-watch --first "Look after the harbour" > "$out/new"; tell new --on studio --oracle solis > "$out/new2"
  printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}' '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"desk_unpin","arguments":{"who":"homekeeper"}}}' | OC_NEXT_DESK_SOCK="$out/ai.sock" "$exe" mcp > "$out/mcp"; } &
go keys "key=cmd+n;wait=.8;type=ridge;wait=.3;tree=$out/keys1.tree;key=esc;wait=.3;desk"
wait
check() { if grep -Eq -- "$3" "$out/$2" && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1"; n=$((n + 1)); fi; }
check "it counts computers and sessions" all '^DESK 38 sessions on 4 computers, needs 1 works 7 done 16 free 14'
check "at first every computer shows its teams, folded" first.tree 'Button "river , 7 session"' 'Button "Beacon, finished'
check "a click opens one of them" team.tree 'Button "Beacon, finished' 'Button "Pigment, free'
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
check "who works is told on top, and first whoever waits" work.tree 'Button "Homekeeper, garden, waiting for you'
check "and can be put away" work2.tree 'Button "At work' 'Button "Harbor, studio, working'
check "a pin stands over the page" pins.tree 'Button "Solis, .*(working|free)' && check "in the order in which they came" pins 'PINS Homekeeper@garden Solis@'
awk '/^NOTE less/{on=1} on' "$out/pins" > "$out/pins2"; check "and goes again" pins2 'PINS Solis@' 'PINS Homekeeper'
check "only this account can open the socket" sock '^srw-------'
check "an AI reads who is there" list '"oracle":"Homekeeper","pinned":false,"state":"waiting"'
check "it pins somebody" pin 'pinned homekeeper@garden/studio'
check "a name that means several is refused, with all of them" many 'error.*harbor@attic/library .*harbor@studio/workshop'
grep -q 'rc=1' "$out/many" && grep -q 'rc=1' "$out/none" && grep -q 'rc=1' "$out/level" && echo ok > "$out/rc"; check "and a no is a no for a script, too" rc ok
check "it shows somebody" show 'showing lantern@attic/library'
check "it fills in a new session, and leaves the button to the person" new 'The person opens it, or not'
check "nothing was opened" ai '^DESK 38 sessions .* STEP choosing'
check "it does not disturb a page that is open" new2 'right now'
check "the same as tools" mcp 'unpinned homekeeper@garden/studio'
if [ $# -gt 0 ]; then
  port="${PORT:-4796}"; .build-one/debug/OracleOne --lang en --size 1000x700 --limit 170 --door "$port" --do "wait=160" > "$out/mac" 2>&1 & mac=$!
  for _ in $(seq 60); do curl -s -o /dev/null "http://127.0.0.1:$port/one/hello" && break; sleep 0.1; done
  scripts/ios.sh shot desk "$1" "$out/pad.png" "" --lang en --server "http://127.0.0.1:$port/?pair=stage" --do "until=listed;wait=1.5;desk;pin=Homekeeper;new=attic/river;wait=1;oracle=night;first=Good evening;go;shot=$out/ask.png;yes;wait=2.5;desk" > "$out/pad" 2>&1
  # with a finger: a tap on somebody, their chat in the other app, and the button that leads back. (No language is named: both have "Oracle Desk" in its words)
  scripts/ios.sh run one "$1" --server "http://127.0.0.1:$port/?pair=stage" > /dev/null 2>&1; sleep 3
  scripts/ios.sh tap desk "$1" "wait=3;tap=Homekeeper, garden;app=one;wait=1;tap=Oracle Desk;app=desk" --server "http://127.0.0.1:$port/?pair=stage" > "$out/hand" 2>&1; kill $mac 2> /dev/null
  check "the iPad has every session, through the Mac" pad '^DESK 9 sessions on 4 computers'
  check "and opens one there" pad '^DESK 10 sessions .* FRESH'
  check "and pins one" pad 'PINS Homekeeper@garden'
  check "a tap on somebody there opens Oracle One" hand '^one is in front'
  check "and its button leads back" hand '^desk is in front'
  s4=s%3A00000000-0000-4000-8000-000000000004
  scripts/ios.sh shot one "$1" "$out/back.png" "" --lang en --do "wait=2;url=oracle-one://chat/$s4?from=oracle-desk;wait=1.5;nav" > "$out/one" 2>&1
  check "a session opens in Oracle One by its address" one 'NAV chat=s:00000000-0000-4000-8000-000000000004'
fi
echo "$n failed, $out"
exit "$n"
