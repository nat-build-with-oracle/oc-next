#!/bin/bash
# What nobody has read yet (Sources/OracleDesk/UnreadPage.swift, OracleCore/Unread.swift): the list behind "16 done, unread" in the head, and that what is read in one app or on one device is read in all of them.
# The real apps on made-up computers, without a mouse: Oracle Desk alone, beside the Oracle One of the same Mac, and as a device that comes in through its door. No network, and nothing of yours is touched.
#   for p in OracleDesk OracleOne; do swift build --product $p; done; BIN=.build/debug scripts/unread.sh      a minute and a half; ends with the number of failures. SHOTS=DIR takes pictures
set -uo pipefail
cd "$(dirname "$0")/.."
bin="${BIN:-.build-one/debug}"; case "$bin" in /*) ;; *) bin="$PWD/$bin";; esac; out="$(mktemp -d /tmp/oc-unread.XXXXXX)" || exit 2; n=0; port="${PORT:-4860}"; line=$((port + 1)); all=()
quit() { kill "${all[@]}" 2> /dev/null; wait 2> /dev/null; [ -n "${KEEP:-}" ] && echo "kept: $out" || rm -r "$out"; }
trap quit EXIT; trap 'exit 130' INT TERM
check() { if grep -Eq -- "$3" "$out/$2" 2> /dev/null && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1"; n=$((n + 1)); fi; }
is() { if [ "$2" = "$3" ]; then echo "ok    $1"; else echo "FAIL  $1: $2, not $3"; n=$((n + 1)); fi; }
s() { printf '00000000-0000-4000-8000-%012d' "$1"; }
part() { awk -v p="NOTE $2" '$0 == p { on = 1; next } /^NOTE / { on = 0 } on' "$out/$1" > "$out/$1.$2"; }
shot() { [ -z "${SHOTS:-}" ] || printf ';shot=%s/%s.png' "$SHOTS" "$1"; }
go() { local name="$1" steps="$2"; shift 2; (env "$@" OC_NEXT_DATA="$out/$name.data" "$bin/OracleDesk" --lang "${LANG_:-en}" --look "${LOOK:-dark}" --size "${SIZE:-760x820}" --limit "${LIMIT:-60}" ${MORE:-} --do "settled;$steps;wait=.1" > "$out/$name" 2>&1) & }

# ── the rule, on last lines and marks written for this: one session for each case. It began an hour ago ──
mkdir -p "$out/rule.data"
python3 -I - "$out/rule.data" <<'P'
import json, sys, time
now = time.time() * 1000; ago = lambda m: now - m * 60_000
lasts, marks = {}, {"s:start": str(int(ago(60)))}
def one(n, ids, reply, last, said, asked=None, mark=None, by="oracle"):
    id = "00000000-0000-4000-8000-%012d" % n; words = "case %d" % n; line = lambda i, w: {"id": i + "·" + str(len(w)), "author": "oracle", "text": w, "failed": False}
    lasts[id] = {"modified": 0, "last": dict(line(last, words + " last"), author=by), "ids": ids, "at": ago(said), "v": 3}
    if reply: lasts[id].update(reply=reply, answer=line(reply, words))
    if asked is not None: lasts[id].update(hand=ago(asked), direct=ago(asked))
    if mark is not None: marks["s:" + id] = mark
one(21, ["a", "b"], "b", "b", 10, 70)                                  # Tide, studio: nobody opened it, and it said this after the beginning
one(22, ["a", "b"], "b", "b", 120, 125)                                # Ember, studio: the same, before it
one(24, ["a", "b"], "b", "b", 10, 20, "b·12")                          # Kettle, studio: read to the end
one(27, ["a", "b"], "b", "b", 10, 20, "a·7")                           # Ledger, studio: read up to the answer before
one(28, ["a", "b", "c"], "b", "c", 10, 20, "b·7")                      # Orchard, studio: read, and then it only spoke to another agent
one(30, ["a", "b"], "b", "b", 10, 20, "b·3")                           # Beacon, attic: the answer that was read has grown
one(33, ["a", "b"], None, "b", 10)                                     # Tide, attic: no person ever asked it anything
one(34, ["a", "b", "c"], "b", "c", 10, 20)                             # Ember, attic: asked after the beginning, and it spoke to another agent since
one(36, ["a", "b", "c"], "b", "c", 10, 120)                            # Kettle, attic: answered before the beginning, only the rest is new
one(39, ["a", "b"], "b", "b", 120, 125, "")                            # Ledger, attic: put back to unread by hand
one(42, ["a", "b"], "b", "x", 10, 20, "a·7", by="me")                  # Beacon, attic: the last word is the person's
for n in (3, 45, 46, 48): one(n, ["a"], "a", "a", 10, 20, "a·%d" % len("case %d last" % n))
json.dump(lasts, open(sys.argv[1] + "/lasts.json", "w")); json.dump({"marks": marks}, open(sys.argv[1] + "/state.json", "w"))
P
MORE="--clerk /usr/bin/false" go rule "wait=.5;unread;desk"

# ── the page, alone ──
# (at first with nothing open, then the list, and closed again in every way there is)
go ways "wait=.6;tree=$out/shut.tree;note=first;unread;press=16 done, unread;wait=.5;tree=$out/open.tree;note=open;unread;press=16 done, unread;wait=.5;tree=$out/again.tree;note=second;unread;press=16 done, unread;wait=.4;key=esc;wait=.4;note=esc;unread;unread=on;wait=.3;key=cmd+shift+h;wait=.4;note=home;unread;unread=on;wait=.3;level=tasks;wait=.4;note=page;unread;press=16 done, unread;wait=.5;note=back;unread;lit;press=Teams;wait=.3;turn;wait=.4;note=turn;unread"
# a press opens the chat, and it is read; the row stays, grey, until the next one is pressed; Esc is for the chat first, then for the list
SIZE=1100x860 go press "unread=on;wait=.5;press=Solis, move db;wait=1.4;tree=$out/press.tree;note=one;unread;talk;press=Tide, Sorting the birthday photos, studio;wait=1.4;note=two;unread;talk;key=esc;wait=.8;note=esc1;unread;two;key=esc;wait=.5;note=esc2;unread"
# one is cleared where it stands, and nobody is opened; all of them, and back again; and after a moment there is no way back
go clear "unread=on;wait=.4;hover=unread:$(s 21);wait=.3;tree=$out/hover.tree;press=Read;wait=.5;note=one;unread;two;hover=;press=All read;wait=.6;tree=$out/none.tree;note=all;unread;press=Undo;wait=.6;tree=$out/undone.tree;note=undo;unread;press=All read;wait=13;tree=$out/late.tree;note=late;unread"
# who is open before one's eyes is read as it speaks, and never counted; behind another app it is not; and what was opened elsewhere on the page counts as well
go eyes "watch=Solis/2;wait=1.5;note=opened;unread;stand=small;wait=.4;front=off;watch=Tide/1;wait=1.4;note=behind;unread;front=on;wait=.5;note=front;unread;stand=small;front=off;watch=Kettle/1;wait=.6;mission;front=on;wait=1.2;note=mission;unread"
# a crowd: only those are laid out whom one sees
LIMIT=90 go many "crowd=400;wait=4;unread=on;wait=1;tree=$out/many.tree;unread"
# on the page it is as large as it is: narrow, wide, a tablet; in both languages
if [ -n "${SHOTS:-}" ]; then
  LANG_=th SIZE=1100x860 go s1 "watch=Solis/1;wait=1.5;unread=on;wait=.6;hover=unread:$(s 21)$(shot wide-th)"; LANG_=th LOOK=light go s2 "unread=on;wait=.6;hover=unread:$(s 24)$(shot usual-th-light)"
  go s3 "unread=on;wait=.6;press=All read;wait=.6$(shot none-en)"; LANG_=th LOOK=light SIZE=420x900 go s4 "unread=on;wait=.6;hover=unread:$(s 21)$(shot narrow-th-light)"
  SIZE=1100x860 LOOK=light go s5 "unread=on;wait=.6;press=Tide, Sorting the birthday photos, studio;wait=1.5$(shot pressed-en-light)"; LANG_=th go s6 "unread=on;wait=.6$(shot usual-th)"
fi
SIZE=420x900 go narrow "unread=on;wait=.8;tree=$out/narrow.tree$(shot narrow-en)"
wait
part press one; part press two; part press esc1; part press esc2; for p in first open second esc home page back turn; do part ways $p; done; for p in one all undo late; do part clear $p; done; for p in opened behind front mission; do part eyes $p; done

has() { grep -Eo "^  (ROW|READ) .*" "$out/$1" | awk -F ' \\| ' '{ sub(/^  /, "", $1); print $1 "@" $3 }' | sort | paste -s -d , -; }
is "the rule: whom nobody has read, and nobody else" "$(has rule)" "ROW Beacon@attic,ROW Ember@attic,ROW Ledger@attic,ROW Ledger@studio,ROW Orchard@attic,ROW Tide@studio"
check "  the words are those to the person, not the last to another agent" rule '^  ROW Ember .* case 34$'
check "  one whose words nobody knows stands there by herdr's word alone" rule '^  ROW Orchard .*[|] -$'
check "  the number in the head is the same" rule '^DESK .* done 6 ' && check "  and whoever is read is ready" rule '^DESK .* free 24$'

check "closed, there is only the number" ways.first '^UNREAD 16 closed' && check "a press on it opens the list" ways.open '^UNREAD 16 open'
is "  everybody who has finished is in it" "$(grep -c '^  ROW ' "$out/ways.open")" 16
check "  who, which work, where, when and the words" open.tree 'Button "Solis, move db . Moving the database, garden ada, 3 h, It is moved'
is "  the last to speak stands on top" "$(grep '^  ROW ' "$out/ways.open" | head -2 | awk '{ print $2 }' | paste -s -d ' ' -)" "Solis Tide"
head() { grep -E '^(Button|MenuButton|PopUpButton|StaticText) "(New session|Find an oracle|Home|Tasks.*|Teams|Apps.*|Canvas.*|7 working|14 ready|1 waiting for you|38 sessions .*|At work.*)"' "$out/$1" | sed 's/, 1 waiting for you" at \(.*\) size 6/" at \1 size 6/' | sort | cut -c1-120; }
is "  and the head stands as it stood ($(head shut.tree | grep -c .) things)" "$(head open.tree)" "$(head shut.tree)"
check "  those at work are one line" open.tree 'Button "At work' 'Button "Homekeeper, garden, waiting' && check "  the computers are not there" open.tree 'Button "All read"' 'Button "attic,'
check "a second press closes it" ways.second '^UNREAD 16 closed' && is "  and the page is as it was" "$(sed 's/ at .*//' "$out/again.tree" | sort | shasum | cut -c1-12)" "$(sed 's/ at .*//' "$out/shut.tree" | sort | shasum | cut -c1-12)"
check "Esc closes it" ways.esc '^UNREAD 16 closed' && check "the way home closes it" ways.home '^UNREAD 16 closed' && check "another page closes it" ways.page '^UNREAD 16 closed'
check "a press on the number of another page leads to the list" ways.back '^UNREAD 16 open' && check "  which is the list" ways.back '^LIT teams' && check "the button for the thumb closes it" ways.turn '^UNREAD 16 closed'

