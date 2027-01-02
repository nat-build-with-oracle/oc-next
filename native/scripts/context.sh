#!/bin/bash
# Proves the menu of an oracle and the apps in it (OracleDesk/OracleMenu.swift, MenuApps.swift; the place `oracle` of plugins) on made-up computers: the real apps, no network, nobody's window.
#   for p in OracleDesk OracleOne; do swift build -c release --scratch-path .build-release --product $p; done
#   EXE=.build-release/release/OracleDesk scripts/context.sh      about six minutes, one app after the other; ends with the number of failures. ONLY="menu told": these parts alone
# The parts: menu (the gesture everywhere, what stands in it, keys, a finger) told (what an app hears, its store for each oracle, its words) ours (Ready words, Remind me) agents (the commands)
# one (the yes-card and the list of reminders in Oracle One) speed
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-one/debug/OracleDesk}"; exe="$(cd "$(dirname "$exe")" && pwd)/$(basename "$exe")"; here="$PWD"; out="$(mktemp -d)"; n=0; good=0; unset OC_NEXT_ONE_SOCK
# go NAME STEPS [ARGUMENTS]: one run, and what it printed in $out/NAME. Its folder is kept under data=, so that the next run finds what the last one left
go() { local f="$1" s="$2" d="${data:-$out/data-$1}"; shift 2; mkdir -p "$d"; OC_NEXT_DATA="$d" ${FAST:-} "$exe" --lang "${lang:-en}" --size "${size:-760x900}" --limit "${limit:-120}" "$@" --do "settled;${works-work=on;wait=.3;}$s" > "$out/$f" 2>&1; }
check() { if /usr/bin/grep -Eq -- "$3" "$out/$2" 2> /dev/null && { [ -z "${4:-}" ] || ! /usr/bin/grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; good=$((good + 1)); else echo "FAIL  $1   ($2)"; n=$((n + 1)); fi; }
note() { [ "$2" = "$3" ] && { echo "ok    $1"; good=$((good + 1)); } || { echo "FAIL  $1   ($2, not $3)"; n=$((n + 1)); }; }
to() { local f="$out/$1"; shift; "$exe" tell plugin "$@" > "$f" 2>&1; echo "ends $?" >> "$f"; }
# where a control stands in a tree: its middle, and another place of it (dx,dy from its left upper corner)
mid() { sed -nE "s/^[A-Za-z]+ \"$2.* at (-?[0-9]+),(-?[0-9]+) size ([0-9]+)x([0-9]+)$/\1 \2 \3 \4/p" "$out/$1" | head -"${3:-1}" | tail -1 | awk '{ print int($1 + $3 / 2) "," int($2 + $4 / 2) }'; }
part() { case " ${ONLY:-menu told ours agents one speed} " in *" $1 "*) echo "── $1"; return 0 ;; *) return 1 ;; esac; }
# what the runs with apps have: ours as they come with the app, the examples as if oracles had made them (sun from Solis), and one that shows all it is told
apps="$out/apps"; mkdir -p "$apps"; cp -R plugins/deploys plugins/who-waits plugins/sun scripts/context/told "$apps/"; cp plugins/deploys/json.ts "$apps/told/"
to built build "$apps/told"; check "the app of this check builds" built '"ok":true'

