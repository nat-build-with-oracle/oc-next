#!/bin/bash
# Rooms in Oracle Desk: who sits together in herdr stands together in the app, side by side, and hears one word. On made-up computers, without a mouse. After a release build:   scripts/rooms.sh
# EXE= another binary. Nineteen runs at the same time, about 30 seconds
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
go pack "tree=$out/pack0.tree;room=evening;wait=1;roomsay=Good night;room=;wait=.7;tree=$out/pack.tree;press=Room evening-table, 4 working;wait=.6;rooms" $R
sips -s format png /System/Library/CoreServices/DefaultDesktop.heic --resampleWidth 300 --out "$out/a.png" > /dev/null 2>&1 || cp "$(ls ../docs/pictures/*.png | head -1)" "$out/a.png"
go bag "room=evening;wait=2;tree=$out/empty.tree;roombag=$out/a.png;wait=1;tree=$out/bag.tree;roomsay=Look at this;wait=6;tree=$out/sent.tree;rooms" $R
go lost "room=evening;wait=2;roombag=$out/nowhere.png;wait=1;roomsay=Look at this;wait=2;tree=$out/lost.tree;rooms" $R
go speak "room=evening;wait=1;roomspeak;wait=.5;tree=$out/speak.tree" $R
go alone "room=evening;wait=1.5;tree=$out/seat.tree;roomalone=Kettle;wait=1.5;standing;tree=$out/alone.tree;note=back;press=Back to the room evening-table;wait=2;standing;rooms;note=closed;roomalone=Atlas;wait=1.2;press=Close;wait=1.2;standing" $R
go gone "room=evening;wait=1.5;roomalone=Kettle;wait=1.2;press=Home;wait=1.2;standing;note=other;room=evening;wait=1;roomalone=Kettle;wait=1;watch=Solis;wait=1;standing" $R
go shape "room=evening;wait=1;tree=$out/shape.tree;shape=grid;shape=columns;shape=large;roomturn=1;wait=.5;tree=$out/shaped.tree;press=Make Lantern large;wait=.5;shape=;rooms" $R
go out "room=evening;wait=1;room=;wait=.3;note=out;rooms" $R
go night "room=evening;wait=2;roomsleep;wait=6;rooms;note=morning;roomwake;wait=1.5;rooms" $R
# Rooms as an app: a page of its own, which one keeps in the bar or in the Dock, or puts away with its line on the first page
A=OC_NEXT_ROOM=3
go home "level=rooms;wait=.6;lit;tree=$out/home.tree" $A
go kept "bar.on=rooms;wait=.2;packs;level=rooms;wait=.2;lit;docked=rooms" $A
go away "away=rooms;wait=.3;level=computers;wait=.3;packs;tree=$out/away.tree" $A
go bed "level=rooms;wait=.4;press=Let the room night-watch sleep;wait=1;tree=$out/bed.tree" $A
go dawn "room=night;wait=1.2;roomsleep;wait=6;room=;wait=.3;level=rooms;wait=.4;tree=$out/dusk.tree;note=morning;press=Wake 2 more;wait=2.5;rooms" $A
go line "level=computers;wait=.3;press=Rooms;wait=.4;lit;tree=$out/line.tree" $A
wait
# A room is made in the app. And from an iPad: Oracle One is the Mac here, with its door and with fewer oracles, and Oracle Desk stands in for the iPad (--far)
one="${ONE:-$(dirname "$exe")/OracleOne}"; port="${PORT:-4797}"
go plan "level=rooms;wait=.4;press=New room;wait=.5;tree=$out/plan.tree;circles;with=Solis,Tide;wait=.3;tree=$out/ticked.tree;roommake;wait=.5;rooms;tree=$out/made.tree;roompart=Solis + Tide;wait=.4;rooms;undo;wait=2;rooms" $A
if [ -x "$one" ]; then
  (env $A OC_NEXT_DATA="$out/mac.data" "$one" --lang en --size 900x700 --limit 40 --door "$port" --do "until=listed;wait=30" > "$out/mac" 2>&1) & mac=$!
  (for _ in $(seq 150); do curl -s -o /dev/null "http://127.0.0.1:$port/one/hello" && break; sleep .1; done
   env OC_NEXT_DATA="$out/pad.data" perl -e 'alarm 60; exec @ARGV' "$exe" --lang en --look dark --size 1000x900 --limit 34 --far "http://127.0.0.1:$port" --do "settled;roomplan;with=Solis,River;called=Late shift;roommake;wait=1;rooms;roompart=Late shift;wait=1.5;rooms" > "$out/pad" 2>&1; for p in $(pgrep -f -- "--door $port --do until=listed;wait=30"); do kill "$p"; done) &
