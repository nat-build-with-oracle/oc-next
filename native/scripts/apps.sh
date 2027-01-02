#!/bin/bash
# Proves the bar, Apps, the page of an app and the button for the thumb (docs/design-lab.md) in the real Oracle Desk, on made-up computers and with a stand-in for Oracle One
# (apps/one.py) that has apps in every state. Nothing is seen on the screen, nothing of the person's is touched, and two run at a time at most.
#   swift build --scratch-path .build-one --product OracleDesk && scripts/apps.sh      about a minute and a half; EXE=… for another build. Ends with the number of failures
#   scripts/apps.sh pictures FOLDER                                                     the pages as pictures, 760 dark English and 1440 light Thai
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-one/debug/OracleDesk}"; out="$(mktemp -d)"; n=0
trap 'kill $(jobs -p) 2> /dev/null' EXIT
# NAME STEPS: a run with its own stand-in (kind=new|few|many), its own folder and its own settings. It says what it was asked in NAME.log. canvas=yes: with the made-up canvases of the
# made-up computers. (A folder for canvases that is there already keeps them away)
one() {
  local s="$out/$1.sock" d="$out/$1.data" p; mkdir -p "$d"; [ -n "${canvas:-}" ] || mkdir "$d/canvas"
  [ "${kind:-}" = none ] || { python3 -I scripts/apps/one.py "$s" "${lang:-en}" "${kind:-many}" "$out/$1.log" & p=$!; for _ in $(seq 50); do [ -S "$s" ] && break; sleep 0.1; done; }
  OC_NEXT_ONE_SOCK="$s" OC_NEXT_DATA="$d" "$exe" --demo --plugins none --lang "${lang:-en}" --look "${look:-dark}" --size "${size:-760x820}" --limit 90 --do "settled;wait=.4;$2" > "$out/$1" 2>&1
  [ -z "${p:-}" ] || kill "$p"
}
go() { while [ "$(jobs -rp | wc -l)" -ge 2 ]; do sleep 0.1; done; one "$@" 2> /dev/null & }
if [ "${1:-}" = pictures ]; then
  mkdir -p "$2"; to="$(cd "$2" && pwd)"
  shots() { for x in "bar few wait=.1" "apps few level=apps" "apps-all many place=deploys;place=plan-left;level=apps" "newcomer new level=apps" "bills few level=bills" "canvas few level=canvas" "deploys few place=deploys;level=deploys" "thumb many rclick=60,$1" "unfed many level=rain"; do set -- "$1" $x; kind="$3" go "$2-$tag" "$4;wait=1;shot=$to/$2-$tag.png"; done; }
  export canvas=yes
  tag=760-dark-en shots 776; tag=1440-light-th lang=th look=light size=1440x900 shots 856; tag=420-dark-th lang=th size=420x740 shots 704; wait; ls "$to"; exit 0