if part menu; then
  # where everybody stands
  size=1100x1020 go places "unfold=attic/library;wait=.5;tree=$out/p.tree;watch=Petkeeper;stand=small;wait=.6;watch=Homekeeper;wait=1;tree=$out/p2.tree;seek=river;wait=.5;tree=$out/p3.tree"
  face="$(mid p.tree 'Solis, attic, working')"; tile="$(sed -nE 's/^Button "Kettle, .* at (-?[0-9]+),(-?[0-9]+) size ([0-9]+)x([0-9]+)$/\1 \2 \3 \4/p' "$out/p.tree" | awk '$4 < 100 { print int($1 + $3 / 2) "," int($2 + $4 / 2); exit }')"; pet="$(mid p.tree 'Petkeeper, studio, working')"
  lib="$(mid p.tree 'library , ')"; named="$(mid p.tree 'attic . Translating')"; side="$(mid p2.tree 'Petkeeper, made small')"; head="$(mid p2.tree 'Make it small')"; found="$(mid p3.tree 'River, Water')"
  size=1100x1020 go everywhere "unfold=attic/library;wait=.5;rclick=$face;wait=.4;note=face;lines;tree=$out/m.face.tree;key=esc;wait=.2;rclick=$tile;wait=.4;note=tile;lines;tree=$out/m.tile.tree;key=esc;wait=.2;rclick=$named;wait=.4;note=named;lines;key=esc;wait=.2;watch=Petkeeper;stand=small;wait=.6;watch=Homekeeper;wait=1;rclick=$side;wait=.4;note=side;lines;key=esc;wait=.2;rclick=$(awk -F, '{ print $1 - 120 "," $2 + 60 }' <<< "$head");wait=.4;note=head;lines;tree=$out/m.head.tree;key=esc;wait=.3;talk;seek=river;wait=.5;rclick=$found;wait=.4;note=found;lines;key=esc;wait=.2;lines"
  all() { awk -v a="NOTE $1" '$0 == a {on=1; next} /^NOTE/ {on=0} on' "$out/everywhere" > "$out/e.$1"; }; for x in face tile named side head found; do all $x; done
  check "a right click on a face at work brings its menu" e.face '^MENU Solis@attic . 3 places . Chat, Let it sleep.*, Screen, Give it a task, New worktree…, (Share with a friend…, )?Pin, (Token and restart…, )?(Open in Oracle One, )?Add an app' && check "on a tile" e.tile '^MENU Kettle@attic . 3 places . Chat, Let it sleep.*, Screen' && check "on one of the places under a face, and it is about that one" e.named '^MENU Mosaic@attic' && check "on a face at the side" e.side '^MENU Petkeeper@studio . Chat'
  check "on the head of its card: there without a chat, and with the way to the other side" e.head '^MENU Homekeeper@garden ada . Let it sleep, Screen, Give it a task, New worktree…, (Share with a friend…, )?Pin, Token and restart…, To the other side, Add an app' && check "  Esc closes the menu, and the card stays" e.head '^WATCH Homekeeper@garden ada open' && check "on a line of the finder" e.found '^MENU River@'
  check "it says whose it is, what it does and where" m.face.tree 'Solis, Sun forecast for tomorrow, attic . river' && check "  as a menu with its name" m.face.tree 'Group "Menu of Solis"' && check "its places are chips, each with what goes on there" m.face.tree 'Button "garden ada . move db, done, unread' && check "  and one message for all of them" m.face.tree 'Button "Tell all 3"'
  check "a canvas has a line only where something lies there" e.side 'Canvas' && check "  and nobody else has it" e.face 'Screen, Give' 'Canvas'
  check "the head of a card has no pin and no other side any more" p2.tree 'Button "Make it small"' 'Button "(Pin|Unpin|Move it)'
  # (its tile further up, where there is room for the menu: the line of those at work is folded)
  size=1100x1020 go tile "unfold=attic/library;press=At work;wait=.5;tree=$out/tile.tree;rclick=[Kettle, done];wait=.4;tree=$out/m.beside.tree"
  isbeside() { sed -nE 's/^Button "Chat" at -?[0-9]+,([0-9]+) size [0-9]+x([0-9]+)$/\1 \2/p' "$out/$1" | awk -v y="$2" '{ print ($1 <= y && y <= $1 + $2) ? "beside" : "away" }'; }
  note "the first line of a tile's menu lies beside the pointer" "$(isbeside m.beside.tree "$(mid tile.tree 'Kettle, done' | cut -d, -f2)")" beside
  note "  with no room below, all of it moves up, and ends inside the window" "$(sed -nE 's/^Group "Menu of Kettle" at -?[0-9]+,(-?[0-9]+) size [0-9]+x([0-9]+)$/\1 \2/p' "$out/m.tile.tree" | awk '{ print ($1 > 0 && $1 + $2 <= 1020) ? "inside" : "outside" }')" inside

  # keys, and what a press does. (It takes none while it comes up)
  size=1100x900 go keys "hold=Solis;key=down;key=down;lines;key=up;lines;key=p;lines;key=g;lines;note=left;key=left;key=right;lines;key=return;wait=.8;talk;note=esc;hold=Solis;key=esc;lines;talk;note=ret;press=Close;hold=Solis/3;key=return;wait=.8;talk;note=screen;hold=Solis;take=screen;wait=.8;tree=$out/k.screen.tree;note=beside;hold=Solis;click=40,860;wait=.3;lines"
  k() { awk -v a="NOTE $1" '$0 == a {on=1; next} /^NOTE/ {on=0} on' "$out/keys" > "$out/k.$1"; }; for x in left esc ret screen beside; do k $x; done
  note "arrows go from line to line, and a letter to the next that begins with it" "$(/usr/bin/grep -oE 'OVER .*' "$out/keys" | head -4 | tr '\n' ' ')" "OVER rest OVER chat OVER pin OVER task "
  check "left and right go along the places, and Return goes to that one" k.left '^WATCH Solis@garden ada open' && check "Esc closes it, and nothing else" k.esc '^MENU closed' && check "  the card beside it stays" k.esc '^WATCH Solis@garden ada open' && check "Return with nothing chosen is Chat, at the place one pressed" k.ret '^WATCH Solis@studio open' && check "Screen is the card with its terminal" k.screen.tree 'ScrollArea "Its terminal"' && check "a click beside it closes it" k.beside '^MENU closed'

  # a hold with the left button, the same as a finger: held, taken to a line and let go there
  # its satellites come out round it: where they stand is read first
  size=1100x900 go ring "unfold=attic/library;wait=.5;hang=$tile,$tile;wait=.3;lines;letgo=$tile;key=esc;wait=.3;note=face;hang=$face,$face;wait=.3;holdtime;lines;letgo=$face;wait=.2;press=More;wait=.4;lines;key=esc;wait=.3;note=half;stay=$face,500;wait=.3;lines;talk;key=up;lines;key=esc;wait=.3;note=click;stay=$face,150;wait=.8;lines;talk"
  moon() { /usr/bin/grep '^RING' "$out/ring" | sed -n "$1p" | /usr/bin/grep -oE "$2 -?[0-9]+,[0-9]+" | head -1 | sed "s/$2 //"; }
  way() { awk -v a="$1" -v b="$2" -v k="$3" 'BEGIN { split(a, p, ","); split(b, q, ","); print int(p[1] + (q[1] - p[1]) * k) "," int(p[2] + (q[2] - p[2]) * k) }'; }
  r() { awk -v a="NOTE $1" '$0 == a {on=1; next} /^NOTE/ {on=0} on' "$out/ring" > "$out/r.$1"; }; for x in face half click; do r $x; done
  check "held with the left button the satellites come, the face stays where it is" r.face '^RING Solis@attic . 3 places . chat .* task .* list .* spot .* tell .* moved 0' ' (rest|screen|one) -?[0-9]' && check "  after a third of a second" r.face '^HOLD 3[0-9][0-9] ms' && check "More brings all of it as a list" r.face '^MENU Solis@attic'
  check "half a second is a hold, and no click" r.half '^WATCH nobody' && check "  an arrow goes to one of them" r.half 'OVER ' && check "a short press is a click" r.click '^WATCH Solis@attic open'
  # the lowest line of all, in the middle of what is seen of it
  size=760x820 go foot "unfold=attic/library;wait=.6;tree=$out/foot.tree"; low="$(sed -nE 's/^Button "[A-Z][a-z]+, .* at ([0-9]+),([0-9]+) size ([0-9]+)x([0-9]+)$/\2 \1 \3 \4/p' "$out/foot.tree" | awk '$1 < 816 && $3 > 150' | sort -n | tail -1 | awk '{ e = $1 + $4; if (e > 820) e = 820; print int($2 + $3 / 2) "," int(($1 + e) / 2) }')"
  size=760x820 go edges "hang=92,371,92,371;wait=.3;lines;letgo=92,371;key=esc;wait=.3;watch=Petkeeper;stand=small;side=right;wait=.8;hang=702,758,702,758;wait=.4;lines;letgo=702,758;key=esc;wait=.3;unfold=attic/library;wait=.6;rclick=$low;wait=.3;lines"
  note "at an edge and in a corner all of them are inside the window" "$(/usr/bin/grep '^RING' "$out/edges" | /usr/bin/grep -oE '[a-z] -?[0-9]+,-?[0-9]+' | awk '{ split($2, a, ","); n++; if (a[1] < 25 || a[1] > 735 || a[2] < 40 || a[2] > 795) bad++ } END { print (n > 7 && !bad) ? "inside" : "outside " n " " bad }')" inside && check "the lines at the very foot of the window hear a press" edges '^MENU [A-Z]'
  size=1100x900 go hold "unfold=attic/library;wait=.5;held=$tile,$(moon 1 chat);wait=.8;talk;note=stay;held=$face,$(awk -F, '{ print $1 + 3 "," $2 }' <<< "$face");wait=.3;lines;press=move db;wait=.8;talk;note=sleeps;press=Close;wait=.8;held=$face,$(way "$face" "$(moon 2 task)" .7);wait=.6;tree=$out/r.half.tree;key=esc;wait=.4;hold=Solis;take=rest;wait=.6;naps;tree=$out/r.ask.tree;press=Cancel;wait=.4;naps;note=yes;doubts=Solis;wait=.6;key=return;wait=1.5;naps"
  check "let go at half of the way to one it is that one" r.half.tree "A task for Solis" && check "one that shall sleep is asked about first" r.ask.tree 'Let Solis on attic sleep[?]' && note "  and sleeps only after a yes" "$(/usr/bin/grep -oE 'awake [0-9]+' "$out/hold" | tr '\n' ' ')" "awake 38 awake 38 awake 37 "
  check "held, taken to Chat and let go: one stroke" hold '^WATCH Kettle@attic open'; awk '/^NOTE stay/{on=1} on' "$out/hold" > "$out/hold2"; check "let go where it came down they stay" hold2 '^RING Solis@attic .* stays' && check "a place goes there" hold2 '^WATCH Solis@garden ada open'
  size=1100x900 go deeds "hold=Solis;take=pin;wait=.4;desk;hold=Solis;lines;take=pin;wait=.4;desk;note=task;hold=Pigment;take=task;wait=.6;tree=$out/d.task.tree;shows=x;type=Draw a green one;key=return;wait=4;tree=$out/d.given.tree;tasks;note=all;hold=Solis;take=tell;wait=.5;tree=$out/d.tell.tree;press=Close;hold=Solis;take=add;wait=.8;tree=$out/d.add.tree;note=side;watch=Solis;wait=.4;hold=Solis/1/card;take=side;wait=.5;talk"
  check "Pin, and Unpin the next time" deeds 'PINS Solis@attic' && check "  its line says so" deeds '^MENU Solis@attic .* Unpin'
  check "Give it a task: a field with its face and its name" d.task.tree 'A task for Pigment' && check "  that goes to this one, at once" deeds 'Draw a green one.* GIVEN Pigment@attic' && check "  and says so" d.given.tree 'Pigment has it|On its way to Pigment'
  check "Tell all brings the megaphone" d.tell.tree 'Send to 3' && check "Add an app leads to Apps, with the words for this one" d.add.tree 'A menu app for Solis' && check "To the other side" deeds 'WATCH Solis@attic .* SIDE left'
  size=760x900 lang=th go thai "hold=Solis;tree=$out/t.tree;lines;key=ห;lines"; check "in Thai" t.tree 'Button "แชท"' && check "  every word" thai 'แชท, ให้หลับ.*, หน้าจอ, ให้งานมัน, worktree ใหม่…, (แชร์ให้เพื่อน…, )?ปักหมุด, (Token และเริ่มใหม่…, )?(เปิดใน Oracle One, )?เพิ่มแอป…' && check "  a letter of Thai finds its line" thai 'OVER screen'
  size=420x700 go small "hold=Solis;tree=$out/s.tree"; note "in a small window it stands whole inside" "$(awk '/^Group "Menu of Solis"/ { split($6, a, ","); split($8, b, "x"); print (a[1] >= 0 && a[2] >= 0 && a[1] + b[1] <= 420 && a[2] + b[2] <= 700) ? "inside" : "outside" }' "$out/s.tree")" inside
