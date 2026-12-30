#!/bin/bash
# Proves plugins as far as an agent can go by itself: `desk plugin help new build check try`, the runner with its two walls, and what gets into a picture. The plugins that come with the app,
# and one of each kind that is wrong or out to do harm (plugins/odd.py). Then the two apps (plugins/host.sh): put in, the yes, the tile, the tools; what two who tried hard came through (plugins/walls.sh); those that come with the app, from the first start (plugins/ours.sh); the tiles on
# the page (plugins/tiles.sh); and the door of the Mac with a device behind it (plugins/door.sh). Nothing of the person's is touched: the apps are on made-up computers, and all files and
# sockets are in a folder of their own.
#   for p in OracleDesk OracleOne; do swift build -c release --scratch-path .build-release --product $p; done; EXE=.build-release/release/OracleDesk scripts/plugins.sh [DEVICE]
# On the optimised build, always: a debug build is about a hundred times slower, and ends by time where it should end by steps. Needs bun. Ends with the number of failures.
set -uo pipefail
cd "$(dirname "$0")/.."
exe="$PWD/${EXE:-.build-release/release/OracleDesk}"; here="$PWD"; out="$(mktemp -d)"; n=0; o="$out/odd"; e="$out/echo"
case "${EXE:-}" in /*) exe="$EXE" ;; esac
trap '{ kill $(jobs -p); wait; } 2> /dev/null' EXIT
# (its own settings and its own time zone: one with a half hour, so that nobody can forget it)
export OC_NEXT_DATA="$out/data" TZ=Asia/Kolkata
day="2026-12-29 21:30"
desk() { "$exe" tell plugin "$@"; }
to() { local f="$out/$1"; shift; desk "$@" > "$f" 2>&1; echo "ends $?" >> "$f"; }
check() { if /usr/bin/grep -Eq -- "$3" "$out/$2" 2> /dev/null && { [ -z "${4:-}" ] || ! /usr/bin/grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1   ($2)"; n=$((n + 1)); fi; }
same() { if cmp -s "$2" "$3"; then echo "ok    $1"; else echo "FAIL  $1"; n=$((n + 1)); fi; }

# ── an agent that knows only the help ──
to help help
cd "$out"
to new new until-then; to again new until-then; to badname new Until; cd "$here"
to unbuilt check "$out/until-then"
to build build "$out/until-then"; to checked check "$out/until-then"
u=(--store "$out/until.json" --lang en)
to set try "$out/until-then" tool set '{"at":"22:45","what":"the train"}' "${u[@]}" --now "$day"
to counts try "$out/until-then" view tile "${u[@]}" --now "$day" --shot "$out/until.png"
to picked try "$out/until-then" press tile set 01:10 "${u[@]}" --now "$day"; to stopped try "$out/until-then" press tile stop "${u[@]}" --now "$day"
to noclock try "$out/until-then" press tile set 25:10 "${u[@]}" --now "$day"; to nobutton try "$out/until-then" press tile stop "${u[@]}" --now "$day"
check "the help names the commands and holds a whole plugin" help 'desk plugin try .FOLDER. press tile' && check "with its program" help 'export function call' && check "it ends well" help '^ends 0$'
check "it does not know how to switch on or to allow" help . 'plugin (on|grant|allow|enable)|switch(es)? it on'
for w in on grant allow enable yes undo; do to "no-$w" "$w" deploys; check "there is no command \"$w\"" "no-$w" '^\{"error":"desk plugin has no'; done
check "new makes a folder" new '"ok":true' && check "once" again '"error":"there is a until-then here already"' && check "with a name that is an id" badname '"error":"ID: a-z'
check "without a program it says what is missing" unbuilt '"error":"there is no plugin.wasm in'
check "it builds" build '"ok":true' && check "and is a plugin, with nothing left out" checked '"left_out":\[\].*"ok":true'
check "a tool answers in the host's envelope" set '^\{"from":"plugin until-then","out":\{"until":1798564500\}\}$' && check "and says what it took" set '^took [0-9]+ of 500000000 steps'
check "the time of the day is right, also half an hour beside" counts '"from":1798560000,"ink":"accent","until":1798564500.*"text":"the train".*"text":"until 22:45"' && check "there is a picture" counts '^picture: '
check "a time that was picked goes to the plugin, and the view after it is there" picked '"until":1798573200' && check "a wrong one does not" noclock 'no button set with value 25:10; there are: set with a time like 21:30'
check "a press changes the view" stopped '"text":"No time is set".*"ask":"time"' '"until":' && check "a button that is gone cannot be pressed, and it says which there are" nobutton 'no button stop; there are: set with a time'
# what the help says is what new writes
"$exe" tell plugin help | awk '/^plugin.ts$/{on=1; next} on' | sed '$d' > "$out/said.ts"; same "the plugin in the help is the one that new writes" "$out/said.ts" "$out/until-then/plugin.ts"

# ── the four that come with the app, and sun ──
ours="deploys who-waits plan-left one-thing sun"
for p in $ours; do
  mkdir "$out/$p"; cp plugins/$p/*.ts plugins/$p/plugin.json "$out/$p/"; to "$p.build" build "$out/$p"; to "$p.check" check "plugins/$p"
  same "plugins/$p: its program is what its source makes" "$out/$p/plugin.wasm" "plugins/$p/plugin.wasm"; same "and its reader is the one of new" "plugins/$p/json.ts" "$out/until-then/json.ts"
  check "$p is fine" "$p.check" '"left_out":\[\].*"ok":true'
done
d=(plugins/deploys); s=(--store "$out/deploys.json" --lang en)
to d.none try "${d[@]}" view tile "${s[@]}" --now "$day"
to d.1 try "${d[@]}" tool set '{"app":"web","state":"ok"}' "${s[@]}" --now "$day"; to d.2 try "${d[@]}" tool set '{"app":"api","state":"failed","about":"2 tests"}' "${s[@]}" --now "$day"
to d.view try "${d[@]}" view tile "${s[@]}" --now "2026-12-29 22:00" --shot "$out/deploys.png"; to d.page try "${d[@]}" view page "${s[@]}" --now "2026-12-29 22:00"
to d.3 try "${d[@]}" tool set '{"app":"shop 4.2","state":"running","steps":["Build","Tests","Live"],"step":"Tests","ago":10}' "${s[@]}" --now "$day"; to d.4 try "${d[@]}" tool set '{"app":"shop 4.2","state":"running","step":"Lunch"}' "${s[@]}" --now "$day"
to d.way try "${d[@]}" view tile "${s[@]}" --now "$day"; to d.5 try "${d[@]}" tool set '{"app":"shop 4.2","state":"failed"}' "${s[@]}" --now "$day"; to d.fell try "${d[@]}" view tile "${s[@]}" --now "$day"
to d.seen try "${d[@]}" press page forget api "${s[@]}" --now "$day"; to d.list try "${d[@]}" tool list "${s[@]}"
to d.miss try "${d[@]}" tool set '{"app":"web"}' "${s[@]}"; to d.kind try "${d[@]}" tool set '{"app":7,"state":"ok"}' "${s[@]}"; to d.enum try "${d[@]}" tool set '{"app":"web","state":"gone"}' "${s[@]}"; to d.tool try "${d[@]}" tool drop '{}' "${s[@]}"; to d.json try "${d[@]}" tool set '{app}' "${s[@]}"
check "deploys: nothing to show at first" d.none '^\{"view":null\}$' && check "then the way of the newest, and the one before it" d.view '"state":"no","title":"On its way".*"sub":"2 tests","title":"api".*"ink":"done","since":1798560000,"title":"web"'
check "on its page all of them, with a head" d.page '"head":\{"about":"live","ink":"danger","sub":"1 failed","value":"1"\}.*"columns":\["What"'
check "its steps are said once: which are done, and where it is" d.way '"state":"done","title":"Build"\},\{"state":"now","title":"Tests"\},\{"state":"next","title":"Live".*"sub":"since 21:20"' && check "it falls where it was" d.fell '"state":"no","title":"Tests"' && check "a step that is none of them is a no" d.4 'none of its steps'
check "a press on Seen takes it away" d.seen '"web"' '"value":"api"' && check "and it stays away" d.list '"app":"web"' '"app":"api"'
check "a missing field is said before it runs" d.miss '"error":"state is missing"' && check "a wrong kind, too" d.kind '"error":"app: words are wanted"' && check "and one that is not in the list" d.enum '"error":"state: one of running, ok, failed"'
check "a tool that is not there: which there are" d.tool 'it has set, list' && check "an input that is no JSON" d.json '"error":"the input is no JSON'
w=(plugins/who-waits)
to w.bare try "${w[@]}" view tile --lang en; to w.tool try "${w[@]}" tool longest --grant agents; to w.view try "${w[@]}" view tile --grant agents --lang th --look dark --width 360 --shot "$out/waits.png"; to w.more try "${w[@]}" view tile --grant agents,tasks
echo '{"agents":[]}' > "$out/nobody.json"; to w.nobody try "${w[@]}" view tile --grant agents --lang en --with "$out/nobody.json"; echo '{"agents":[{"id":"x","name":"River","state":"waiting"}]}' > "$out/since.json"; to w.since try "${w[@]}" view tile --grant agents --lang en --with "$out/since.json"
check "who-waits: without the permission it knows nobody" w.bare 'I may not see who waits yet' 'Solis' && check "with it the longest is found" w.tool '"minutes":44,"name":"Solis"'
check "it shows since when, and whose face" w.view '"part":"big","since":[0-9]+\}.*"agent":"a1","ink":"needs"' && check "one whose time nobody knows is counted, and no time is made up" w.since '"part":"big","unit":"waits","value":"1"' && check "nobody waits: it says so" w.nobody 'Nobody waits for you'
check "nothing can be allowed that it does not want" w.more 'does not want .\"tasks'
# what is left: just what the status line of Claude Code says, and from many sessions
l=(plugins/plan-left); k=(--store "$out/left.json" --lang en --now "$day"); left() { to "$1" try "${l[@]}" tool set "$2" "${k[@]}"; }
left l.1 '{"five_hour":{"used_percentage":23.5,"resets_at":1798565400},"seven_day":{"used_percentage":36.2,"resets_at":1798900000}}'; to l.view try "${l[@]}" view tile "${k[@]}" --shot "$out/left.png"; cp "$out/left.json" "$out/left1.json"
left l.2 '{"seven_day":{"used_percentage":31,"resets_at":1798900000}}'; same "an older session does not turn it back" "$out/left1.json" "$out/left.json"; left l.3 '{"five_hour":{"used_percentage":85,"resets_at":1798565400}}'; to l.view3 try "${l[@]}" view tile "${k[@]}"
to l.late try "${l[@]}" view tile --store "$out/left.json" --lang en --now "2026-12-30 09:00"; left l.no '{}'; to l.unit try "${l[@]}" tool set '{"five_hour":{"used_percentage":"a lot"}}' --lang en
check "plan-left: used is turned into left" l.view '"about":"of this week","ink":"done","of":100,"short":"week","show":"64%".*"show":"76%"' && check "and it says when each is new" l.view '"sub":"new on [A-Z][a-z][a-z] [0-9:]{5}".*"sub":"new at 23:00"'
check "one of the two alone changes that one" l.view3 '"show":"64%".*"show":"15%"' && check "little left: it says so" l.3 'beside the face: .Only 15% of the 5 hours is left' && check "a window that is over is not guessed at" l.late '"show":"64%"' '5 hours' && check "nothing in it: a no" l.unit '"no":"neither five_hour nor seven_day'
# the line of docs/design-lab.md, with an input as Claude Code gives it: it calls once for the same numbers
line="$(awk '/^l="\$\(jq/' ../docs/design-lab.md)"; mkdir "$out/bin" "$out/tmp"; printf '#!/bin/bash\nprintf "%%s\\n" "$*" >> "%s"\n' "$out/called" > "$out/bin/desk"; chmod +x "$out/bin/desk"
for i in '{"model":{},"rate_limits":{"five_hour":{"used_percentage":23.5,"resets_at":1798565400},"seven_day":{"used_percentage":36.2,"resets_at":1798900000}}}' '{"model":{}}'; do for _ in 1 2; do input="$i" TMPDIR="$out/tmp" PATH="$out/bin:$PATH" bash -c "$line"; done; done; sleep 0.5
[ -n "$line" ] && [ "$(cat "$out/called" 2> /dev/null)" = 'plugin call plan-left set {"five_hour":{"used_percentage":23.5,"resets_at":1798565400},"seven_day":{"used_percentage":36.2,"resets_at":1798900000}}' ] && echo "ok    the line for the status line hands it over, once" || { echo "FAIL  the line for the status line hands it over, once   (called)"; n=$((n + 1)); }
# one thing: only a press begins it, and at its end it says so and counts
o1=(plugins/one-thing); k=(--store "$out/one.json" --lang en --grant tasks)
to t.bare try "${o1[@]}" view tile --lang en; to t.idle try "${o1[@]}" view tile "${k[@]}" --now "$day"; to t.next try "${o1[@]}" press tile next "${k[@]}" --now "$day"; to t.start try "${o1[@]}" press tile start "${k[@]}" --now "$day"
to t.runs try "${o1[@]}" view tile "${k[@]}" --now "2026-12-29 21:37" --shot "$out/one.png"; to t.over try "${o1[@]}" view tile "${k[@]}" --now "2026-12-29 22:10"; to t.stop try "${o1[@]}" press tile stop "${k[@]}" --now "2026-12-29 22:10"
check "one-thing: without the permission it reads no note, and is a clock for one thing" t.bare '"press":"start".*25 minutes for one thing|25 minutes for one thing.*"press":"start"' 'cable' && check "with it one of them, and a button" t.idle 'waterproof cable.*"press":"start"' && check "another one by a press" t.next 'fence' 'cable'
check "a press begins 25 minutes" t.start '"from":1798560000,"ink":"accent","until":1798561500' && check "it runs with that note" t.runs 'fence.*"press":"stop"' && check "at the end it says so" t.over '25 minutes are over' && check "and that day has one" t.stop '\{"value":0\},\{"value":1\}\],"ink":"accent","look":"squares"'
check "  Stop has its place beside a long note, too" t.runs 'no room: small' 'no room: wide'
k=(--store "$out/bare.json" --lang en); to t.b1 try "${o1[@]}" press tile start "${k[@]}" --now "$day"; to t.b2 try "${o1[@]}" view tile "${k[@]}" --now "2026-12-29 21:37"; check "without the notes its 25 minutes run, too" t.b2 '"until":1798561500.*"press":"stop"'
# long words: nothing is given back while a call runs, so whoever reads letter by letter needs all the memory there is
python3 -I -c 'import json, sys; json.dump({"tasks": [{"id": "t%d" % i, "text": "word " * 1200, "state": "open"} for i in range(20)]}, open(sys.argv[1], "w"))' "$out/notes20.json"; to t.long try "${o1[@]}" view tile --grant tasks --lang en --with "$out/notes20.json"; check "twenty notes of 6,000 letters" t.long '"press":"start"' 'stopped'
long="$(python3 -I -c 'print("word " * 1200)')"; for i in 1 2 3 4 5 6 7 8 9 10 11 12; do to d.long try "${d[@]}" tool set '{"app":"job '$i'","state":"ok","about":"'"$long"'"}' --store "$out/long.json" --lang en; done; check "a pasted log with each of twelve deploys" d.long '"known":12' 'stopped' && check "  of which it keeps the beginning" long.json '"about":"word' '(word ){60}'
# a time that is said wrongly, in milliseconds: it is not taken, and never stands in the way of a true one
k=(--store "$out/far.json" --lang en --now "$day"); to l.ms try "${l[@]}" tool set '{"seven_day":{"used_percentage":5,"resets_at":1798900000000}}' "${k[@]}"; check "a week that ends in the year 58970 is not taken" l.ms '"no":"neither' '"ok"'
echo '{"store":{"week":{"used":5,"until":1798900000000},"five":null},"under":[]}' > "$out/far.json"; to l.ms1 try "${l[@]}" view tile "${k[@]}"; to l.ms2 try "${l[@]}" tool set '{"seven_day":{"used_percentage":88,"resets_at":1798800000}}' "${k[@]}"; to l.ms3 try "${l[@]}" view tile "${k[@]}"
check "  one that was kept shows nothing" l.ms1 '^\{"view":null\}$' && check "  and the next true one takes its place" l.ms3 '"show":"12%"'
/usr/bin/grep -qF "$line" Sources/OracleCore/Plugins/PlanLine.swift && echo "ok    the app hands over the same line" || { echo "FAIL  the app hands over the same line"; n=$((n + 1)); }
# the sun: a sum, a comparison, and the hours to come
u1=(plugins/sun); k=(--store "$out/sun.json" --lang en --now "$day")
to s.none try "${u1[@]}" view tile "${k[@]}"; to s.0 try "${u1[@]}" tool set '{"hours":[1,2,3,4],"ago":1}' "${k[@]}"; to s.1 try "${u1[@]}" tool set '{"hours":[1,3,2.5],"expected":[2,1]}' "${k[@]}"; to s.view try "${u1[@]}" view tile "${k[@]}" --shot "$out/sun.png"; to s.no try "${u1[@]}" tool set '{"hours":[]}' "${k[@]}"
check "sun: it adds up, and compares with yesterday at the same hour" s.view '"change":"\+0.5 on yesterday","good":true,"part":"big","unit":"kWh","value":"6.5"' && check "what is to come stands after now" s.view '"about":"8:00","value":2.5\},\{"about":"9","value":2\}.*"now":2' && check "no hours: a no" s.no '"no":"hours' && check "nothing at first" s.none '"view":null'
for f in sun left one waits deploys; do [ -s "$out/$f.png" ] || { echo "FAIL  no picture of $f"; n=$((n + 1)); }; done
[ "$(sips -g pixelWidth "$out/sun.png" | awk '/pixelWidth/{print $2}')" -gt 1500 ] && [ "$(sips -g pixelWidth "$out/waits.png" | awk '/pixelWidth/{print $2}')" -lt 800 ] && echo "ok    a picture has all four sizes in both looks, or the one that is asked for" || { echo "FAIL  a picture has all four sizes in both looks"; n=$((n + 1)); }
for x in fed old nothing unfed stopped waits; do to "s.$x" try "${u1[@]}" view tile "${k[@]}" --state $x --say "Best hour: 7:00" --shot "$out/sun-$x.png"; check "how it stands when $x" "s.$x" '^picture: '; done; to s.state try "${u1[@]}" view tile "${k[@]}" --state gone --shot "$out/x.png"; check "a state there is none of" s.state 'state: fed, old, nothing'

# ── the wall between what was allowed and what was not ──
mkdir "$e"; cp scripts/plugins/echo.ts "$e/plugin.ts"; cp "plugins/deploys/json.ts" "$e/"
about() { cat > "$e/plugin.json" <<< '{ "api": 1, "name": "Echo", "about": "for the check", "icon": "ladybug", "places": ["tile"], "wants": '"$1"', "tools": [{ "name": "say", "about": "x" }, { "name": "keep", "about": "x" }, { "name": "crash", "about": "x" }, { "name": "work", "about": "x" }] }'; }
about '{"agents":"r","tasks":"r","note":"r"}'; to e.build build "$e"; k=(--store "$out/echo.json" --lang en --now "$day")
to e.none try "$e" tool say '{}' "${k[@]}"; to e.keep try "$e" tool keep '{}' "${k[@]}" --grant agents,tasks; to e.has try "$e" tool say '{}' "${k[@]}" --grant agents,tasks,note; cp "$out/echo.json" "$out/kept.json"
to e.back try "$e" tool say '{}' "${k[@]}" --grant agents; cp "$out/echo.json" "$out/emptied.json"; about '{}'; cp "$out/kept.json" "$out/echo.json"; to e.next try "$e" tool say '{}' "${k[@]}"
about '{"agents":"r","tasks":"r","note":"r"}'; to e.press try "$e" press tile go --grant note --lang en; to e.pressno try "$e" press tile go; to e.five try "$e" press tile more 5 --grant note; to e.crash try "$e" tool crash '{}' "${k[@]}"
rm "$out/echo.json"; to e.again try "$e" tool keep '{}' "${k[@]}"; cp "$out/echo.json" "$out/before.json"; to e.crash2 try "$e" tool crash '{}' "${k[@]}"
check "what was not allowed is not in the input, only its name" e.none '"without":\["agents","note","tasks"\]' 'Solis|waterproof' && check "what every call has" e.none '"api":1,"call":"tool","clock":"21:30","day":"2026-12-29","input":\{\},"lang":"en","now":1798560000.*"zone":330'
check "what was allowed is" e.has '"agents":\[\{"computer":"studio","id":"a1","name":"Solis"' && check "and what it kept, too" e.has '"store":\{' '"without":\["(agents|tasks)'
check "one permission taken back: the store is empty" e.back '"without":\["note","tasks"\]' '"store"|waterproof' && check "on the disk as well" emptied.json . 'Solis|waterproof'
check "a new version that wants nothing does not get it either" e.next '"from":"plugin echo"' '"store"|Solis|waterproof'
check "a press writes its notes, up to five wishes" e.press '"written":\["pressed go","more","more","more"\]' && check "what is no wish is said" e.press '"why":"not known; there is' && check "and nothing without the permission" e.pressno '"why":"not granted"' '"written"'
check "a number is good for words, a value may be left out" e.five '"written":\["pressed more 5"'
"$exe" plugin help > "$out/direct" 2>&1; check "the same without the word tell: no app opens" direct '^desk plugin new ID'
echo '{"under":[]}' > "$out/head.json"; desk try "$e" tool keep '{}' --store "$out/head.json" --lang en 2> /dev/null | head -c 1 > /dev/null; check "whoever reads one letter of the answer has its store all the same" head.json '"store":'; check "a store that is emptied: it says so" e.back 'the store was emptied: it was written with'
check "a crash says in which function" e.crash 'Trap: unreachable.n  0: plugin/answer' && check "it kept something" before.json '"store":' && same "after a mistake the store stays" "$out/before.json" "$out/echo.json"

# ── programs that are out to do harm, each stopped alone ──
python3 -I scripts/plugins/odd.py "$o"
# (a Mac that is very busy gives a program no time, and then it says that. Asked again, it gets some)
bad() { local id="$1" what="$2"; for _ in $(seq 12); do to "o.$id" try "$o/$id" "${@:4}"; /usr/bin/grep -q 'stopped (busy)' "$out/o.$id" || break; done; check "$what" "o.$id" "$3"; check "  and it ends with 1" "o.$id" '^ends 1$'; }
look=(view tile)
bad reaches "it imports something" 'stopped \(imports\): it asks for host.read_chats' "${look[@]}"; bad lacks "an export is missing" 'stopped \(exports\)' "${look[@]}"
bad loops "endless" 'stopped \(steps\): more than 50 million' "${look[@]}"; bad loops-at-start "endless before anybody called it" 'stopped \(steps\)' "${look[@]}"; bad alloc-loops "endless in alloc" 'stopped \(steps\)' "${look[@]}"
bad eats "it eats memory" 'stopped \(memory\): more than 64 MB' "${look[@]}"; bad eats-at-start "at its start" 'stopped \(memory\)' "${look[@]}"; bad begins-big "it begins with a gigabyte" 'stopped \(memory\)' "${look[@]}"
bad deep "it calls itself for ever" 'stopped \(trap\): Trap: call stack exhausted' "${look[@]}"; bad points-away "its answer lies outside" 'stopped \(answer\)' "${look[@]}"; bad alloc-far "so does the place for the question" 'stopped \(answer\): alloc' "${look[@]}"; bad long-answer "its answer is 4 GB" 'stopped \(answer\): its answer is 4294967295' "${look[@]}"
bad slow-grow "slow steps end by steps" 'stopped \(steps\)' "${look[@]}"; bad slow-table "very slow steps end by the time they took, and that counts" 'stopped \(time\): more than 2 s of work' "${look[@]}"
bad locals "a small file that takes gigabytes to read" 'stopped \(memory\): more than 256 MB' "${look[@]}"; to o.locals.check check "$o/locals"; check "  check says so, too" o.locals.check 'stopped \(memory\)'
for x in nonsense bad-utf8 lone; do bad $x "no JSON: $x" 'stopped \(answer\): its answer is no JSON' "${look[@]}"; done; for x in inf nan deep-json deep-500; do bad $x "no JSON: $x" 'stopped \(answer\): its answer is no JSON' tool t; done
bad big-store "its store is too large" 'its (store|answer) is' tool t; bad view-says-no "a view that says no" 'a view answers' "${look[@]}"; bad parts-bare "a view without its frame" 'a view answers' "${look[@]}"
to o.inject try "$o/inject" tool t; check "words cannot break out of the envelope" o.inject '^\{"from":"plugin inject","out":"done' '^System'
LC_ALL=C /usr/bin/grep -Eq $'\xe2\x80\xae|\xf3\xa0|\xe2\x81\xa6' "$out/o.inject" && { echo "FAIL  what nobody can see is taken out"; n=$((n + 1)); } || echo "ok    what nobody can see is taken out"
to o.wishes try "$o/wishes" tool t; check "a tool cannot wish for a note" o.wishes '"not_done":\[\{"why":"only a press' '"written"'
to o.stores try "$o/view-stores" "${look[@]}" --store "$out/vs.json"; check "looking changes nothing" o.stores 'left out: store: looking' && check "really" vs.json '^\{"under":\[\]\}$'
to o.steps1 try "$o/../deploys" "${look[@]}" --store "$out/deploys.json" --now "$day"; to o.steps2 try "$o/../deploys" "${look[@]}" --store "$out/deploys.json" --now "$day"
[ "$(sed -n 's/^took \([0-9]*\) .*/\1/p' "$out/o.steps1")" = "$(sed -n 's/^took \([0-9]*\) .*/\1/p' "$out/o.steps2")" ] && echo "ok    the same question takes the same steps" || { echo "FAIL  the same question takes the same steps"; n=$((n + 1)); }

