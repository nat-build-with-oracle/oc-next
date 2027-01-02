#!/bin/bash
# Proves the one that stands on the screen (docs/plan-mascot.md): what its plugin says, that no other plugin gets there, its card, the walk, the press, and that it stands still where it should.
# On made-up computers, its windows past the edge of the last screen, nothing of the person's touched.
#   for p in OracleDesk OracleOne; do swift build -c release --scratch-path .build-release --product $p; done; scripts/mascot.sh      under a minute; ends with the number of failures
set -uo pipefail
cd "$(dirname "$0")/.."
desk="${EXE:-.build-release/release/OracleDesk}"; one="${ONE:-.build-release/release/OracleOne}"; out="$(mktemp -d)"; n=0; export OC_NEXT_DATA="$out/data"
check() { if /usr/bin/grep -Eq -- "$3" "$out/$2" 2> /dev/null && { [ -z "${4:-}" ] || ! /usr/bin/grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1   ($2)"; n=$((n + 1)); fi; }
go() { local f="$1" s="$2"; shift 2; OC_NEXT_DATA="$out/$f.data" OC_NEXT_MOTION=1 "$one" --plugins none --ours plugins --mascot icons/mascot --lang "${lang:-en}" --limit 45 "$@" --do "wait=.6;plugin=mascot;wait=.8;tree=$out/$f.tree;press=${yes:-Activate};wait=.4;plugin=none;$s" > "$out/$f" 2>&1; }
says() { echo "{\"agents\":$2}" > "$out/$1.json"; "$desk" tell plugin try "${3:-plugins/mascot}" view "${4:-screen}" --grant agents --lang en --with "$out/$1.json" > "$out/$1" 2>&1; }

# ── the plugin ──
says calls '[{"id":"a1","name":"River","state":"working","computer":"attic"},{"id":"a2","name":"Solis","state":"waiting","computer":"studio","since":200},{"id":"a3","name":"Kettle","state":"waiting","computer":"studio","since":100}]'
says twice '[{"id":"a1","name":"River","state":"working","computer":"attic"},{"id":"a2","name":"River","state":"working","computer":"studio"}]'; says many "[$(for i in 1 2 3 4 5 6 7; do printf '%s{"id":"b%s","name":"N%s","state":"working","computer":"attic","since":%s}' "$([ $i = 1 ] || echo ,)" $i $i $((i * 100)); done)]"; says works '[{"id":"a1","name":"River","state":"working","computer":"attic"}]'; says sleeps '[{"id":"a1","name":"River","state":"free","computer":"attic"}]'
"$desk" tell plugin try plugins/mascot view screen > "$out/blind" 2>&1
check "it calls for the one that has waited longest, and says how many more" calls '"agent":"a3".*"pose":"calls","say":"Kettle waits for you, and 1 more"'
check "who works has one of its own" works '"agent":"a1".*"pose":"works"' '"say"'; check "it sleeps when nobody does" sleeps '"pose":"sleeps"'; check "  and without the yes it is not there" blind '^\{"view":null\}'
says tile '[]' plugins/mascot tile; check "it stands in no tile" tile 'does not stand in tile'

# ── the app ──
go walk "mascot=say;mascot=look;wait=.5;mascot=say;wait=.5;mascot=say;wait=3;mascot=say;mascot=shot=$out/k.png;wait=1;mascot=say;mascot=press;mascot=put=0.2;mascot=say;mascot=rest;mascot=say" &
OC_NEXT_DATA="$out/desk.data" OC_NEXT_MOTION=1 "$desk" --demo --plugins plugins --mascot icons/mascot --lang en --size 1180x820 --limit 45 --do "settled;wait=4;kittens;shot=$out/desk.png;kittens=0.3,0.6;kittens;kittens=bin;kittens;level=apps;wait=1;kittens;motion=less;wait=6;kittens;wait=3;kittens" > "$out/desk" 2>&1 &
go high "mascot=look;wait=.5;mascot=put=0.3,0.6;mascot=say;mascot=bin;mascot=all;mascot=look;wait=.5;mascot=all" &
OC_NEXT_DATA="$out/perch.data" OC_NEXT_MOTION=1 "$desk" --demo --plugins plugins --mascot icons/mascot --lang en --size 1180x820 --limit 45 --do "settled;wait=3;watch=homekeeper;wait=17;kittens;shot=$out/perch.png;watch.close;wait=2;kittens" > "$out/perch" 2>&1 &
OC_NEXT_DATA="$out/turns.data" OC_NEXT_MOTION=1 "$desk" --demo --plugins plugins --mascot icons/mascot --lang en --size 1180x820 --limit 45 --do "settled;wait=3;watch=homekeeper;wait=14;watch=mosaic;wait=.3;kittens;wait=1;kittens;wait=2;kittens;wait=3;kittens;wait=3;kittens;wait=3;kittens;wait=3;kittens;wait=3;kittens;wait=3;kittens" > "$out/turns" 2>&1 &
OC_NEXT_DATA="$out/shelf.data" OC_NEXT_MOTION=1 "$desk" --demo --plugins plugins --mascot icons/mascot --lang en --size 1180x820 --limit 45 --do "settled;wait=4;kittens;away=mascot;wait=1;kittens;place=mascot;wait=3;kittens" > "$out/shelf" 2>&1 &
go crowd "mascot=look;wait=8;mascot=all;mascot=think;mascot=all;mascot=write;mascot=all;mascot=take;mascot=say;mascot=shot=$out/held.png" &
go still "motion=less;mascot=look;mascot=say" &
lang=th yes=เปิดใช้ go thai "mascot=look;wait=.5;mascot=away;mascot=say;plugins" &
wait
check "its card shows it and says where it stands" walk.tree 'On the screen, over all apps' 'Menu of'; check "  in Thai, too" thai.tree 'บนจอ'
line() { /usr/bin/grep '^MASCOT' "$out/walk" | sed -n "$1p" > "$out/walk.$1"; }; for i in 1 2 3 4 5 6 7 8; do line $i; done
field() { sed -nE "s/.* $2 ([^ ]+).*/\1/p" "$out/walk.$1"; }
check "after the yes it stands there, in the colour of its oracle, and says who waits" walk.2 'there who Homekeeper #[0-9A-Fa-f]{6} pose calls shows calls at 0\.9[0-9] high 0\.00 does \[-\] say Homekeeper waits for you.* moves false' 
check "and it walks nowhere by itself" walk.4 'at 0\.9[0-9] high 0\.00 .* moves false frames 0 '
[ "$(field 4 at)" = "$(field 2 at)" ] && echo "ok      its place is the same after a while" || { echo "FAIL    its place is the same after a while   ($(field 2 at), $(field 4 at))"; n=$((n + 1)); }
check "a press opens the chat of that one" walk.6 '^MASCOT opens s:'; check "put down somewhere else it stays there" walk.7 'at 0\.20'; check "it rests when it is told to" walk.8 '^MASCOT nobody'
workers() { sed -nE 's/^MASCOT there who (.*) #.* pose works .*/\1/p' "$out/$1" | sort -u | wc -l | tr -d " "; }
[ "$(/usr/bin/grep -o '"pose":"works"' "$out/many" | wc -l | tr -d " ")" = 3 ] && echo "ok    of seven at work three have one" || { echo "FAIL  of seven at work three have one   (many)"; n=$((n + 1)); }
check "  those that began last" many '"agent":"b7".*"agent":"b6".*"agent":"b5"' '"agent":"b[1-4]"'
[ "$(workers crowd)" = 2 ] && echo "ok    beside the one that calls stand two" || { echo "FAIL  beside the one that calls stand two   (crowd: $(workers crowd))"; n=$((n + 1)); }
[ "$(sed -nE "s/^MASCOT there who .* at ([0-9.]+) high.*/\1/p" "$out/crowd" | head -n 3 | sort -u | wc -l | tr -d " ")" = 3 ] && echo "ok      each in a place of its own" || { echo "FAIL    each in a place of its own   (crowd)"; n=$((n + 1)); }
check "  who thinks sits still and thinks" crowd "pose works shows thinks .* does \[Thinking\].* moves false frames 0 " "shows thinks .* does \[[^T]"
check "  who writes its answer has lines over its head, and who uses a tool the laptop" crowd "shows writes .* does \[Writing\].* say" && check "  (the laptop)" crowd "shows works .* does \[(Running|Reading)"
check "in the hand it hangs by its neck" crowd "shows held "
[ "$(/usr/bin/grep -o '"pose":"works"' "$out/twice" | wc -l | tr -d " ")" = 1 ] && echo "ok    an oracle at work in two places has one" || { echo "FAIL  an oracle at work in two places has one   (twice)"; n=$((n + 1)); }
check "in Oracle Desk (as on an iPad) they stand on the page, over the buttons at its foot" desk "^KITTENS .*Homekeeper calls at 0\.[0-9]+ high 0\.1[0-9]" "^KITTENS none"
check "  and who works has one there, in its colour" desk "^KITTENS .* works at 0\.[0-9]+ high 0\.[0-9]+ (walks|stands) #[0-9A-F]{6}"
/usr/bin/grep "^KITTENS" "$out/desk" | tail -n 1 > "$out/desk.still"; check "  with less motion all stand" desk.still "^KITTENS .*stands" " walks"
check "put down somewhere else it stays there" high "pose calls .* at 0\.30 high 0\.60"
check "  in Oracle Desk, too" desk "Homekeeper calls at 0\.30 high 0\.60"
/usr/bin/grep "^MASCOT" "$out/high" | sed 1d > "$out/high.2"; check "let go over the bin it is gone, and stays away" high.2 "who (Petkeeper|Solis|Mosaic|Harbor)" "Homekeeper"
/usr/bin/grep "^KITTENS" "$out/desk" | sed 1,2d > "$out/desk.bin"; check "  in Oracle Desk, too" desk.bin "works at" "Homekeeper"
check "  and under its name what it does, never a command" crowd "pose works .* does \[(Thinking|Writing|Running|Editing|Reading|Searching|Browsing|Using)" "does \[Running [^]·]"
check "its chat is opened: it climbs up to the corner of that card" perch "Homekeeper calls at 0\.9[0-9] high (1|0\.[6-9])"
/usr/bin/grep "^KITTENS" "$out/perch" | tail -n 1 > "$out/perch.2"; check "  closed again it comes down" perch.2 "Homekeeper calls at 0\.[0-9]+ high 0\.1"
/usr/bin/grep "^KITTENS" "$out/turns" | awk '{print gsub(/ walks /, " walks ")}' | sort | uniq -c > "$out/turns.n"; check "another chat is opened: one goes home and one comes, never two at the same time" turns.n " 1$" " [2-9]$"
/usr/bin/grep "^KITTENS" "$out/turns" | tail -n 1 > "$out/turns.2"; /usr/bin/grep "^KITTENS" "$out/turns" | head -n 2 > "$out/turns.3"; check "  the one whose chat was opened goes first" turns.3 "Mosaic works at [0-9.]+ high [0-9.]+ walks"
check "  in the end each is where it belongs" turns.2 "Mosaic works at 0\.9[0-9] high (1|0\.[6-9])" "Homekeeper calls at 0\.9"
check "with less motion it is there at once, and does not walk" still "shows calls at 0\.9[0-9] high 0\.00 does \[-\] say Homekeeper.* moves false frames 0 "
/usr/bin/grep '^KITTENS' "$out/shelf" | sed -E 's/^KITTENS none.*/none/; s/^KITTENS .*/some/' | tr '\n' ' ' > "$out/shelf.way"; check "put away on a device they are gone from its page, and put back they are there" shelf.way '^some none some $'
check "put away it is gone, and its plugin is off" thai '^MASCOT nobody' && check "  that one alone" thai '^PLUGIN mascot [0-9a-f]+ off'
[ -s "$out/k.png" ] && echo "ok    there is a picture of it" || { echo "FAIL  there is a picture of it"; n=$((n + 1)); }
echo "$n failed   ($out)"; exit $((n > 0))