fi

if part told; then
  data="$out/d-told"; go told "wait=2.5;packs;hold=Solis;wait=1.5;lines;tree=$out/l1.tree;take=app:told;wait=1.5;tree=$out/o1.tree;press=Count here;wait=1.5;tree=$out/o2.tree;key=left;wait=.3;lines;tree=$out/l2.tree;key=esc;wait=.3;tree=$out/o2b.tree;hold=Homekeeper;wait=1.5;tree=$out/l3.tree;take=app:told;wait=1.5;tree=$out/o3.tree;key=esc;key=esc;sent;note=rest;wait=6;note=sun;hold=Solis;wait=.4;lines;take=app:sun;wait=1.5;tree=$out/o4.tree;key=esc;key=esc;hold=River;wait=.3;lines;key=esc;away=told;hold=River;wait=.3;lines" --plugins "$apps" --ours plugins; data=
  check "a line has its live word at the right" l1.tree 'Button "Told, Solis 0"' && check "a press opens it in the same card, with a way back" o1.tree 'Button "Back"' && check "  with our mark" o1.tree 'Plugin . told'
  check "it hears of the one whose menu it is" o1.tree 'ORACLE \{"about":"Sun forecast for tomorrow","computer":"attic","id":"o[0-9a-f]{10}"' 'cwd|worktree|session|0000-4000' && check "  and of nothing else" o1.tree 'TOLD api call clock day lang now oracle place size store zone"|TOLD api call clock day lang now oracle place size zone"'
  check "what it keeps, it keeps for this one alone" o2.tree 'OWN 1' && check "  the word at its line is a new one" l2.tree 'Told, Solis 1' && check "  another oracle has its own" l3.tree 'Told, Homekeepe"' && check "  and is told of itself" o3.tree 'ORACLE ..about.:.Pushing the work' 'Sun forecast'
  /usr/bin/grep -oE '"id":"o[0-9a-f]{10}"' "$out/o1.tree" "$out/o3.tree" | cut -d: -f2- | sort -u | wc -l | tr -d ' ' > "$out/ids"; note "  by an id that is made for this app, another one for each" "$(cat "$out/ids")" 2
  check "a text stands there whole, over two lines" o1.tree 'Two lines: . the second one, “quoted” \$\(not run\)' && check "  with our own button" o1.tree 'Button "Send to Solis on attic' && check "one that is too long is not cut, it is left out; nor one that would run a command" o1.tree 'Two lines' 'ten lettersten|!ls'
  check "nothing goes to an oracle by itself" told '^SENT 0'; check "a wish it was not allowed is not done" o2b.tree 'set no reminder: you do not allow it to'
  check "while one asks something, words wait: Answer it first" o3.tree 'Button "Answer it first"'
  awk '/^NOTE sun/{on=1} on' "$out/told" > "$out/told2"; check "what this one made stands in its menu, too, also without that place" told2 '^MENU Solis@attic .* Told, .*Sun' && check "  and opens there" o4.tree 'Plugin . sun'; check "  not in the menu of another" told2 '^MENU River@[^|]*.*Told, Add an app|^MENU River@.*Ready words, Remind me, (Waits longest, )?Told, Add' && /usr/bin/grep '^MENU River' "$out/told2" | tail -1 > "$out/told3" && check "  one that was put away is gone from every menu" told3 'Ready words' 'Told'
  # exactly what stood there
  data="$out/d-said"; go said "wait=2.5;hold=Solis;wait=.5;take=app:told;wait=1.5;press=Send to Solis;wait=2;lines;sent;watch=Solis/1;wait=1.5;tree=$out/said.tree;press=Close;wait=.4;hold=Homekeeper;take=app:told;wait=1.5;press=Send to Homekeeper;wait=1;sent" --plugins "$apps" --ours plugins; data=
  check "what is sent is what stood there, to that place" said.tree 'Two lines: . the second one, “quoted” \$\(not run\)' && check "  once" said '^SENT 1'; check "  then the menu closes" said '^MENU closed'; note "  nothing to one that asks" "$(/usr/bin/grep -c '^SENT 1$' "$out/said")" 2