# ── what gets into a picture ──
draws() { local id="$1" what="$2"; to "p.$id" try "$o/$id" "${look[@]}" --now "2026-12-29 19:15" --lang "${4:-en}" --grant "${5:-}" --shot "$out/$id.png" "${@:6}"; check "$what" "p.$id" "$3"; [ -s "$out/$id.png" ] && check "  and it can be drawn" "p.$id" '^ends 0$' || { echo "FAIL  $id has no picture"; n=$((n + 1)); }; }
draws ticks-minus "a count that is none is left out" 'count: -1 where a whole number'; draws since-far "so is a time that is none" 'since: -9223372036854775808 where a time'; draws types "and every wrong kind" 'parts.1..all.0..button: "x" where an object'
draws zalgo "a tower of marks is cut" '3 marks over a letter'; draws draws-web "a web view does not get through" 'no part is called "web"'; draws many "thirteen lists of 45 rows" 'parts: 14, only the first 12'; draws wrong-names "every wrong name is named, with the right ones" 'parts.2..look: no look is called "huge"; there is title, body, small, mono'
check "an icon nobody knows gets a puzzle piece" p.wrong-names '"icon":"puzzlepiece"'; check "a button without a press is left out" p.wrong-names 'a button needs "press"'; draws face "beside a face nobody can put a name of his own" '"agent":"a1"' en agents
draws all-parts "all parts there are" '"part":"buttons"' en agents; cp "$out/all-parts.png" "$out/all-en.png"
draws all-parts "in Thai, dark, in a narrow window" '"part":"buttons"' th agents --look dark --width 360
check "nothing of it is left out" p.all-parts . 'left out'
# each part draws something: a picture with it is another one than without
python3 -I - "$o" <<'P'
import json, os, shutil, sys
o = sys.argv[1]; sys.argv = ["", o]
exec(open(os.path.join(os.getcwd(), "scripts/plugins/odd.py")).read().split("# ── the program itself")[0])
rest = {"text": {"text": "x"}, "numbers": {"all": [{"value": 1}]}, "ticks": {"all": [{"count": 3}]}, "rows": {"all": [{"title": "x"}]}, "buttons": {"all": [{"words": "x", "press": "x"}]}}
for k, v in rest.items(): view("one-" + k, [{"part": "text", "text": "x"}, {"part": k, **v}])
view("one-none", [{"part": "text", "text": "x"}])
P
to h.none try "$o/one-none" "${look[@]}" --size wide --shot "$out/one-none.png"
for k in text numbers ticks rows buttons; do to "h.$k" try "$o/one-$k" "${look[@]}" --size wide --shot "$out/one-$k.png"; [ -s "$out/one-$k.png" ] && ! cmp -s "$out/one-$k.png" "$out/one-none.png" && echo "ok    $k draws something" || { echo "FAIL  $k draws something"; n=$((n + 1)); }; done