fi
t="tree=$out"
# ── Apps ──
# (what lies on the shelf stands above the tiles, and only a tile that is seen asks)
size=760x1100 go apps "level=apps;wait=.5;packs;$t/apps.tree;press=Activate Kiln;wait=.4;press=Look at version 3 of Sun;wait=2.4;press=My week;wait=2.4;press=Activate Waits longest;wait=.4"
go free "level=apps;wait=.5;press=Activate Deploys;wait=.7;packs;$t/free.tree;press=Deploys, 1 waiting;wait=.6;packs;$t/free2.tree"
go glide "level=apps;wait=.8;wheel=380,600,-3000;wait=.6;press=Activate Deploys;wait=1.5;$t/glide.tree"
go rest "level=apps;wait=.5;press=Let Cat;wait=.8;$t/rest.tree;away=rain;away=works;wait=.4;packs;$t/rest2.tree;press=Put Rain back;press=Put Projects back;wait=.4;packs"
kind=new go new "level=apps;wait=.5;$t/new.tree;press=Copy a request"
go make "level=apps;wait=.5;press=New app;wait=.4;$t/make.tree;press=New app;wait=.2;$t/make2.tree;level=teams;level=apps;wait=.3;$t/make3.tree"
# what runs the oracles: a card for each kind, drawn from the table of the kinds and from what was found on the computers
go kinds "level=apps;wait=1;$t/kinds.tree;press=What works with Codex + omx;wait=.5;$t/kind1.tree;press=Close;wait=.4;press=What works with omp;wait=.5;$t/kind2.tree;key=esc;wait=.5;$t/kind3.tree;press=What works with Claude Code;wait=.5;$t/kind4.tree"
kind=odd go odd "wait=.3;signs;$t/odd1.tree;level=apps;wait=.4;$t/odd.tree"
# ── the first page is as it was before there were apps. What an app is stands in Apps, once ──
kind=few go first "wait=1;$t/first.tree;turn;wait=.3;$t/first2.tree"; kind=new go told "level=apps;wait=.6;$t/told.tree;press=Put this line away;wait=.4;$t/told2.tree;level=teams;level=apps;wait=.4;$t/told3.tree"
kind=few go home "level=apps;wait=.6;first.on=bills;wait=.6;packs;$t/home.tree;turn;wait=.4;$t/home2.tree;level=computers;wait=.4;press=Fold the apps;wait=.4;$t/home3.tree;first.off=bills;wait=.4;packs;$t/home4.tree"
go find "level=apps;wait=.4;click=200,199;type=garden;wait=.3;$t/find.tree;key=esc;wait=.2;key=cmd+f;wait=.3;type=บิล;wait=.3;$t/find2.tree;key=return;wait=.5;packs;key=cmd+0;wait=.3;$t/find3.tree;key=cmd+0;wait=.3;type=zebra;wait=.3;$t/find4.tree"
# ── the bar ──
for w in 420 600 760 1000 1180 1440; do size="${w}x820" go "bar$w" "wait=.2;packs;$t/bar$w.1;level=bills;wait=.4;lit;$t/bar$w.2;level=apps;wait=.3;lit;$t/bar$w.3;level=tasks;wait=.3;lit"; done
size=1440x820 kind=new go words "wait=.2;$t/words.tree"
go keys "key=cmd+6;wait=.3;packs;bar.on=timber;key=cmd+7;wait=.3;packs;key=cmd+3;wait=.3;packs;key=cmd+0;wait=.3;packs;turn;packs"
go kept "bar.on=bills;wait=.3;packs;level=bills;wait=.3;lit;bar.on=timber;wait=.3;packs;lit;away=timber;packs;place=timber;bar.off=timber;packs"
# the list has one sign. The way it is grouped by choice is the first page; the button for the thumb only walks past the others
go one "wait=.3;lit;$t/one1.tree;turn;wait=.3;lit;$t/one2.tree;turn;turn;wait=.3;lit;$t/one3.tree;press=Projects;wait=.3;lit;level=works;wait=.3;lit;$t/one4.tree;level=apps;press=Projects;wait=.3;lit"
go back "level=computers;unfold=attic;wait=.3;level=tasks;wait=.3;press=Computers;wait=.3;$t/back.tree;packs;level=apps;away=computers;away=works;wait=.3;packs;lit;away=teams;away=sessions;packs"
# (its menu is the system's own, and asked for with the mouse and the keys: six times, because a busy Mac loses half of the presses. Where the sign stands is read in a first run)
one ways0 "level=teams;wait=.4;$t/ways0.tree"
at="$(sed -n 's/^MenuButton "Teams" at \([0-9]*\),\([0-9]*\) size \([0-9]*\)x\([0-9]*\).*/\1 \2 \3 \4/p' "$out/ways0.tree" | tail -1 | awk '{ print int($1 + $3 / 2) "," int($2 + $4 / 2) }')"; third="click=${at:-1,1};wait=.8;key=down;wait=.1;key=down;wait=.1;key=down;wait=.1;key=return;wait=.6"
go ways "level=teams;wait=.5;$third;$third;$third;$third;$third;$third;lit"
# (a face that was drawn to the edge waits in its middle)
canvas=yes kind=few go edge "level=computers;watch=Tide;wait=1.4;tuck;wait=1;faces$(for p in computers sessions works tasks canvas apps; do printf ";level=$p;wait=1;$t/edge.$p"; done)"
# ── a page ──
kind=few go bills "level=bills;wait=.8;$t/bills.tree;press=Sort by Baht;wait=.3;$t/baht.tree;press=Sort by Baht;wait=.3;$t/baht2.tree;press=Paid: Server;wait=.6;$t/paid.tree"
kind=few go ago "place=deploys;level=deploys;wait=.8;$t/ago.tree"
kind=few go shelf "level=deploys;wait=.6;packs;$t/shelf.tree"
size=420x740 kind=few go tight "level=bills;wait=.8;$t/tight.tree"
go unfed "level=rain;wait=.8;$t/unfed.tree;level=sun;wait=.8;$t/time.tree;level=timber;wait=.8;$t/timber.tree;level=apps;wait=.6;level=teams;wait=.6"
# (of one that is taken out while one looks at it)
go gone "level=bills;wait=.6;packs;wait=3;packs" & { for _ in $(seq 200); do grep -q 'view bills page' "$out/gone.log" 2> /dev/null && break; sleep 0.1; done; sleep 0.6; python3 -I -c 'import socket, sys
s = socket.socket(socket.AF_UNIX); s.connect(sys.argv[1]); s.sendall(b"{\"do\":\"gone\",\"id\":\"bills\"}\n"); s.recv(100)' "$out/gone.sock"; } & wait $!
kind=none go none "level=apps;wait=.4;packs;$t/none.tree"
# ── Canvas, one more place of our own: in the bar, in Apps and among the tiles ──
canvas=yes kind=few go canvas "wait=.6;packs;level=apps;wait=1;$t/canvas1.tree;item=small;wait=.5;$t/canvas2.tree;item=round;wait=.5;$t/canvas3.tree;item=wide;tile=sun/wide;wait=.6;$t/canvas4.tree;away=canvas;wait=.5;packs;$t/canvas5.tree;press=Put Canvas back;wait=.6;packs;$t/canvas7.tree"
# (many of them on the first page in a narrow window: most stand round beside the title)
some="place=deploys;place=plan-left;$(for x in canvas deploys plan-left sun bills rain collar week; do printf 'first.on=%s;' $x; done)"
canvas=yes size=420x740 kind=many go small "$some;wait=1.2;$t/small.tree"; size=420x740 kind=many go small2 "$some;wait=1.2;press=Fold the apps;wait=.5;$t/small2.tree"
canvas=yes kind=few go canvas-press "level=apps;wait=1;press=canvas, Which one;wait=.6;packs;$t/canvasp.tree;press=River.s canvas;wait=1.6;level=apps;wait=.4;level=canvas;wait=.6;$t/canvasq.tree"
for w in 760 1440; do canvas=yes size="${w}x820" kind=few go "canvas$w" "wait=.2;packs;$t/canvas$w.1;level=canvas;wait=.4;$t/canvas$w.2;level=bills;wait=.4;$t/canvas$w.3"; done
# (an oracle lays its first picture down while the page is open. Looked for a little longer than the 90 seconds a run may take: one that ended without a word is not waited for)
kind=few go lays "level=apps;wait=1;packs;wait=9;packs;$t/lays.tree" & { for _ in $(seq 950); do grep -q '^PACKS' "$out/lays" 2> /dev/null && break; sleep 0.1; done; mkdir -p "$out/lays.data/canvas/pigment-oracle/sun1"; cp ../docs/pictures/one.jpg "$out/lays.data/canvas/pigment-oracle/sun1/a.jpg"; } & wait $!
kind=few go no-canvas "packs;level=apps;wait=.5;$t/nocanvas1.tree;press=Canvas;wait=.6;packs;$t/nocanvas2.tree"
# ── the thumb: where the icons stand is read in a first run ──
one thumb "rclick=60,776;wait=.5;$t/thumb.tree;press=Projects;wait=.4;packs;rclick=60,776;wait=.5;key=esc;wait=.4;$t/thumb2.tree;click=60,776;wait=.4;packs;click=60,776;wait=.4;packs"
at="$(sed -n 's/^Button "Bills" at \([0-9]*\),\([0-9]*\) size \([0-9]*\)x\([0-9]*\).*/\1 \2 \3 \4/p' "$out/thumb.tree" | awk '$2 > 300 { print int($1 + $3 / 2) "," int($2 + $4 / 2); exit }')"
go carry "carry=60,776,${at:-1,1};wait=.5;packs;carry=60,776,700,400;wait=.4;$t/carry.tree"
wait
check() { if grep -Eq -- "$3" "$out/$2" 2> /dev/null && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1   ($2)"; n=$((n + 1)); fi; }
same() { if [ -n "$2" ] && [ "$2" = "$3" ]; then echo "ok    $1"; else echo "FAIL  $1   ($2, not $3)"; n=$((n + 1)); fi; }
nth() { grep '^PACKS' "$out/$1" | sed -n "$2p" > "$out/$1.$2"; }
place() { sed -n "s/^Button \"$2[\", ].* at \([0-9]*,[0-9]*\) size .*/\1/p" "$out/$1" | head -1; }
order() { grep -o "StaticText \"[A-Z][a-z ]*, [^\"]*\" at [0-9]*,[0-9]*\|StaticText \"[A-Z][a-z ]*\" at [0-9]*,[0-9]*" "$out/$1" | grep -E 'Electricity|Internet|Server|Domain|Water' | sed -E 's/StaticText "([A-Za-z]*).* at [0-9]*,([0-9]*)/\2 \1/' | sort -n | awk '{ print $2 }' | uniq | xargs; }
check "every app has an icon with its name, and ours are among them" apps.tree 'Button "Bills"' && check "  ours, too" apps.tree 'Button "Computers"' && check "  and one that has a number says it" apps.tree 'Button "Tasks, 2 waiting for you"'
check "the head says how many, and what waits" apps.tree 'apps on your desk' && check "  in words" apps.tree '2 wait for you'
check "one that waits stands on top, with its button" apps.tree 'Button "Activate Kiln"' && check "a newer version, too" apps.tree 'version 3 waits for you' && check "  and that the old one goes on" apps.tree 'version 2 goes on'
check "a press on Activate brings the card, out of its icon" apps.log '^card kiln \[[0-9.]+, [0-9.]+, 60, 60\]' && check "  so does a newer one" apps.log '^card sun \[' && check "one without a page shows its card" apps.log '^card week \[[0-9.]+, [0-9.]+, 72(\.00000[0-9]*)?, 72(\.00000[0-9]*)?\]' && check "and one that came with the app and wants something" apps.log '^card who-waits \['
check "the tiles there ask for what they show, and no page does" apps.log '^wants .*bills/tile' 'wants .*/page' && check "  under a title of their own" apps.tree 'Heading "Yours"' && check "  every one that is on has one" apps.tree 'Plugin · week' 'Plugin · (kiln|water|deploys)'
check "what takes too much is named in plain words" apps.tree 'Cat.s collar took 40 times as much as the others' && check "  with who called it" apps.tree 'Petkeeper called it 2,900 times today' && check "it is let rest with one press" rest.log '^off collar' && check "  and lies on the shelf" rest.tree 'Button "Activate Cat.s collar"' 'took 40 times'
nth free 1; nth free 2; check "what came with the app and wants nothing: one press" free.tree 'Plugin · deploys' && check "  and one sees where it went" free.tree 'Here it is' && check "  also when its button was far below" glide.tree 'Heading "Here it is" at [0-9]+,[2-6][0-9][0-9] ' && check "  no card" free.log . '^card' && check "  it goes to the end" free.1 'one-thing, who-waits, deploys 1, plan-left away|deploys 1.*[|]' && check "  and has its icon" free.tree 'Button "Deploys, 1 waiting for you"' 'Activate Deploys' && check "  and its page" free.2 'page deploys$' && check "  and the bar stays as it is" free.2 'bar teams tasks canvas [+] 2 '
nth rest 1; nth rest 2; check "put away, it stands on the shelf with a way back" rest2.tree 'Button "Put Rain back"' 'Plugin · rain' && check "  our own pages, too" rest2.tree 'Button "Put Projects back"' && check "  and it is no way any more to group the list" rest.1 'ways computers teams sessions .*page' && check "back it is one again" rest.2 'bar teams tasks canvas [+] [0-9] [|] page'
check "a newcomer sees that all came with it" new.tree 'all of them came with it' && check "  and how to get one of one.s own" new.tree 'Your oracles can make one for you' && check "  with the words to take along" new.tree 'Button "Copy a request for an oracle"' && check "  a press takes them" new '^COPIED Make me an app for Oracle Desk. Read `desk plugin help` first'
check "also when one has some already: + New app stands at the head" apps.tree 'Button "New app"' 'Your oracles can make one' && check "  it brings the same words" make.tree 'Button "Copy a request for an oracle"' 'Button "Copied"' && check "  pressed again it takes them along" make2.tree 'Button "Copied"' && check "  and whoever comes back finds the page as it was" make3.tree 'Button "New app"' 'Your oracles can make one'
check "what runs the oracles stands below the apps, each with where it runs" kinds.tree 'Claude Code, 38 run now · on ' && check "  Codex and omx are one" kinds.tree 'Codex [+] omx, on [a-z, ]*attic' 'Codex.*garden'
check "  its card says what works with it" kind1.tree 'It sleeps, and wakes in the same conversation' && check "  and as large what does not, with the reason" kind1.tree 'one alone cannot have a token of its own' && check "  what one has to know" kind1.tree 'omx runs Codex, and lets only one run'
check "  and on which computers it is, under which names" kind1.tree 'attic, omx, Codex' 'garden, omx|herdr integration' && check "  where herdr has nothing for it: the one line that helps" kind2.tree 'herdr integration install omp' && check "  Esc puts it away" kind3.tree 'What runs the oracles' 'Does not work'
check "  of the one that can do everything it says so" kind4.tree 'Everything in this app works with it'
check "who made it signs its icon, a file says so, and nobody we know is a question mark: none looks like ours" odd '^SIGNS computers -, .*tasks -, .*chores questionmark, notes doc.fill, water face, deploys -, plan-left -$'
check "a newer one of an app that is off: nothing goes on until then" odd.tree 'From River · it is switched off' 'goes on until then' && check "  and the number at the dots is the one in the head of Apps" odd.tree '1 waits for you' && check "  " odd1.tree 'Button "Apps, 1 waiting for you"'
check "nothing of an app stands on the first page by itself" first.tree 'Button "At work' 'Plugin · |"Fold the apps"|Put this line away' && check "  nor on another one" first2.tree 'Button "At work' 'Plugin · '
check "at the first visit one sentence says what an app is, and what to press" told.tree 'An app is a small card that an oracle made for you, like who is waiting for you. Press Act' && check "  what waits for its yes lies on the shelf with its button" told.tree 'Button "Activate Waits longest"' 'A sample' && check "a press puts the sentence away, and nothing else" told2.tree 'Button "Activate Waits longest"' 'An app is a small card' && check "  for good" told3.tree 'Button "Activate Waits longest"' 'An app is a small card'
nth home 1; nth home 2; check "put on the first page: one goes there and sees where it stands" home.1 'first bills . page teams$' && check "  with its rim" home.tree 'Here it is' && check "  that one alone" home.tree 'Plugin · bills' 'Plugin · sun' && check "  under a title that folds" home.tree 'Button "Fold the apps"' && check "  folded it stands in the line of the title" home3.tree 'Button "Bills' 'Plugin · ' && check "walking past the other ways to group the list one does not see it" home2.tree 'Button "At work' 'Plugin · ' && check "taken off again there is no trace of it" home4.tree 'Button "At work' 'Plugin · |the apps"' && check "  and it goes on in Apps" home.2 'bills,? .*page computers$' 'first'
check "a word finds one, in what it is for as well" find.tree 'Button "Rain"' 'Button "Bills"  *at [0-9]+,[3-9]|Button "Kiln"' && check "  on the shelf, too" find.tree 'Water the garden' && check "  in the other language" find2.tree 'baht|What is to pay|Button "Bills"' 'Button "Put|Water the garden'
nth find 1; check "Return opens it" find.1 'page bills$' && check "what was typed is forgotten then" find3.tree 'Button "Kiln|Activate Kiln' && check "and nothing is said so" find4.tree 'No “zebra” here'
for w in 420 600 760 1000 1180 1440; do a="$(place "bar$w.1" Tasks)"; [ "$w" = 420 ] || same "at $w the bar stands at one place on the pages of a list and of an app" "$a" "$(place "bar$w.2" Tasks)"; [ "$w" = 420 ] || same "  and in Apps" "$a" "$(place "bar$w.3" Tasks)"; done
for w in 420 600 760 1000 1180 1440; do check "at $w the bar is the list, Tasks, Canvas and the dots, however many apps there are" "bar$w" 'bar teams tasks canvas [+] 2 [|]'; done
check "at the dots stands how many wait" bar760.1 'Button "Apps, 2 waiting for you"' && check "  as in the head of Apps" bar760.3 '2 wait for you' && same "the page of an app lights the dots, as Apps does, and a page of ours its own sign" "$(grep '^LIT' "$out/bar760" | xargs)" "LIT dots LIT dots LIT tasks"
over() { awk -v w="$2" '/^Button|^StaticText/ { split($0, p, "\" at "); split(p[length(p)], q, /[ ,x]/); if (q[1] + q[4] > w + 1 && $0 !~ /(ready|working|done, unread|finished), /) { print; bad = 1 } } END { exit bad }' "$out/$1" > "$out/over"; }
for w in 420 600 760 1440; do for p in 2 3; do if over "bar$w.$p" "$w"; then echo "ok    at $w nothing stands past the edge ($p)"; else echo "FAIL  at $w something stands past the edge: $(head -1 "$out/over")"; n=$((n + 1)); fi; done; done
check "with room for them the names stand in it" words.tree 'Button "Tasks, 2 waiting for you" at [0-9]+,[0-9]+ size (9|1[0-9])[0-9]x' && check "  and in a narrower one the list alone has its name" bar760.2 'Button "Tasks, 2 waiting for you" at [0-9]+,[0-9]+ size [5-7][0-9]x' && check "  " bar760.2 'Button "Teams" at [0-9]+,[0-9]+ size 1[0-4][0-9]x'
for i in 1 2 3 4 5; do nth keys $i; done; check "Cmd-6 is Canvas" keys.1 'page canvas$' && check "Cmd-7 the app that is kept there" keys.2 'page timber$' && check "Cmd-3 the list by sessions" keys.3 'page sessions$' && check "Cmd-0 is Apps" keys.4 'page apps$' && check "from there the button for the thumb begins again" keys.5 'page computers$'
for i in 1 2 3 4; do nth kept $i; done; check "one app can be kept in the bar, before the dots" kept.1 'tasks canvas bills [+]' && check "  the next one takes its place" kept.2 'tasks canvas timber [+]' && same "  its page lights its own sign while it is there, and then the dots" "$(grep '^LIT' "$out/kept" | xargs)" "LIT bills LIT dots" && check "  put away it leaves the bar" kept.3 'tasks canvas [+]' && check "  and so it does by its menu" kept.4 'tasks canvas [+]' 'timber away'
check "a page has its own number" bills.tree '6,480' && check "  and says what it is" bills.tree 'Plugin · bills' && check "  the moods stay" bills.tree 'waiting for you' && check "  but not those at work" bills.tree . 'Button "At work'
same "the lines stand as the app wants them" "$(order bills.tree)" "Electricity Internet Server Domain Water"; same "a press on a title sorts them by numbers" "$(order baht.tree)" "Internet Domain Server Water Electricity"; same "once more, the other way round" "$(order baht2.tree)" "Electricity Water Server Domain Internet"
check "without asking anybody" bills.log '^press' 'press bills [^ ]* (sort|Sort)' && check "a button in a line goes to the app" bills.log 'press bills null paid b3' && check "  and the line is gone" paid.tree '5,230' 'Paid: Server'
grep -Eo '(mail|web|api|manual|shop|garden|poster)[^"]*" at [0-9]+,[0-9]+' "$out/ago.tree" | sed -E 's/([a-z]*).* at [0-9]*,([0-9]*)/\2 \1/' | sort -n | awk '$1 > 400 { print $2 }' | uniq | head -3 | xargs > "$out/agos"; check "“ago” begins with the last one" agos '^(shop )?mail web( api)?'
lit() { grep '^LIT' "$out/$1" | sed 's/^LIT //' | paste -sd, -; }
same "the list has one sign, and the way it is grouped by choice is the first page: the button for the thumb walks past the others" "$(lit one)" "teams first,sessions,tasks,works,works first,works first"
check "  its sign is a menu there" one1.tree '^MenuButton "Teams"' '^Button "Teams"' && check "  those at work stand large there" one1.tree 'Button "Petkeeper, studio, working' && check "  walking on they are one line" one2.tree 'Button "At work, 7, 1 waiting for you"' 'Button "Petkeeper, studio, working' && check "  from elsewhere it is the way back, and says to what" one3.tree '^Button "Projects"' '^MenuButton "Projects"' && check "  chosen, they are large again" one4.tree 'Button "Petkeeper, studio, working'
same "  its menu groups it in another way, and that is the first page then" "$(lit ways)" "sessions first"
# (the row of those at work, 137 high, goes on sideways: whoever is under the strip is pushed out of it)
for p in computers sessions works tasks canvas apps; do awk '/^(Button|MenuButton|PopUpButton|StaticText|Heading|Image|TextField) "[^"]/ && !/at the edge/ { split($0, p, "\" at "); split(p[length(p)], q, /[ ,x]/); if (q[5] != 137 && q[1] + q[4] > 696 && q[2] + q[5] > 391 && q[2] < 471) { print; bad = 1 } } END { print bad ? "" : "free" }' "$out/edge.$p" > "$out/under.$p"; done; check "at 760 a face stands at the edge, and the page keeps its width" edge.computers '^Button .* size 7[01][0-9]x|New session' && check "  it is there" edge '^FACES Tide right away 0.50'
nth back 1; nth back 2; nth back 3; check "back at the list it is as one left it" back.tree 'Button "library , 11 session"' && check "  " back.1 'page computers$' && check "a way that is put away makes room for the first that is left" back.2 'bar teams tasks canvas .*ways teams sessions .*page apps$' && check "  one always stays" back.3 'sessions, .*ways sessions '
check "in a narrow window a table is rows" tight.tree 'Electricity, 2 days · home' && check "  without a line of loose titles over them" tight.tree . 'Sort by|"Due in"'
check "one that nobody fed says so" unfed.tree 'Waits for its first number' && check "a time is counted here" time.tree '3, h, 1[0-9], min' && check "two hundred lines" timber.tree 'Teak 0' 'Teak 190'
check "only what is on the screen is asked for" unfed.log '^wants timber/page$' 'wants .*page .*page'
same "the page of one on the shelf opens, too, and the bar stays as it is" "$(place shelf.tree Apps)" "$(place bills.tree Apps)"; check "  " shelf 'bar teams tasks canvas [+] .*page deploys'
nth gone 1; nth gone 2; check "one that is taken out has no page any more" gone.1 'page bills$' && check "  and one stands in Apps" gone.2 'page apps$'
check "without Oracle One there are our own pages" none 'PACKS computers, teams, sessions, works, tasks 2, canvas, rooms, voice, ranks . bar teams tasks canvas [+] 0 . page apps$' && check "  and no word about others" none.tree 'apps on your desk' 'came with it'
nth thumb 1; nth thumb 2; nth thumb 3; check "held, the button shows all of them" thumb.tree 'Button "All apps"' && check "  a tap goes there" thumb.1 'page works$' && check "  Esc puts them away" thumb2.tree . 'Button "All apps" at [0-9]+,[4-9]' && check "a press goes to the next one" thumb.2 'page tasks$' && check "  after Tasks it begins again" thumb.3 'page computers$'
nth canvas 1; nth canvas 2; nth canvas 3; nth canvas-press 1; nth no-canvas 1; nth no-canvas 2
check "Canvas stands in the bar, with the number of those that ask, and the dots do not count them again" canvas.1 'tasks 2, canvas 1, .*bar teams tasks canvas [+] 1 ' && check "  and in Apps, the first of the tiles, wide" canvas1.tree 'canvas, Which one[?], 3 drafts wait for you" at 2[34],[0-9]+ size 350x168' && check "  beside the others" canvas1.tree 'Plugin · bills'
check "it can be small" canvas2.tree 'canvas, Which one[?], 3 drafts wait for you" at 2[34],[0-9]+ size 169x168' && check "  with its name whole" canvas2.tree 'StaticText "Pigment"' && check "or round, in the line of the title" canvas3.tree 'canvas, Which one[?], 3 drafts wait for you" at [0-9]+,[0-9]+ size 36x36' && check "with two wide ones the third stands under them" canvas4.tree 'Plugin · bills" at [0-9]+,([5-9]|1[0-9]{3})'
check "put away it leaves the bar" canvas.2 'canvas away 1, .*bar teams tasks [+] 1 ' && check "  and the tiles" canvas5.tree 'Plugin · bills' 'canvas, Which one' && check "  and lies on the shelf" canvas5.tree 'Button "Put Canvas back"' && check "back it stands where it was" canvas.3 'tasks canvas ' && check "  its tile, too" canvas7.tree 'canvas, Which one'
for w in small small2; do check "in a narrow window the title of the tiles stands whole beside the round ones" $w.tree 'Heading "Apps" at 24,[0-9]+ size (3[5-9]|4[0-9])x' && check "  with a place that says how many more there are" $w.tree 'more apps"'; if over $w.tree 420; then echo "ok      and nothing past the edge"; else echo "FAIL    something past the edge: $(head -1 "$out/over")"; n=$((n + 1)); fi; done
check "a press on its tile opens the canvas" canvas-press.1 'page canvas$' && check "  of that oracle" canvasp.tree 'Pigment.s canvas' && check "coming back it leads to who asks" canvasq.tree '3 drafts wait for you'
check "its number stands in the bar beside apps that have no page" canvas760.1 'Button "Canvas, 1 waiting for you"' 'Button "Canvas, something new"'
for w in 760 1440; do a="$(place "canvas$w.1" Tasks)"; same "at $w the bar stands at one place on the page of canvases, too" "$a" "$(place "canvas$w.2" Tasks)"; same "  and on that of an app" "$a" "$(place "canvas$w.3" Tasks)"; if over "canvas$w.2" "$w"; then echo "ok    at $w nothing of a canvas stands past the edge"; else echo "FAIL  at $w something stands past the edge: $(head -1 "$out/over")"; n=$((n + 1)); fi; done
nth lays 1; nth lays 2; check "something is laid on a canvas: the bar stays as it is" lays.2 'bar teams tasks canvas [+] 1 ' && check "  its sign has a blue dot" lays.tree 'Button "Canvas, something new"' && check "  and its tile stands in Apps" lays.tree 'Button "Pigment.s canvas.* size 350x168'
check "Canvas has its place in the bar from the beginning" no-canvas.1 'canvas, .*bar teams tasks canvas [+] 1 ' && check "  and no tile while nothing lies there" nocanvas1.tree 'Plugin · bills' 's canvas' && check "  its page is empty, with a word how to begin" nocanvas2.tree 'Nothing here yet'
nth carry 1; check "a finger goes there and lets go" carry.1 'page bills$' && check "let go beside them they stay, for a tap" carry.tree 'Button "All apps" at [0-9]+,[4-9]'
echo "$n failed"; exit "$n"