fi

if part ours; then
  data="$out/d-ours"; go ours "wait=2.5;hold=Solis;wait=.5;take=app:ready-words;wait=1.2;tree=$out/r1.tree;press=Commit and push;wait=2;sent;hold=Petkeeper;take=app:ready-words;wait=1.2;press=Add a sentence;wait=.4;type=Show me a picture;tree=$out/r2.tree;key=return;wait=1.5;tree=$out/r3.tree;press=Edit;wait=1.2;tree=$out/r4.tree;press=Go on;wait=1.2;press=Done;wait=1.2;tree=$out/r5.tree;key=esc;key=esc;hold=River;take=app:ready-words;wait=1.2;tree=$out/r6.tree" --plugins none --ours plugins; data=
  check "Ready words, from the first start: three of them" r1.tree 'Send to Solis on attic: Go on' && check "  two" r1.tree 'Commit and push what you have' && check "  three" r1.tree 'What do you need from me' && check "one press sends one" ours 'SENT 0002 Commit and push what you have'
  check "one can write one of one's own" r3.tree 'Show me a picture' && check "  and take one away" r5.tree 'Show me a picture' ': Go on' && check "  the same in every menu" r6.tree 'Send to River.*Show me a picture' ': Go on'
  data="$out/d-ours"; go again "wait=2.5;hold=Solis;take=app:ready-words;wait=1.5;tree=$out/r7.tree" --plugins none --ours plugins; data=; check "  and after a start" r7.tree 'Show me a picture' ': Go on'
  lang=th go thai2 "wait=2.5;hold=Solis;take=app:ready-words;wait=1.2;tree=$out/r8.tree;key=esc;take=app:remind-me;wait=1.2;tree=$out/r9.tree" --plugins none --ours plugins
  check "in Thai" r8.tree 'ส่งให้ Solis บน attic: ทำต่อเลย' && check "  all three" r8.tree 'commit แล้ว push ที่มีอยู่เลย' && check "  three" r8.tree 'ต้องการอะไรจากเราบ้าง' && check "  and the other one" r9.tree 'อีก 10 นาที'
  data="$out/d-bell"; go bell "wait=2.5;hold=Solis;take=app:remind-me;wait=1.2;tree=$out/b1.tree;press=When it has finished;wait=1.2;key=esc;wait=.3;tree=$out/b2.tree;key=esc;watch=Solis;reply=Go on;stand=small;$(printf 'wait=2;%.0s' 1 2 3 4 5 6 7 8 9)tree=$out/b3.tree;note=looks;hold=Solis;take=chat;wait=3;tree=$out/b4.tree;hold=Petkeeper;take=app:remind-me;wait=1.2;press=In 10 minutes;wait=1.2;key=esc;wait=.3;tree=$out/b5.tree;key=return;wait=1.2;press=Take it away;wait=1;tree=$out/b6.tree;press=In an hour;wait=1" --plugins none --ours plugins; data=
  check "Remind me: in ten minutes, in an hour, when it has done, unread" b1.tree 'In an hour, [0-9:]+' && check "  its line says what is set" b2.tree 'Remind me, when done' && check "when it has finished it stands at work with a bell, and the title counts it" b3.tree '1 reminder' && check "  the bell says why" b3.tree 'Button "Solis, .*you asked for it"'
  first="$(/usr/bin/grep -E '^Button "[A-Z][a-z]+, [a-z, ]+, ' "$out/b3.tree" | /usr/bin/grep -vE 'team|computer' | head -1)"; check "  and it is the first of them" b3.tree 'Button "Solis, '; note "  before all others" "$(cut -c1-13 <<< "$first")" 'Button "Solis'
  check "once one looks at it, it is over" b4.tree 'At work' '1 reminder' && check "a time is told as a time" b5.tree 'Remind me, [0-9]{2}:[0-9]{2}' && check "  and can be taken away" b6.tree 'In an hour' 'Take it away'
  # its time comes while nobody looks: the list as it was written, a moment later
  f="$out/d-bell/plugins/bells.json"; python3 -I -c 'import json, sys, time; f = sys.argv[1]; j = json.load(open(f)); j[0]["remind"]["at"] = int(time.time()) + 4; json.dump(j, open(f, "w"))' "$f" 2> "$out/f"
  data="$out/d-bell"; go later "wait=14;tree=$out/b7.tree" --plugins none --ours plugins; data=; check "after a start the list is still there, and the time counts" b7.tree '1 reminder'