check "a press on a row opens its chat, and it is read" press.one '^UNREAD 15 open' && check "  the one place that was meant" press.one '^WATCH Solis@garden ada open'
check "  its row stays, and is marked as read" press.one '^  READ Solis ' && check "  the head has one less" press.tree 'Button "15 done, unread"'
check "the next press opens the next, and the row before it goes" press.two '^  READ Tide ' '^  READ Solis ' && check "  one less again" press.two '^UNREAD 14 open'
check "Esc is for the chat first" press.esc1 '^UNREAD 14 open' '^TWO [A-Z]' && check "  and then for the list" press.esc2 '^UNREAD 14 closed'

check "under the pointer a row can be cleared" hover.tree 'Button "Read"' && check "  then it is one less" clear.one '^UNREAD 15 open' && check "  and nobody was opened" clear.one '^UNREAD' 'Tide.*open'
check "All read clears all of them" clear.all '^UNREAD 0 open undo' && check "  the page says so" none.tree 'All of it is read' '"All read"' && check "  and so does every tick" none.tree 'StaticText "0, done, unread"|0 done, unread' '[1-9][0-9]* done, unread|, done, unread'
check "Undo brings all of them back" clear.undo '^UNREAD 15 open' && check "  with the words" undone.tree 'Button "Solis, move db'
check "after a moment there is no way back any more" clear.late '^UNREAD 0 open of' && check "  and no button for it" late.tree 'All of it is read' 'Button "Undo"'

