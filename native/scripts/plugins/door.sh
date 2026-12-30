# The third part of scripts/plugins.sh: the way an iPad takes. The real Oracle One of a made-up Mac opens its door, and a device comes in twice: word for word (curl, with the seal of
# DoorSeal.swift), and as Oracle Desk with `--far`, which has the iPad's own page and presses its real buttons. Read by plugins.sh after host.sh, whose words
# and whose plugins are used here (begin, does, by, is; ships and queue).
#   OLD=PATH of an older Oracle One: also that one, as the Mac and as the device      DEVICE, the name of a simulator: also the iPad app itself (scripts/ios.sh build desk)

port="${PORT:-4858}"; url="http://127.0.0.1:$port"; h="$out/door"; data="$h/data"; mkdir -p "$data" "$h/v" "$h/github.com/demo-co/"{homekeeper,river}-oracle; export OC_NEXT_ONE_SOCK="$h/one.sock"
sum() { printf %s "$1" | shasum -a 256 | cut -c1-64; }
hmac() { printf %s "$1" | openssl dgst -sha256 -hmac "${KEY:-stage}" | sed 's/.* //'; }
# door FILE PATH [BODY [MORE FOR CURL]]: what comes back, and its number behind it
door() { local f="$out/$1" path="$2" body="${3-}" how=GET b; shift 2; [ $# = 0 ] || shift; [ -z "$body" ] || how=POST; b="$(sum "$body")"
  curl -s -m 20 -w ' %{http_code}\n' -H "X-Door-Body: $b" -H "Authorization: Door $word $(hmac "$(printf 'ask\n%s\n%s\n%s\n%s' "$word" "$how" "$path" "$b")")" ${body:+-d "$body"} "$@" "$url$path" > "$f"; }
knock() { word="$(curl -s "$url/one/door?n=1" | jq -r .word)"; }
until_is() { for _ in $(seq 60); do [ "$(state "$1" "$2")" = "$3" ] && return; sleep 0.1; done; }
# the device, doing what is written into a file of its own
pad() { : > "$h/pad.do"; OC_NEXT_DATA="$h/pad" "$exe" --lang en --size 1024x1100 --limit 200 --far "$url" --do "settled;level=apps;tile=ships/wide;tile=queue/tall;follow=$h/pad.do" > "$h/pad.out" 2>&1 & pad=$!; }
taps() { steps=$((steps + 1)); printf '%s\n' "$@" "note=tap$steps" >> "$h/pad.do"; for _ in $(seq 400); do /usr/bin/grep -q "^NOTE tap$steps$" "$h/pad.out" && return; sleep 0.05; done; echo "FAIL  the device did not do: $*"; n=$((n + 1)); }
# looks at the page of the device until it is as it should be, for up to ten seconds: NAME WHAT PATTERN [NOT THIS]
sees() { local i; for i in $(seq 20); do taps "wait=.4" "tree=$out/$1"; /usr/bin/grep -Eq -- "$3" "$out/$1" && { [ -z "${4:-}" ] || ! /usr/bin/grep -Eq -- "$4" "$out/$1"; } && break; done; check "$2" "$1" "$3" "${4:-}"; }

cp -R scripts/plugins/ships scripts/plugins/queue "$h/v/"; for p in ships queue; do cp plugins/deploys/json.ts "$h/v/$p/"; "$exe" tell plugin build "$h/v/$p" > /dev/null; done
# asks FILE BODY: the one question a device has, `do` is a word of PluginAsk.atDoor
asks() { door "$1" /one/plugins "$2"; }
looks() { asks "$1" '{"do":"look","lang":"'"${3:-en}"'","sum":"'"${4:-}"'","wants":[{"id":"'"$2"'","place":"tile","size":"wide","sum":"'"${5:-}"'"}]}'; }
begin none --door "$port"; knock
# one is on and two oracles have fed it, one waits for the yes
by homekeeper d.put add "$h/v/ships"; does "wait=.1" "plugin=ships" "press=Activate"; until_is ships .isOn true; by river d.f1 call ships set '{"app":"api","state":"ok"}'; by river d.f2 call ships set '{"app":"shop","state":"failed","about":"2 tests failed"}'; by homekeeper d.put2 add "$h/v/queue"

# ── word for word ──
KEY=other asks d.key '{"do":"look","wants":[]}'; check "without the key nobody sees an app" d.key '401$'
door d.new /one/live '{"lasts":{},"plugins":true}' -N -m 12 & new=$!; door d.old /one/live '{"lasts":{}}' -N -m 12 & old=$!; sleep 4; by river d.set call ships set '{"app":"docs","state":"ok"}'; wait $new $old
jq -c 'select(.apps) | .apps' "$out/d.new" 2> /dev/null > "$out/d.news"
note "a device that shows apps hears a number, and another one when something is new in one" "$([ "$(sort -u "$out/d.news" | wc -l)" -ge 2 ] && echo yes)" yes
check "nothing of them goes over by itself" d.new '"isAll":true' '"ships"|"plugins"'; check "an older app is told nothing of them" d.old '"isAll":true' '"apps"'
looks d.view ships; check "it asks once, and gets which there are" d.view '"id":"ships".* 200$' && note "  one that waits for the yes is there, and shows nothing" "$(sed 's/ 200$//' "$out/d.view" | jq -c '.all[] | select(.id == "queue") | [.state, .name.en]')" '["waits","Who waits longest"]'
check "with what stands in each that is on its screen: typed parts" d.view '"views":\[.*"title":"docs"'; check "and nothing of a card, which is on the Mac" d.view . '"card"|"go"'
all="$(sed 's/ 200$//' "$out/d.view" | jq -r .sum)"; had="$(sed 's/ 200$//' "$out/d.view" | jq -r '.views[0].sum')"
looks d.same ships en "$all" "$had"; note "the same again is next to nothing" "$(sed 's/ 200$//' "$out/d.same" | jq -c '[.all, .views]')" '[null,[]]'
looks d.th ships th "" "$had"; check "in the language of the device" d.th 'เห็นแล้ว'
looks d.waits queue; note "one that waits is not looked at, nor one that is not there" "$(sed 's/ 200$//' "$out/d.waits" | jq -c .views; looks d.nobody ../ships; sed 's/ 200$//' "$out/d.nobody" | jq -c .views)" $'[]\n[]'
was="$(shasum "$data/plugins/state.json" | cut -c1-40)"
for w in list add call pack remove card tiles view on yes grant switchOn undo refuse seen guest fares; do asks d.w '{"do":"'$w'","id":"queue","isOn":true,"granted":["agents","tasks","note"],"tool":"longest","input":{},"press":"yes","place":"tile","value":""}'; cat "$out/d.w"; done > "$out/d.words"
note "the door has no word for a yes, for a tool, for a card, or to put one in or away" "$(/usr/bin/grep -c 'not here.* 404$' "$out/d.words")" 17; note "  and nothing of it was done" "$(shasum "$data/plugins/state.json" | cut -c1-40)" "$was"
# one that draws its page by itself does so on a Mac alone
by river d.orbit add "$here/plugins/orbit"; does "plugin=orbit" "wait=.3" "press=See which oracles" "press=Activate"; until_is orbit .isOn true
asks d.guest '{"do":"look","lang":"en","wants":[{"id":"orbit","place":"page"}]}'; check "a page that draws itself on a Mac goes over as its parts" d.guest '"id":"orbit","place":"page".*has finished' '"guest"'; out_ orbit
presses() { asks "$1" '{"do":"press","id":"'"$2"'","place":"tile","size":"wide","press":"'"$3"'","value":"'"$4"'","lang":"'"${5:-en}"'"}'; }
presses d.press ships forget docs; check "a press goes to its program, and the view after it comes back" d.press '"seen":\{.*"title":"api".* 200$' '"error"|"title":"docs"'
presses d.gone ships forget docs; check "a button that is gone by then does nothing, and the new view comes back" d.gone '"error":"no button forget with value docs' && check "  with what stands there now" d.gone '"title":"api"'
presses d.off queue note Homekeeper; check "and a press on one that waits" d.off '"error":"queue waits for the person' '"written":\[\{'
by river d.echo add "$e"; does "plugin=echo" "wait=.3" "press=Activate"; for l in en th; do looks d.say.$l echo $l; done
presses d.lang echo say en; check "a press counts in the view of its own language, whoever looked last" d.lang ' 200$' '"error"'; out_ echo

# ── the page of the device ──
pad; sees d.page "the tile stands on the device" 'Plugin · ships' && check "with what agents said" d.page '"shop, 2 tests failed'
check "one that waits is named on top" d.page '1 waits for you'   # (that there is no button for it is a matter of the iPad's own build: below, with a simulator)
does "plugin=queue" "wait=.3" "press=See which oracles" "press=Write a note" "press=Activate"
sees d.on "the yes is said on the Mac, and its tile comes" 'Plugin · queue' '1 waits for you' && check "with the oracle's own name" d.on 'Button "Homekeeper, garden'
taps "press=Note: Homekeeper"; sees d.noted "a press writes a note, and its words are shown" 'Who waits longest.* wrote down “Answer Homekeeper”'; mine='[.notes[] | select(.by == "plugin:queue") | [.text, .reads, .state]]'
note "  on the Mac it is there" "$(jq -c "$mine" "$data/notes.json")" '[["Answer Homekeeper",false,"open"]]'
taps "press=Undo"; for _ in $(seq 30); do jq -c "$mine" "$data/notes.json" | /usr/bin/grep -q dropped && break; sleep 0.1; done; note "  and Undo takes it back there" "$(jq -c "$mine" "$data/notes.json")" '[["Answer Homekeeper",false,"dropped"]]'
taps "press=Seen: shop"; sees d.seen "a press goes to the program on the Mac" '"api' '"shop'; check "and the Mac keeps what came of it" door/data/plugins/_store/ships.json '"app":"api"' '"app":"shop"'
by river d.call call ships set '{"app":"pier","state":"failed","about":"no crane"}'; sees d.new2 "what an agent says meanwhile comes by itself" '"pier, no crane'
taps "press=Homekeeper, garden" "wait=.6" "talk"; check "a press on an oracle's row opens the oracle" door/pad.out '^WATCH Homekeeper@garden'; taps "stand=away"
mkdir "$h/next"; cp -R "$h/v/ships" "$h/next/"; sed -i '' 's/Say how a deploy went/Say how it went/' "$h/next/ships/plugin.json"; by river d.next add "$h/next/ships"; check "a new version waits" d.next 'waits beside'
sees d.version "and the device says so in Apps, and where one says yes" 'version 2 waits for you'; sees d.beside "  the old one goes on" 'Plugin · ships'
does "wait=.1" "plugin=ships" "press=Keep version"; sees d.read "the person keeps the old one: nothing waits there any more, either" 'nothing waits' 'version 2 waits'
note "no program of a plugin runs on the device" "$(pgrep -P "$pad" -f plugin-runner | wc -l | tr -d ' ')" 0
# the Mac's app goes, and comes back
finish; taps "press=Seen: api"; sees d.away "without the Mac the tile stays as it was, and a press says that nobody answers" 'Ships did not get the press: Oracle One does not answer' && check "  nothing is gone" d.away 'Seen: api'
begin none --door "$port"; knock   # (the device finds it by itself, some seconds later)
for _ in $(seq 15); do taps "wait=1" "press=Seen: api" "wait=.5" "tree=$out/d.back"; /usr/bin/grep -q '"pier' "$out/d.back" && ! /usr/bin/grep -q '"api' "$out/d.back" && break; done; check "with the Mac there again a press works" d.back '"pier' '"api'
by river d.offed off ships; sees d.gone2 "switched off, its tile is gone there, too" 'Plugin · queue' 'Plugin · ships'
taps "level=tasks" "wait=.3" "tree=$out/d.tasks"; check "on the page of tasks there are none" d.tasks . 'Plugin · queue'
echo quit >> "$h/pad.do"; wait $pad 2> /dev/null

# ── an older app on either side ──
if [ -n "${OLD:-}" ]; then
  OC_NEXT_DATA="$h/oldpad" "$OLD" --lang en --size 700x500 --limit 40 --far "$url" --do "until=listed;wait=1;list" > "$out/d.oldpad" 2>&1; note "an older device beside this Mac has all its chats" "$(/usr/bin/grep -c '^ROW' "$out/d.oldpad")" 9
  finish; OC_NEXT_DATA="$h/oldmac" "$OLD" --lang en --size 900x700 --limit 60 --door "$port" --do "wait=50" > "$h/old" 2>&1 & old=$!; for _ in $(seq 100); do curl -s -o /dev/null "$url/one/hello" && break; sleep 0.1; done
  pad; taps "level=teams"; sees d.oldmac "beside an older Mac the page is there, and no trace of plugins" 'Button "attic, 2 teams' 'Plugin|Apps, [0-9]'; echo quit >> "$h/pad.do"; wait $pad 2> /dev/null; kill $old; wait $old 2> /dev/null; begin
fi

# ── the iPad app itself ──
if [ $# -gt 0 ]; then
  finish; data="$h/data2"; mkdir "$data"; echo '{"notes":{"t1":{"id":"t1","text":"Answer the tile shop","by":"","at":1798546500000,"changed":1798546500000,"reads":false,"state":"open"}}}' > "$data/notes.json"; begin plugins --grants all --door "$port"; until_is one-thing .isOn true
  scripts/ios.sh shot desk "$1" "$out/pad1.png" "" --look dark --lang en --server "$url/?pair=stage" --do "until=listed;settled;wait=4" > "$out/d.shot1" 2>&1
  scripts/ios.sh shot desk "$1" "$out/pad2.png" "" --side landscapeLeft --look light --lang th --server "$url/?pair=stage" --do "until=listed;settled;wait=4;level=deploys;wait=2" > "$out/d.shot2" 2>&1
  scripts/ios.sh tap desk "$1" "wait=4;tap=Apps;wait=2;has=Plugin · one-thing;tap=25 min;wait=2;has=Stop;tap=Stop;wait=2;has=Stop;has=Sun on the roof" --lang en --server "$url/?pair=stage" > "$out/d.hand" 2>&1
  check "on an iPad the tiles stand in Apps" d.hand '^HAS Plugin · one-thing: yes' && check "a finger begins the 25 minutes on the Mac, and ends them" d.hand '^HAS Stop: yes' && check "  so it says" d.hand '^HAS Stop: no' && check "and Apps has all of them" d.hand '^HAS Sun on the roof: yes'; echo "look  $out/pad1.png $out/pad2.png"
fi
finish; unset OC_NEXT_ONE_SOCK