fi

if part agents; then
  cd "$out"; to a.new new how-long --place oracle; to a.build build how-long; to a.check check how-long; to a.view try how-long view oracle --oracle Solis --grant oracle --lang en --store "$out/st" --shot "$out/how.png"; to a.row try how-long view oracle --oracle Homekeeper --size row --grant oracle
  to a.bare try how-long view oracle --oracle Solis --lang en; to a.press try how-long press oracle looked --oracle Solis --grant oracle --lang en --store "$out/st"; to a.other try how-long view oracle --oracle River --grant oracle --lang en --store "$out/st"; to a.nobody try how-long view oracle --oracle Nobody; to a.tile try how-long view tile
  to a.told try "$apps/told" view oracle --oracle Solis --grant oracle; to a.toldcheck check "$apps/told"; to a.help help menu; to a.help0 help; to a.bad new x-y --place wall; cd "$here"
  to a.remind try plugins/remind-me press oracle in 600 --oracle Solis --grant remind --lang en; to a.no try plugins/remind-me press oracle in 600 --oracle Solis --lang en
  check "desk plugin new --place oracle writes one that works" a.new '"ok":true' && check "  it builds" a.build '"ok":true' && check "  check knows the place: its word, and what it offers to send" a.check '"menu":\{"says":\["How far are you[^]]*\],"word":"44 min"\}' && check "  a made-up oracle's menu, by its name" a.view '"part":"say"' && check "  with a picture" a.view 'picture: .*how.png' && note "  that is one" "$(head -c 4 "$out/how.png" | tail -c 3)" PNG
  check "the word at the right of its line" a.row '"since":[0-9]+' && check "without the permission it hears of nobody" a.bare 'Nobody knows since when' && check "what it keeps for one" a.press 'You looked last' && check "  is not there for another" a.other '"part":"say"' 'You looked last' && check "nobody is called that" a.nobody 'there are Solis, Homekeeper' 'ends 0' && check "a place it does not have" a.tile 'does not stand in tile'
  check "a text that is too long is named, with its length" a.told 'all\[1\]: 660 characters. A text here has up to 500' && check "  by check, too" a.toldcheck 'up to 500' && check "  and one that would run a command" a.toldcheck 'runs a command on the computer'
  check "a wish to be reminded" a.remind '"remind":\{"at":[0-9]+\}' && check "  not without a yes" a.no '"why":"not granted","wish":"remind"' && check "the help has all of it, with a whole example" a.help 'PLACE|--place oracle' && check "  the words" a.help '"part": "say"' && check "the first help leads there" a.help0 'desk plugin help menu' && check "a place nobody knows" a.bad 'oracle \(in the menu of an oracle\) or tile' 'ends 0'