check "a chat that was opened anywhere on the page is read" eyes.opened '^UNREAD 15 closed'
check "behind another app nobody reads" eyes.behind '^UNREAD 15 closed' && check "  and in front again it is read" eyes.front '^UNREAD 14 closed'
check "a mission that lies over the words is not the words" eyes.mission '^UNREAD 14 closed'
laid="$(grep -cE '^Button "[A-Z][a-z0-9]+, .*(studio|attic|garden ada|garden)(, [0-9]+ (min|h|d))?,' "$out/many.tree")"; total="$(grep -c '^  ROW ' "$out/many")"
is "of a crowd only those whom one sees are laid out ($laid of $total)" "$([ "$total" -gt 100 ] && [ "$laid" -gt 3 ] && [ "$laid" -lt 40 ] && echo yes)" yes
wide() { awk -v w="$2" '/^(Button|StaticText)/ { split($0, p, "\" at "); split(p[length(p)], q, /[ ,x]/); if (q[1] + q[4] > w + 1) { print; bad = 1 } } END { exit bad }' "$out/$1" > "$out/over"; }
is "narrow, nothing stands out at the side" "$(wide narrow.tree 420 && echo yes)" yes && check "  the computer is read, and the time" narrow.tree 'Button "Tide, Sorting the birthday photos, studio, 3 h'