fi
wait
awk '/^PARTED/ { on = 1 } on' "$out/plan" | tail -n +2 > "$out/undone0"; tail -n 4 "$out/undone0" > "$out/undone"
check "a room is made in the app: who can sit together, by their session of herdr" plan '^CIRCLE [a-z@]+/river: .*Solis.*Tide' && check "  the button of the page brings the sheet" plan.tree 'Button "Make it"' && check "  who is in another session is out of reach once somebody is ticked" ticked.tree 'another session, they cannot sit together'
check "  it is called after them when nobody gives it a name" plan '^MADE Solis [+] Tide is ready, with 2$' && check "  it stands open at once" made.tree 'Solis [+] Tide' && check "  and among the rooms" plan '^ROOM Solis [+] Tide on [a-z]+: Solis [a-z]+, Tide [a-z]+$'
check "parted, everybody goes home" plan '^PARTED Solis [+] Tide is parted, and everybody is back home$' && check "  undone, they sit together again" undone '^ROOM Solis [+] Tide'
[ ! -x "$one" ] || { check "from an iPad the Mac makes it" pad '^MADE Late shift is ready, with 2$' && check "  the iPad sees it" pad '^ROOM Late shift on [a-z]+: Solis [a-z]+, River [a-z]+$' && check "  and parts it" pad '^PARTED Late shift is parted'; }
check "who sits alone is no room" none '^ROOM none$'
check "four in one space of herdr are one, in the order of their panes" page '^ROOM evening-table on [a-z]+: Atlas done, Kettle done, Lantern works, Harbor free$' 'ROOM none'
check "it stands on the page with its name" page.tree 'Room evening-table, Atlas, Kettle, Lantern, Harbor'
check "inside everybody has a seat, and what was said is read" in '^SEATS evening-table: Atlas read [2-9], Kettle read [2-9], Lantern read [2-9], Harbor read [2-9] [|] hear it: Atlas, Kettle, Lantern, Harbor$'
check "with one field for all of them" in.tree 'Say it to the whole room'
check "a word goes to everybody" say '^SEATS evening-table: Atlas read ([4-9]|3)' && check "and each one of them has it" say 'Harbor read ([4-9]|3) [|] hear it'
check "its field does what the one of a chat does: a picture, and the voice" empty.tree 'Button "Attach a picture or a file"' && check "  while it listens one can throw it away" speak.tree 'Button "Throw it away"' && check "  a picture waits in it" bag.tree 'Button "Remove a.png"'
n=$((n + 1)); if [ "$(grep -c 'Button "Look at a.png"' "$out/sent.tree")" = 4 ] && ! grep -q 'Remove a.png' "$out/sent.tree"; then echo "ok     and goes to all four"; else echo "NOT    and goes to all four"; bad=$((bad + 1)); fi
check "  one that does not get there keeps the words back from everybody" lost 'Atlas read 2, Kettle read 2, Lantern read 2, Harbor read 2' && check "  and says so" lost.tree 'Nothing was sent yet'
check "every seat has a button for one alone, as large as the window" seat.tree 'Button "Alone with Kettle, in full screen"' && check "  then only that one is there, and the room waits" alone '^STANDING full Kettle . open Kettle . room none, evening-table waits$'
awk '/^NOTE back/{on=1;next} /^NOTE/{on=0} on' "$out/alone" > "$out/alone.back"; awk '/^NOTE closed/{on=1;next} on' "$out/alone" > "$out/alone.closed"; awk '/^NOTE other/{on=1;next} on' "$out/gone" > "$out/gone.other"; awk '/^NOTE other/{exit} 1' "$out/gone" > "$out/gone.home"
check "  made small it is the room again, with all that was read" alone.back '^STANDING no one full . open  . room evening-table$' 'waits' && check "  " alone.back '^SEATS evening-table: Atlas read [2-9], Kettle read [2-9]' && check "  closed, too" alone.closed '^STANDING no one full . open  . room evening-table$'
check "  who goes home from there is not called back" gone.home '^STANDING no one full .* room none$' 'evening-table waits' && check "  nor who goes to somebody else" gone.other '^STANDING .*open .*Solis.* room none$' 'waits'
check "one that is left out does not hear it" one 'hear it: Atlas, Lantern, Harbor$'
check "and has nothing new" one '^SEATS evening-table: Atlas read ([4-9]|3), Kettle read 2,'
check "a command waits for the second press" command 'Harbor read 2 [|] hear it: .*[|] asked$'
check "one of a room at work stands by itself" pack0.tree 'Button "Lantern, [a-z]+, working' 'Room evening-table, [0-9] (working|wait)' && check "  two or more stand as one box, called as the room" pack.tree 'Button "Room evening-table, [2-4] working, Atlas' 'Button "Atlas, [a-z]+, working' && check "  a press opens the room" pack '^SEATS evening-table'
check "in the room one chooses how they sit: in a grid" shape '^SHAPE grid: Atlas 0,0 494x344 [|] Kettle 506,0 494x344 [|] Lantern 0,356 494x344 [|] Harbor 506,356 494x344 needs 1000x700$' && check "  side by side, and what has no room is scrolled to" shape '^SHAPE columns: Atlas 0,0 300x700 [|] Kettle 312,0 300x700 [|] Lantern 624,0 300x700 [|] Harbor 936,0 300x700 needs 1236x700$' && check "  one large, the others over each other" shape '^SHAPE large: Atlas 0,0 534x700 [|] Kettle 546,0 454x230 [|]' && check "  turned, everybody goes on by one place" shape '^SHAPE large: Harbor 0,0 534x700 [|] Atlas 546,0' && check "  a press makes another one large" shape '^SHAPE large: Lantern 0,0 534x700 [|] Harbor' && check "  and everybody still has what was read" shape '^SEATS evening-table: Atlas read [2-9], Kettle read [2-9], Lantern read [2-9], Harbor read [2-9]' && check "  the buttons for it are in the heading" shape.tree 'How they sit: In a grid' && check "  both of them" shape.tree 'Everybody on by one place'
check "out of the room there are no seats" out '^NOTE out|^ROOM evening-table' 'SEATS evening-table'
check "whoever is free of them goes to sleep, keeps the seat, and the room its name" night '^ROOM evening-table on [a-z]+: Lantern works, Atlas asleep, Kettle asleep, Harbor asleep$'
check "together they are awake again, in one room, and it is called as before" night '^ROOM evening-table on [a-z]+: ([A-Z][a-z]+ (free|works|done)(, )?){4}$'
check "the rooms have a page of their own, with everybody in them and what they are at" home.tree 'Room night-watch, Beacon, Almanac, Mosaic, 1 working' && check "  each lets its room sleep" home.tree 'Button "Let the room harvest sleep"'
check "  a press on the heading of the first page goes there, too" line.tree 'Button "Let the room harvest sleep"'
check "it stands in the bar only when the person keeps it there" home '^LIT dots' && check "  kept, it is lit" kept '^LIT rooms' && check "  and it can stand in the Dock" kept '^DOCKED .*rooms'
check "put away, the first page has no line of rooms" away.tree 'studio' 'evening-table' && check "  and Apps still knows it" away '^PACKS .*rooms away'
check "the moon of a room asks first, with whoever is free of them" bed.tree 'Beacon' 'STAGE'
check "whoever sleeps in a room stands there, too" dusk.tree 'Wake 2 more' && check "  the sun wakes them" dawn '^ROOM night-watch on [a-z]+: ([A-Z][a-z]+ (free|works|done)(, )?){3}$'
echo "$n checks, $bad failed"; [ "$bad" = 0 ]
