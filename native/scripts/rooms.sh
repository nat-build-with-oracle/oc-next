#!/bin/bash
# Rooms in Oracle Desk: who sits together in herdr stands together in the app, side by side, and hears one word. On made-up computers, without a mouse. After a release build:   scripts/rooms.sh
# EXE= another binary. Eight runs at the same time, about 20 seconds
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-release/release/OracleDesk}"; out="$(mktemp -d)"; n=0; bad=0
go() { local name="$1" steps="$2"; shift 2; (env "$@" OC_NEXT_DATA="$out/$name.data" perl -e 'alarm 60; exec @ARGV' "$exe" --lang en --look dark --size 1000x900 --do "settled;$steps;wait=.1" > "$out/$name" 2>&1) & }
check() { n=$((n + 1)); if grep -qE -- "$3" "$out/$2" && { [ -z "${4:-}" ] || ! grep -qE -- "$4" "$out/$2"; }; then echo "ok   $1"; else echo "NOT  $1"; grep -E 'ROOM|SEATS|STAGE' "$out/$2" | head -5; bad=$((bad + 1)); fi; }
R=OC_NEXT_ROOM=1
go none "rooms"
go page "rooms;tree=$out/page.tree" $R
go in "room=evening;wait=2;rooms;tree=$out/in.tree" $R
go say "room=evening;wait=2;rooms;note=said;roomsay=Good night;wait=6;rooms" $R
go one "room=evening;wait=2;roomout=Kettle;rooms;roomsay=Only you three;wait=6;rooms" $R
go command "room=evening;wait=2;roomsay=/recap;rooms;note=again;roomsay=/recap;wait=1;rooms" $R
go out "room=evening;wait=1;room=;wait=.3;note=out;rooms" $R
go night "room=evening;wait=2;roomsleep;wait=6;rooms;note=morning;roomwake;wait=1.5;rooms" $R
wait
check "who sits alone is no room" none '^ROOM none$'
check "four in one space of herdr are one, in the order of their panes" page '^ROOM evening-table on [a-z]+: Atlas done, Kettle done, Lantern works, Harbor free$' 'ROOM none'
check "it stands on the page with its name" page.tree 'Room evening-table, Atlas, Kettle, Lantern, Harbor'
check "inside everybody has a seat, and what was said is read" in '^SEATS evening-table: Atlas read [2-9], Kettle read [2-9], Lantern read [2-9], Harbor read [2-9] [|] hear it: Atlas, Kettle, Lantern, Harbor$'
check "with one field for all of them" in.tree 'Say it to the whole room'
check "a word goes to everybody" say '^SEATS evening-table: Atlas read ([4-9]|3)' && check "and each one of them has it" say 'Harbor read ([4-9]|3) [|] hear it'
check "one that is left out does not hear it" one 'hear it: Atlas, Lantern, Harbor$'
check "and has nothing new" one '^SEATS evening-table: Atlas read ([4-9]|3), Kettle read 2,'
check "a command waits for the second press" command 'Harbor read 2 [|] hear it: .*[|] asked$'
check "out of the room there are no seats" out '^NOTE out|^ROOM evening-table' 'SEATS evening-table'
check "whoever is free of them goes to sleep, keeps the seat, and the room its name" night '^ROOM evening-table on [a-z]+: Lantern works, Atlas asleep, Kettle asleep, Harbor asleep$'
check "together they are awake again, in one room, and it is called as before" night '^ROOM evening-table on [a-z]+: ([A-Z][a-z]+ (free|works|done)(, )?){4}$'
echo "$n checks, $bad failed"; [ "$bad" = 0 ]