# ── beside Oracle One of the same Mac, and on a device through its door ──
mkdir -p "$out/mac" "$out/dev"; echo '{"marks":{"s:'"$(s 3)"'":""}}' > "$out/mac/state.json"; : > "$out/one.do"; : > "$out/mac.do"; : > "$out/far.do"
OC_NEXT_DATA="$out/mac" "$bin/OracleOne" --lang en --size 900x700 --limit 170 --clerk /usr/bin/false --door "$port" --do "wait=2;follow=$out/one.do" > "$out/one" 2>&1 & all+=($!)
python3 scripts/battery/line.py "$line" "$port" "$out/line" & all+=($!)
for _ in $(seq 80); do curl -s -o /dev/null "http://127.0.0.1:$line/one/door?n=1" && break; sleep .2; done
OC_NEXT_DATA="$out/mac" "$bin/OracleDesk" --lang en --look dark --size 760x820 --limit 160 --clerk /usr/bin/false --do "settled;follow=$out/mac.do" > "$out/desk" 2>&1 & all+=($!)
OC_NEXT_DATA="$out/dev" "$bin/OracleDesk" --lang en --look dark --size 834x1150 --limit 160 --far "http://127.0.0.1:$line" --do "settled;follow=$out/far.do" > "$out/far" 2>&1 & all+=($!)
# steps for one of the three, and all it says to them
tell() { local f="$out/$1.do" to="$out/$2" i; i="said$RANDOM$RANDOM"; printf '%s\n' "$3" "note=$i" | tr ';' '\n' >> "$f"; for _ in $(seq 250); do grep -q "^NOTE $i$" "$to" && break; sleep .1; done; awk -v p="NOTE $i" '$0 == p { exit } /^NOTE / { x = ""; next } { x = x $0 "\n" } END { printf "%s", x }' "$to"; }
mark() { jq -r --arg k "s:$(s "$1")" '.marks[$k] // "none"' "$out/$2/state.json"; }
number() { sed -nE 's/^UNREAD ([0-9]+) .*/\1/p'; }
# until COMMAND says WHAT, ten seconds at most
until_() { local what="$1" x; shift; for _ in $(seq 100); do x="$("$@")"; [ "$x" = "$what" ] && break; sleep .1; done; echo "$x"; }
row() { tell one one "list" | sed -nE "s/^ROW s:$(s "$1") .*(unread=[a-z]+).*/\1/p"; }
far() { tell far far "unread" | number; }

