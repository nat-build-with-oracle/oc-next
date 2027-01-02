#!/bin/bash
# Proves Bud and Bring, the two apps in the menu of an oracle that write one line for it (plugins/bud, plugins/bring; docs/plan-plugins.md), on made-up computers: no oracle is made, none is moved, and what
# would be sent is read from the made-up shell (`sent`). That nothing goes out before the press is the main thing here.
#   for p in OracleDesk OracleOne; do swift build --product $p; done; EXE=.build/debug/OracleDesk scripts/buds.sh      about two minutes; ends with the number of failures. Needs bun. PICS=folder keeps the pictures
# ONLY="try desk one": these parts alone. try (the commands, and every name) desk (the menu in Oracle Desk, and what is sent) one (off until one press in Oracle One)
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build/debug/OracleDesk}"; exe="$(cd "$(dirname "$exe")" && pwd)/$(basename "$exe")"; out="$(mktemp -d)"; pics="${PICS:-$out}"; n=0; day="2026-12-29 21:30"; unset OC_NEXT_ONE_SOCK
trap '{ kill $(jobs -p); wait; } 2> /dev/null' EXIT
check() { if /usr/bin/grep -Eq -- "$3" "$out/$2" 2> /dev/null && { [ -z "${4:-}" ] || ! /usr/bin/grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1   ($2: $(tail -c 300 "$out/$2" 2> /dev/null | tr '\n' ' '))"; n=$((n + 1)); fi; }
note() { [ "$2" = "$3" ] && echo "ok    $1" || { echo "FAIL  $1   ($2, not $3)"; n=$((n + 1)); }; }
to() { local f="$out/$1"; shift; OC_NEXT_DATA="$out/data" "$exe" tell plugin "$@" > "$f" 2>&1; echo "ends $?" >> "$f"; }
go() { local f="$1" s="$2"; shift 2; mkdir -p "$out/d-$f"; OC_NEXT_DATA="$out/d-$f" "$exe" --lang "${lang:-en}" --size 760x900 --limit 120 "$@" --do "settled;work=on;wait=.3;$s" > "$out/$f" 2>&1; }
part() { case " ${ONLY:-try desk one} " in *" $1 "*) echo "── $1"; return 0 ;; *) return 1 ;; esac; }