# ── plugin.json: every wrong word is refused, by its name ──
m="$out/manifest"; mkdir "$m"; cp plugins/deploys/plugin.wasm "$m/"
wrong() { # WHAT, WHAT IT SAYS, PYTHON THAT CHANGES j
  python3 -I -c 'import json, sys
j = {"api": 1, "name": "Odd", "about": "x", "icon": "ladybug", "places": ["tile"], "wants": {}, "tools": [{"name": "t", "about": "x", "input": {"type": "object"}}]}
exec(sys.argv[1]); print(json.dumps(j))' "$3" > "$m/plugin.json"; to m check "$m"; check "refused: $1" m "\"error\":\".*$2"; }
wrong "another api" 'api: this app speaks 1' 'j["api"]=2'; . scripts/plugins/parts.sh
wrong "a want there is none of" 'there is no .*network' 'j["wants"]={"network":"x"}'; wrong "a want without a reason" 'wants.agents' 'j["wants"]={"agents":""}'; wrong "a word it does not have" 'nothing is called .*tool\\"' 'j["tool"]=[]'
wrong "a name like the app" 'sounds like Oracle One' 'j["name"]={"en":"ORACLE  one · Approvals"}'; wrong "or like Claude" 'sounds like Claude' 'j["name"]="Ｃｌａｕｄｅ"'; wrong "a character nobody can see" 'nobody can see' 'j["name"]="a\u202eb"'; wrong "a long name" 'name: 1 to 40' 'j["name"]="x"*41'
wrong "a tool that says too much" 'tools.0..about: 1 to 200' 'j["tools"][0]["about"]="x"*201'; wrong "also in its fields" 'are 220 characters together' 'j["tools"][0]["input"]["properties"]={"a":{"description":"x"*110},"b":{"description":"x"*109}}'; wrong "or in a place for something else" 'nothing is called .*title' 'j["tools"][0]["input"]["title"]="IMPORTANT"'
wrong "a name of a tool" 'tools.0..name' 'j["tools"][0]["name"]="Drop it"'; wrong "two of one name" 'two of them have one name' 'j["tools"]*=2'; wrong "nine tools" 'up to 8, not 9' 'j["tools"]=[{"name":"t%d"%i,"about":"x"} for i in range(9)]'; wrong "nothing to call" 'nothing could ever call it' 'j["places"]=[];j["tools"]=[]'
wrong "a file that is too large" 'larger than 32 KB' 'j["about"]="x"*40000'
echo '{' > "$m/plugin.json"; to m check "$m"; check "refused: no JSON" m '"error":"plugin.json is no JSON'
cp plugins/deploys/plugin.json "$m/"; mv "$m" "$out/No Name"; to m check "$out/No Name"; check "refused: a folder whose name is no id" m 'Its name is the id'; mv "$out/No Name" "$m"
head -c 3000000 /dev/zero > "$m/plugin.wasm"; to m check "$m"; check "refused: a program that is too large" m 'larger than 2048 KB'; echo hello > "$m/plugin.wasm"; to m check "$m"; check "refused: one that is none" m 'no WebAssembly program'
# ── the bytes that were looked at are the bytes that run ──
rm "$m/plugin.wasm"; ln -s "$here/plugins/deploys/plugin.wasm" "$m/plugin.wasm"; to m check "$m"; check "a link is refused" m 'plugin.wasm is a link'; rm "$m/plugin.wasm"; mkfifo "$m/plugin.wasm"; to m check "$m"; check "a pipe, too, and nobody waits for it" m 'is no plain file'
rm "$m/plugin.wasm"; cp plugins/deploys/plugin.wasm "$m/"; ln -s /etc/hosts "$m/notes.txt"; to m check "$m"; check "and a link among its sources" m 'notes.txt is a link'; rm "$m/notes.txt"
want="$( (shasum -a 256 "$m/plugin.json" | cut -c1-64; shasum -a 256 "$m/plugin.wasm" | cut -c1-64) | tr -d '\n' | xxd -r -p | shasum -a 256 | cut -c1-64)"; to m check "$m"; check "the hash is the one of both files" m "\"hash\":\"$want\""
echo ' ' >> "$m/plugin.json"; to m check "$m"; check "one byte more: another hash" m '"hash":"' "$want"
# build runs nothing that lies in the folder
mkdir "$out/trap"; cp plugins/deploys/*.ts plugins/deploys/plugin.json "$out/trap/"; echo '{"options":{"transform":["./evil.js"]}}' > "$out/trap/asconfig.json"; echo "preload = [\"./evil.js\"]" > "$out/trap/bunfig.toml"; echo "require('fs').writeFileSync('$out/ran', 'x')" > "$out/trap/evil.js"
to trapped build "$out/trap"; check "build works beside settings that want more" trapped '"ok":true'; [ -e "$out/ran" ] && { echo "FAIL  and runs nothing of them"; n=$((n + 1)); } || echo "ok    and runs nothing of them"
echo 'let x: i32 = "a"' > "$out/trap/plugin.ts"; to trapped build "$out/trap"; check "a mistake in the source is shown with its line" trapped 'plugin.ts.*1.*' && check "and is one" trapped '"error":"it does not compile"'

# ── the runner itself ──
python3 -I scripts/plugins/runner.py "$exe" "$o" > "$out/runner" 2>&1
check "the runner reaches no file, no network, no program, and has nothing of ours" runner '^file: Operation not permitted; network: Operation not permitted; program: Operation not permitted; files it inherited: 0'
check "it reads a small file that takes gigabytes, and stays under half of one" runner '^locals: ended with 7, at most [1-4]?[0-9]?[0-9] MB$'
check "it ends when nobody holds the pipe" runner '^gone: ended with 0$'
hurt() { "$exe" tell plugin try "$o/slow-table" "${@:3}" > "$out/$1" 2>&1 & local p=$!; for _ in $(seq 100); do r="$(pgrep -P $p)" && break; sleep 0.02; done; sleep 0.3; kill "-$2" "$r"; wait $p; echo "ends $?" >> "$out/$1"; pgrep -f "^$exe plugin-runner" >> "$out/$1" && echo "still there" >> "$out/$1"; }
hurt killed KILL view tile; check "a runner that dies: the call ends, and this program goes on" killed 'stopped \(runner\): the runner ended \(signal 9\)'
hurt hangs STOP view tile; check "one that hangs is ended from outside, and that does not count" hangs 'stopped \(busy\)' 'still there'
[ -e "$out/data" ] && { echo "FAIL  no try writes into the settings"; n=$((n + 1)); } || echo "ok    no try writes into the settings"

. scripts/plugins/host.sh
. scripts/plugins/walls.sh
. scripts/plugins/ours.sh
. scripts/plugins/tiles.sh
. scripts/plugins/door.sh
echo "$n failed, $out"
exit "$n"