is "Oracle One of the Mac has a dot at one" "$(until_ unread=true row 3)" unread=true
is "a device hears from its Mac where it begins, and counts the same" "$(until_ 1 far)" 1
is "  it wrote that down as its Mac has it" "$(jq -r '.marks["s:start"]' "$out/dev/state.json")" "$(jq -r '.marks["s:start"]' "$out/mac/state.json")"
# opened, closed, opened, scrolled: nothing is asked for it. (What it asks for the plugins, with the list or without it, is another matter)
from="$(date +%s)"; sleep 1; tell far far "unread=on;wait=.6;tree=$out/far.tree;unread=off;wait=.4;unread=on;wait=.4;wheel=300,700,-300;wait=.4;unread=off;wait=.6" > /dev/null; sleep 1; to="$(date +%s)"
is "opened, closed and scrolled on a device it asks the Mac nothing" "$(awk -v a="$from" -v b="$to" '$1 >= a && $1 <= b && $4 != "/one/plugins" { n += $5 } END { print n + 0 }' "$out/line")" 0
check "  and it is all there" far.tree 'Button "Solis, move db .*, 3 h, It is moved'
# read on the device: at the Mac too, in both apps
tell far far "unread=on;wait=.4;press=Solis, move db;wait=.6" > /dev/null
is "read on a device it is read at the Mac" "$(until_ yes sh -c 'jq -r ".marks[\"s:$1\"]" "$2" | grep -Eq "^3-1" && echo yes' - "$(s 3)" "$out/mac/state.json")" yes
is "  the dot in Oracle One goes" "$(until_ unread=false row 3)" unread=false
mac() { tell mac desk "unread" | number; }
is "  and the number of Oracle Desk there follows" "$(until_ 15 mac)" 15
# River answers while its chat stands open: it is read as it comes. Closed again before Oracle One has noted it, it stays read
seen() { local x=""; for _ in $(seq "$1"); do x="$x $(far)"; sleep .5; done; echo "$x" | tr ' ' '\n' | grep . | sort -u | paste -s -d ' ' -; }
tell far far "unread=off;watch=River/1;wait=1;reply=Is it cold? You can read it later;appears=Got it;wait=.3;stand=small" > /dev/null
is "who answers before one's eyes is never counted, also when one closes the chat at once" "$(seen 40)" 0
is "  and it has answered" "$(tell far far "watch=River/1;wait=.8;talk" | grep -c 'Got it')" 1
is "  with a mark at the Mac" "$(until_ yes sh -c 'jq -r ".marks[\"s:$1\"] // \"\"" "$2" | grep -Eq "^[0-9A-F-]{36}" && echo yes' - "$(s 4)" "$out/mac/state.json")" yes
# two answer while nobody looks
tell far far "stand=small;watch=River/2;wait=.8;reply=Does it send? I read it later;wait=.2;watch=River/1;wait=.6;reply=Once more, read it later;wait=.2;stand=small" > /dev/null
is "answers that nobody saw are counted" "$(until_ 2 far)" 2
is "  in Oracle One, too, as one of them was read there before" "$(until_ unread=true row 4)" unread=true
tell far far "unread=on;wait=.4;press=All read;wait=.5" > /dev/null
is "All read on the device: none is left" "$(far)" 0; is "  the dot in Oracle One goes" "$(until_ unread=false row 4)" unread=false
tell far far "press=Undo;wait=.5" > /dev/null
is "Undo: both are back" "$(far)" 2; is "  and so is the dot" "$(until_ unread=true row 4)" unread=true
# read in Oracle One: the device follows
tell one one "open=s:$(s 4);wait=1" > /dev/null
is "read in Oracle One it is read on the device" "$(until_ 1 far)" 1

# ── a Mac begins at the moment it first knows the rule, once, and writes it nowhere else ──
mkdir -p "$out/home" "$out/live"; echo '{"accounts":[],"purrbots":[],"asksHerdr":false}' > "$out/live/places.json"; echo '{"marks":{"s:x":"1"},"pinned":["p"]}' > "$out/live/state.json"
live() { env -i HOME="$out/home" CFFIXED_USER_HOME="$out/home" SHELL=/bin/bash TMPDIR="${TMPDIR:-/tmp}" PATH=/usr/bin:/bin OC_NEXT_DATA="$out/live" OC_NEXT_CONTACTS="$out/none" "$bin/OracleDesk" --live --lang en --look dark --size 760x820 --limit 30 --do "wait=1" > "$out/live.txt" 2>&1; jq -r '.marks["s:start"]' "$out/live/state.json"; }
a="$(live)"; b="$(live)"; is "a Mac begins now, not with its past" "$([ $(($(date +%s) - a / 1000)) -lt 60 ] && echo yes)" yes; is "  and only once" "$b" "$a"
is "  nothing else in the shared state is touched" "$(jq -c '[.marks["s:x"], .pinned]' "$out/live/state.json")" '["1",["p"]]'
echo "$n failures"; exit "$n"