if part try; then
  for p in bud bring; do
    mkdir "$out/$p"; cp plugins/$p/*.ts plugins/$p/plugin.json "$out/$p/"; to $p.build build "$out/$p"; to $p.check check plugins/$p
    note "$p: its program is what its source makes" "$(cmp "$out/$p/plugin.wasm" plugins/$p/plugin.wasm 2>&1)" ""; check "  nothing of it is left out" $p.check '"left_out":\[\].*"ok":true'
    note "  its reader is the one of all" "$(cmp plugins/$p/json.ts plugins/ready-words/json.ts 2>&1)" ""
  done
  bud() { local f="$1" s="$2"; shift 2; to "$f" try plugins/bud "$@" --oracle Solis --grant oracle --lang "${lang:-en}" --store "$out/$s.st" --now "${at:-$day}"; }
  bud b.0 b view oracle --shot "$pics/bud-1-name.png"; check "Bud asks for a name, and offers nothing before" b.0 'A new oracle out of Solis.*"ask":"words"' '"say"'
  bud b.1 b press oracle name Kettle; check "with one it offers the line that only shows" b.1 '"all":\["/bud kettle --dry-run"\]' '"/bud kettle"'; bud b.1v b view oracle --shot "$pics/bud-2-look.png"
  bud b.2 b press oracle make; check "the one that makes it comes after one more press" b.2 '"all":\["/bud kettle"\]' 'dry-run'; bud b.2v b view oracle --shot "$pics/bud-3-make.png"
  at="2026-12-29 21:34" bud b.3 b view oracle; check "  and goes back to looking by itself" b.3 '/bud kettle --dry-run' '"/bud kettle"'
  at="2026-12-29 23:45" bud b.4 b view oracle; check "  later the name is gone, too" b.4 'Give it a name' '/bud'
  bud b.5 b press oracle look; check "one can go back to looking" b.5 '/bud kettle --dry-run' '"/bud kettle"'
  to b.river try plugins/bud view oracle --oracle River --grant oracle --lang en --store "$out/b.st" --now "$day"; check "in the menu of another one there is no name" b.river 'out of River' '/bud|kettle'
  bud b.early e press oracle make; check "nothing can be made before there is a name" b.early '"error"' '/bud'
  # every name: NAME|what it becomes, or the reason
  while IFS='|' read -r name line; do bud b.n n press oracle name "$name"; check "a name: $name" b.n "\"all\":\[\"/bud $line --dry-run\"\]"; done <<'N'
Night Watch|night-watch
kettle-oracle|kettle
  r2d2 |r2d2
N
  while IFS='|' read -r name why; do bud b.n n press oracle name "$name"; check "no name: ${name:0:30}" b.n "$why" '"say"|"/bud|--dry-run"\]'; done <<'N'
กาน้ำ|Only a-z, digits and -
kettle; ls|Only a-z, digits and -
../kettle|Only a-z, digits and -
-root|begin with a letter
2kettle|begin with a letter
kettle-|stands between letters
ket--tle|stands between letters
k|2 to 30 letters
abcdefghijklmnopqrstuvwxyzabcde|2 to 30 letters
Solis|called that already
N
  lang=th bud b.th t press oracle name กาน้ำ; check "in Thai, in plain words" b.th 'เป็นชื่อไม่ได้.*เพราะจะเป็นชื่อ repo' '"say"'; lang=th bud b.thv t view oracle --shot "$pics/bud-4-refused-th.png"
  to b.bare try plugins/bud press oracle name kettle --oracle Solis --lang en; check "without the permission it works, and knows no name" b.bare '/bud kettle --dry-run' 'Solis|not granted'

  bring() { local f="$1" s="$2"; shift 2; to "$f" try plugins/bring "$@" --oracle Solis --grant agents,oracle --lang "${lang:-en}" --store "$out/$s.st" --now "${at:-$day}"; }
  bring g.0 g view oracle --shot "$pics/bring-1-list.png"; check "Bring has a list, and offers nothing before a choice" g.0 '"value":"homekeeper".*"value":"petkeeper".*"value":"pulse".*"value":"river"' '"say"'; check "  without the one whose menu it is" g.0 . '"value":"solis"'
  bring g.1 g press oracle pick river; check "one of them" g.1 '"all":\["/herdr-bring river"\]'; bring g.1v g view oracle --shot "$pics/bring-2-line.png"
  at="2026-12-29 21:34" bring g.2 g view oracle; check "  a choice is not kept for long" g.2 'Who shall come here' 'herdr-bring'
  bring g.3 g press oracle list; check "  and can be another one" g.3 'Who shall come here' 'herdr-bring'
  bring g.4 g press oracle name "Garden Gate"; check "one that is not in the list, by name" g.4 '"/herdr-bring garden-gate"'
  while read -r name; do bring g.n m press oracle name "$name"; check "no name: $name" g.n 'cannot be a name' '"say"'; done <<'N'
-session x
river; ls
กาน้ำ
$(ls)
N
  echo '{"agents":[{"id":"1","name":"River","state":"free","computer":"attic"},{"id":"2","name":"River","state":"free","computer":"studio"},{"id":"3","name":"Solis","state":"free","computer":"studio"},{"id":"4","name":"น้ำ","state":"free","computer":"studio"}]}' > "$out/some.json"
  bring g.twice w view oracle --with "$out/some.json"; note "one at two computers stands there once, and who has no such name is left to the field" "$(/usr/bin/grep -o '"press":"pick","value":"[^"]*"' "$out/g.twice" | tr '\n' ' ') $(/usr/bin/grep -o 'attic +1' "$out/g.twice")" '"press":"pick","value":"river"  attic +1'
  python3 -I -c 'import json; print(json.dumps({"agents": [{"id": "s", "name": "Solis", "state": "free", "computer": "studio"}] + [{"id": f"k{i}", "name": f"Kettle {i:03}", "state": "free", "computer": "studio"} for i in range(200)]}))' > "$out/many.json"; bring g.many y view oracle --with "$out/many.json"; check "two hundred: forty of them, and the field above" g.many 'Someone else, by name.*Kettle 039' 'Kettle 040|stopped'
  to g.bare try plugins/bring view oracle --oracle Solis --lang en; check "without the permission there is the field alone" g.bare 'Write its name' '"rows"|River'
  lang=th bring g.th h view oracle --shot "$pics/bring-3-list-th.png"; check "in Thai" g.th 'ให้ใครมาที่นี่.*ตัวอื่น พิมพ์ชื่อ'
fi

if part desk; then
  apps="$out/apps"; mkdir "$apps"; cp -R plugins/deploys plugins/who-waits plugins/bud plugins/bring "$apps/"
  go budded "wait=2.5;hold=Solis;wait=.5;take=app:bud;wait=1.5;tree=$out/d1.tree;press=Give it a name;wait=.4;tree=$out/d1b.tree;type=Night Watch;key=return;wait=1.5;tree=$out/d2.tree;note=before;sent;press=Send to Solis;wait=2;sent;note=after;hold=Solis;wait=.5;take=app:bud;wait=1.5;tree=$out/d3.tree;press=Seen it;wait=1.5;tree=$out/d4.tree;sent;note=made;press=Send to Solis;wait=2;sent" --plugins "$apps"
  check "Bud in the menu of Solis" d1.tree 'Button "Give it a name"' 'Send to Solis' && check "  its field says what is wanted" d1b.tree 'Give it a name' 'Write your sentence'; check "  then the line stands there whole, with the app's own button" d2.tree '/bud night-watch --dry-run' && check "  and who gets it" d2.tree 'Button "Send to Solis on attic'
  check "after that it offers the same again, and the way on" d3.tree 'Seen it, make it' && check "  the one that makes it, alone" d4.tree '/bud night-watch' 'dry-run'
  note "nothing goes out without the press: 0, one press 1, the press on the way on 1, the second press 2" "$(/usr/bin/grep -oE '^SENT [0-9]+' "$out/budded" | tr '\n' ' ')" "SENT 0 SENT 1 SENT 1 SENT 2 "
  note "  and it is these two lines, letter for letter" "$(/usr/bin/grep -oE '/bud.*' "$out/budded" | tail -2 | tr '\n' '|')" "/bud night-watch --dry-run|/bud night-watch|"
  # round a face that is held: one press, and no list and no second More in between
  leaf="wait=2.5;stay=319,362,500;wait=.5;lines"
  go leafed "$leaf;tree=$out/l1.tree;press=A new oracle out;wait=1.5;tree=$out/l2.tree;lines;key=esc;wait=.5;lines" --plugins "$apps" --ours plugins; go bare "$leaf"  --plugins none
  check "held, Bud stands round the face, before More" leafed '^RING Solis@attic .* sprout [-0-9,]+ app:bud [-0-9,]+ list ' && check "  a press on it is at the name" l2.tree 'Button "Give it a name"' && check "  Esc leads to the list" leafed '^MENU Solis@attic'
  check "  and there it is the first of the apps" leafed '(Pin|Oracle One), Bud, Bring,'
  check "who has no Bud has no leaf there" bare '^RING Solis@attic .* list ' ' app:bud '
  # its weight (plugin.json says 45): the person's word counts more, for the ring and for the list, and two stand there at most
  one="stay=319,362,500;wait=.5;lines;key=esc;wait=.5;hold=Solis;wait=.5;lines"
  go weighed "wait=2.5;ringed;weigh=bud/5;weigh=bring/25;ringed;$one" --plugins "$apps" --ours plugins; go out "wait=2.5;weigh=bud/0;weigh=bring/0;ringed;$one" --plugins "$apps" --ours plugins; go three "wait=2.5;weigh=bring/15;weigh=who-waits/1;ringed;weigh=bud/0;ringed;weigh=bud/;ringed" --plugins "$apps" --ours plugins
  check "the plugin says 45, and then the person 5 and 25" weighed '^RINGED bud 45$' && check "  both are there" weighed '^RINGED bud 5, bring 25$' && check "  before Chat, and after Last shot" weighed '^RING Solis@attic .*places . app:bud [-0-9,]+ chat [-0-9,]+ (shot [-0-9,]+ )?app:bring [-0-9,]+ task '
  check "taken out, the ring has none" out '^RINGED $' && check "  not one" out '^RING Solis@attic .*places . chat .* list ' ' app:[a-z-]+ [0-9]+,' && check "  and in the list they are still" out '^MENU Solis@attic.*Bud'
  note "one that has no line for an oracle does not get in; what the person takes back is as the plugin says" "$(/usr/bin/grep '^RINGED' "$out/three" | tr '\n' '|')" "RINGED bring 15, bud 45|RINGED bring 15|RINGED bring 15, bud 45|"
  # one that an oracle made, with a wish of its own: it stands there only once the person brings it in
  cp -R "$apps" "$out/more"; cp -R scripts/context/told "$out/more/"; cp plugins/deploys/json.ts "$out/more/told/"; to told.build build "$out/more/told"
  python3 -I -c 'import json,sys; f=sys.argv[1]; j=json.load(open(f)); j["ring"]={"weight":1}; json.dump(j,open(f,"w"))' "$out/more/told/plugin.json"
  go stranger "wait=2.5;ringed;weigh=told/5;ringed;$one" --plugins "$out/more" --ours plugins
  check "one that did not come with the app is not in the ring by its own word" stranger '^RINGED bud 45$' && check "  by the person's it is" stranger '^RINGED told 5, bud 45$' && check "  and stands first" stranger '^RING Solis@attic .*places . app:told [-0-9,]+ chat '
  go brought "wait=2.5;hold=Solis;wait=.5;take=app:bring;wait=1.5;tree=$out/e1.tree;press=River;wait=1.5;tree=$out/e2.tree;sent;press=Send to Solis;wait=2;sent" --plugins "$apps"
  check "Bring in the menu of Solis: who there is" e1.tree 'Button "River' 'Send to Solis|Button "Solis, (attic|studio)' && check "  the line, whole" e2.tree '/herdr-bring river'
  note "  nothing before the press, and one line after it" "$(/usr/bin/grep -oE '^SENT [0-9]+|/herdr-bring.*' "$out/brought" | tr '\n' '|')" "SENT 0|SENT 1|/herdr-bring river|"
  go asks "wait=2.5;hold=Homekeeper;wait=.5;take=app:bring;wait=1.5;press=River;wait=1.5;tree=$out/f1.tree;press=Send to Homekeeper;wait=1;sent" --plugins "$apps"
  check "while one asks something, the line waits" f1.tree 'Answer it first' && check "  and nothing is sent" asks '^SENT 0'
  lang=th go thai "wait=2.5;hold=Solis;wait=.5;take=app:bud;wait=1.5;press=ตั้งชื่อ;wait=.4;type=กาน้ำ;key=return;wait=1.5;tree=$out/t1.tree;sent" --plugins "$apps"; check "in Thai a name that cannot be one is refused" t1.tree 'กาน้ำ” เป็นชื่อไม่ได้' 'ส่งให้' && check "  and nothing is sent" thai '^SENT 0'
fi

if part one; then
  one="${ONE:-$(dirname "$exe")/OracleOne}"; h="$out/one"; mkdir -p "$h/canvas"; export OC_NEXT_ONE_SOCK="$h/one.sock"; : > "$h/do"; steps=0
  OC_NEXT_DATA="$h" "$one" --lang en --size 1240x820 --limit 120 --plugins none --ours plugins --do "wait=1;follow=$h/do" > "$h/said" 2>&1 & app=$!
  ask() { python3 -I -c 'import socket, sys
s = socket.socket(socket.AF_UNIX); s.settimeout(30); s.connect(sys.argv[1]); s.sendall(sys.argv[2].encode() + b"\n"); d = b""
while not d.endswith(b"\n"):
    x = s.recv(65536)
    if not x: break
    d += x
sys.stdout.write(d.decode())' "$OC_NEXT_ONE_SOCK" "$1" 2>&1; }
  does() { steps=$((steps + 1)); printf '%s\n' "$@" "note=s$steps" >> "$h/do"; for _ in $(seq 300); do /usr/bin/grep -q "^NOTE s$steps$" "$h/said" && return; sleep 0.1; done; echo "FAIL  Oracle One did not do: $*"; n=$((n + 1)); }
  for _ in $(seq 200); do [ -S "$OC_NEXT_ONE_SOCK" ] && ask '{"do":"list"}' | /usr/bin/grep -q careful && break; sleep 0.1; done
  state() { ask '{"do":"look","lang":"en"}' | jq -c '[.all[] | select(.id == "bud" or .id == "bring") | [.id, .state]] | sort'; }
  note "both come with the app, and are off at first" "$(state)" '[["bring","off"],["bud","off"]]'
  for p in bud bring; do does "plugin=none" "plugin=$p" "wait=1" "tree=$out/o.$p.tree" "press=Activate" "wait=1"; check "the card of $p: one press is enough" o.$p.tree 'Button "Activate"' 'Activate without'; done
  note "  after it they are on, with what they want" "$(state) $(jq -c '[.plugins.bud.granted, .plugins.bring.granted]' "$h/plugins/state.json")" '[["bring","on"],["bud","on"]] [["oracle"],["agents","oracle"]]'
  echo quit >> "$h/do"; wait "$app" 2> /dev/null
fi
echo "$n failures   $out"; exit "$n"