fi

if part one; then
  # Oracle One: the card says what a yes means, and what it means is what happens
  one="${ONE:-$(dirname "$exe")/OracleOne}"; h="$out/one"; mkdir -p "$h/canvas" "$h/github.com/demo-co/kettle-oracle"; export OC_NEXT_ONE_SOCK="$h/one.sock"; : > "$h/do"
  OC_NEXT_DATA="$h" "$one" --lang en --size 1240x820 --limit 200 --plugins none --ours plugins --do "wait=1;follow=$h/do" > "$h/said" 2>&1 & app=$!
  ask() { python3 -I -c 'import socket, sys
s = socket.socket(socket.AF_UNIX); s.settimeout(30); s.connect(sys.argv[1]); s.sendall(sys.argv[2].encode() + b"\n"); d = b""
while not d.endswith(b"\n"):
    x = s.recv(65536)
    if not x: break
    d += x
sys.stdout.write(d.decode())' "$OC_NEXT_ONE_SOCK" "$1" 2>&1; }
  does() { steps=$((${steps:-0} + 1)); printf '%s\n' "$@" "note=s$steps" >> "$h/do"; for _ in $(seq 300); do /usr/bin/grep -q "^NOTE s$steps$" "$h/said" && return; sleep 0.1; done; echo "FAIL  Oracle One did not do: $*"; n=$((n + 1)); }
  for _ in $(seq 200); do [ -S "$OC_NEXT_ONE_SOCK" ] && ask '{"do":"list"}' | /usr/bin/grep -q careful && break; sleep 0.1; done
  ask '{"do":"look","lang":"en"}' > "$out/n.look"; note "both are on from the first start, with the one wish that shows nothing" "$(jq -c '[.all[] | select(.id == "ready-words" or .id == "remind-me") | [.id, .state]]' "$out/n.look") $(jq -c '.plugins["remind-me"].granted' "$h/plugins/state.json")" '[["ready-words","on"],["remind-me","on"]] ["remind"]'
  (cd "$h/github.com/demo-co/kettle-oracle" && to n.add add "$apps/told"); check "another one is put in, and is off" n.add 'switched off'
  chat="s:00000000-0000-4000-8000-000000000002"; ask '{"do":"look","of":"'$chat'","lang":"en","wants":[{"id":"told","place":"oracle"}]}' > "$out/n.off"; note "before the yes it is asked nothing" "$(jq -c .views "$out/n.off")" '[]'
  does "wait=1" "plugin=told" "wait=1.5" "tree=$out/n.card.tree"; check "the yes-card says it in one plain sentence" n.card.tree 'It sees the one whose menu you open, while it is open. It writes to nobody' && check "  with a picture of a menu that does not exist" n.card.tree 'The one in this picture does not exist' && check "  and that it brings a line" n.card.tree 'A line in a menu'
  does "wait=.6" "press=Activate" "wait=1"; ask '{"do":"look","of":"'$chat'","lang":"en","wants":[{"id":"told","place":"oracle","open":true}]}' > "$out/n.bare"; check "a yes without that switch tells it of nobody" n.bare 'ORACLE null' 'Solis'
  does "plugin=none" "plugin=told" "wait=1" "press=It sees the one whose menu" "wait=1"; ask '{"do":"look","of":"'$chat'","lang":"en","wants":[{"id":"told","place":"oracle","open":true}]}' > "$out/n.told"; check "with it, of this one alone: name, state, computer, team, what it works on" n.told 'ORACLE .{0,9}about.*computer.*attic.*"o[0-9a-f]{10}.*made.*Solis.*state.*working.*team.*river' 'Petkeeper|Homekeeper|cwd|worktree|0000-4000'
  took() { ask '{"do":"list"}' | jq '.plugins[] | select(.id == "told") | .today.steps'; }; was="$(took)"; for _ in 1 2 3; do ask '{"do":"look","lang":"en"}' > /dev/null; sleep 2; done; note "while no menu is open it is asked nothing, and does nothing" "$(took)" "$was"
  ask '{"do":"look","of":"s:nobody","lang":"en","wants":[{"id":"told","place":"oracle"}]}' > "$out/n.nobody"; note "a chat that nobody knows is nobody's menu" "$(jq -c .views "$out/n.nobody")" '[]'; ask '{"do":"press","id":"told","place":"oracle","press":"count","value":"","lang":"en"}' > "$out/n.press"; check "a press without a menu is none" n.press 'nobody.s menu is open'
  ask '{"do":"press","id":"remind-me","of":"'$chat'","place":"oracle","press":"finished","value":"","lang":"en"}' > "$out/n.rem"; ask '{"do":"look","lang":"en"}' > "$out/n.bells"; note "Oracle One keeps the list, and says it to every page that asks" "$(jq -c '.bells | map([.chat, .soul, .remind.at])' "$out/n.bells")" '[["'$chat'","demo-co/solis-oracle",null]]'
  ask '{"do":"heard","of":"demo-co/solis-oracle"}' > /dev/null; ask '{"do":"look","lang":"en"}' > "$out/n.bells2"; note "what is not due yet is not over by looking" "$(jq -c '.bells | length' "$out/n.bells2")" 1
  echo quit >> "$h/do"; wait "$app" 2> /dev/null; unset OC_NEXT_ONE_SOCK
fi

if part speed; then
  for c in 14 40; do
    size=760x820 go "speed$c" "crowd=$c;wait=6;settled;level=sessions;work=on;wait=2;desk;speed=menu/Solis;key=esc;wait=.3;speed=menu/Solis;key=esc;wait=.3;speed=menu/River;key=esc;wait=.3;speed=menu/Solis;key=esc;wait=.3;speed=menu/Petkeeper" --plugins "$apps" --ours plugins
    best="$(sed -nE 's/^SPEED .* worked ([0-9]+) ms/\1/p' "$out/speed$c" | sort -n | sed -n 3p)"; echo "      $c oracles: $(sed -nE 's/^SPEED menu.(.*)/\1/p' "$out/speed$c" | tr '\n' ';')"; note "with $c oracles it is there within one frame of 60 (16 ms of a processor, the middle of five)" "$([ "${best:-99}" -le 16 ] && echo yes || echo "$best ms")" yes
  done
fi

echo "$good fine, $n not   ($out)"; exit $n
