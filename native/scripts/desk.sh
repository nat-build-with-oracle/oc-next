#!/bin/bash
# Proves Oracle Desk on made-up computers (Sources/OracleCore/Demo/DemoShell.swift): the real app, no network. On an iPad the same steps go through the
# door of Oracle One; scripts/far.sh asks that one.
#   swift build --scratch-path .build-one --product OracleDesk && scripts/desk.sh [DEVICE]      ends with the number of failures
# With a simulator's name also the iPad app, through the door of a Mac app on made-up computers (scripts/ios.sh build desk one; about two minutes more).
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-one/debug/OracleDesk}"; out="$(mktemp -d)"; n=0
go() { "$exe" --lang en --size "${size:-760x900}" --limit "${limit:-60}" --do "settled;$2" > "$out/$1" 2>&1 & }
go all "desk;tree=$out/first.tree;press=library;wait=.3;tree=$out/team.tree;level=sessions;wait=.3;tree=$out/all.tree"
go fold "press=Computers;wait=.3;desk;press=garden, 2 teams;wait=.3;tree=$out/fold.tree;press=Session;wait=.3;tree=$out/fold2.tree"
# one team on two computers: its people here, everywhere, over there; and a team that is on one computer only
go team "level=computers;unfold=studio/home;wait=.5;tree=$out/team1.tree;press=home on all;wait=.5;tree=$out/team2.tree;press=home on garden;wait=.5;tree=$out/team3.tree"
go teams "level=computers;unfold=attic/library;wait=.5;tree=$out/team4.tree;level=sessions;wait=.5;tree=$out/team5.tree"
go find "new=attic/library;wait=.6;oracle=night;desk;tree=$out/find.tree"
# (its first task takes two seconds: looked at once, a busy computer misses it)
go trust "new=attic/library;wait=.6;oracle=night;first=Say hello;go;desk;tree=$out/trust.tree;yes$(printf ';wait=.5;desk%.0s' 1 2 3 4 5 6 7 8)"
go no "new=attic/library;wait=.6;oracle=night;go;no;desk;leave;wait=1.2;note=after;desk"
go esc "new=attic/library;wait=.6;oracle=night;go;key=esc;wait=1;note=left;desk;new=attic/library;wait=.6;oracle=night;go;desk"
go known "new=garden/spare;wait=.6;oracle=homekeeper;first=What is left from last night?;go;desk;wait=.5;desk;wait=.9;desk"
go same "new=attic;wait=.8;oracle=solis;computer=studio;wait=.8;desk;tree=$out/same.tree"
go pins "pin=Homekeeper;pin=Solis;wait=.3;desk;tree=$out/pins.tree;unpin=Homekeeper;wait=.2;note=less;desk"
# where Solis stands in the line of those at work: there the mouse goes
size=1000x900 go work "tree=$out/work.tree;press=At work;wait=.3;tree=$out/work2.tree"; wait $!
solis="$(sed -n 's/.*Button "Solis, attic, working[^"]*" at \([0-9]*\),\([0-9]*\) size \([0-9]*\)x.*/\1 \2 \3/p' "$out/work.tree" | head -1 | awk '{ print int($1 + $3 / 2) "," $2 + 37 }')"
# somebody is looked at, and somebody is held: with the mouse, and then where their places come out round the middle of the window
go look "press=Solis, attic;wait=.8;talk;tree=$out/look.tree;note=again;press=Solis, attic;wait=.4;talk;stand=away;wait=.4;talk;tree=$out/away.tree"
go every "watch=Solis/3;wait=.8;press=All 3 places;wait=1.5;every;tree=$out/every.tree;talk;reply=How is the sun today?;wait=5;tree=$out/every2.tree;press=Only move db;wait=.8;tree=$out/every3.tree;talk"
go silent "watch=Solis/3;wait=.8;every;hush=garden;wait=16;every;tree=$out/silent.tree"
# pictures and a file, picked and sent from the sidebar: to this computer, and one without a word to another; and one that cannot be read
sips -s format png -Z 300 ../docs/pictures/one.jpg --out "$out/look.png" > /dev/null; cp "$out/look.png" "$out/second.png"; echo hello > "$out/notes.txt"
go bags "watch=Solis/3;wait=.8;bag=$out/look.png;bag=$out/second.png;bag=$out/notes.txt;wait=.8;tree=$out/bags1.tree;press=Remove second.png;wait=.3;reply=Is this high?;wait=5;talk;tree=$out/bags2.tree"
go bag "watch=Solis/1;wait=.8;bag=$out/look.png;reply=;wait=5;talk;tree=$out/bag1.tree;bag=$out/empty.png;wait=.6;tree=$out/bag2.tree;reply=Words;wait=1.5;talk;tree=$out/bag3.tree"
go asks "watch=Homekeeper;wait=.4;talk"
# Oracle One sends somebody here, by an address
go address "url=oracle-desk://chat/s%3A00000000-0000-4000-8000-000000000004?from=oracle-one;wait=1.2;talk;note=nobody;url=oracle-desk://;url=oracle-desk://chat/nobody;wait=.5;talk"
# round faces at the sides: several of them, carried with the mouse, one onto the cross; and the pins there
size=1000x900 go faces "watch=Solis;wait=.6;stand=small;wait=1;note=one;faces;carry=942,842,200,300;wait=1;note=left;faces;carry=58,300,8,300;wait=1;watch=Tide;wait=.6;stand=small;wait=1;note=two;faces;tree=$out/faces.tree;watch=Harbor;wait=.6;note=third;faces;stand=small;wait=1;note=three;faces;click=20,300;wait=1;note=open;faces;press=Close;wait=.8;note=shut;faces"
size=1000x900 go three "watch=Tide;wait=.5;stand=small;wait=.6;watch=Harbor;wait=.5;stand=small;wait=.6;watch=River;wait=.5;stand=small;wait=.6;watch=Pigment;wait=.5;stand=small;wait=.8;faces"
size=1000x900 go crossed "watch=Tide;wait=.6;stand=small;wait=1;faces;carry=942,842,500,824;wait=1.2;note=gone;faces"
size=1000x900 go pinned "pin=Homekeeper;pin=Solis;wait=.3;press=Pins to the sides;wait=.8;faces;tree=$out/pinned.tree;carry=996,100,500,824;wait=1.2;note=off;faces;desk;press=Undo;wait=.8;note=back;faces;press=Pins back;wait=.8;note=bar;faces;tree=$out/pinned2.tree"
# its terminal in the place of the messages, and back to them: with the switch, with the keys, and from a question
go screen "watch=Solis/3;wait=.8;press=Screen;wait=2.2;tree=$out/screen.tree;press=All 3 places;wait=1;tree=$out/screen2.tree;key=cmd+shift+i;wait=1.5;tree=$out/screen3.tree"
go screens "watch=Homekeeper;wait=1;screen;wait=1.5;tree=$out/screens.tree;press=Waits for you;wait=.5;tree=$out/screens2.tree"
# somebody is written to, and then two others get work with one message to both
go wrote "watch=Tide;wait=.6;reply=How is the tide?;wait=6;call=attic/studio;wait=.3;shout=Hello there;press=Close;wait=7;rested"
# and one writes back: words, an answer to a question, and words while a question stands
go write "watch=Solis/3;wait=1;reply=How much did we make today?;wait=8;talk"
go choose "watch=Homekeeper;wait=1.5;pick=2;wait=1.4;desk;wait=7;talk;tree=$out/choose.tree"
go early "watch=Homekeeper;wait=1.5;reply=Only the tests;wait=.6;talk"
size=1000x900 go moons "rclick=$solis;wait=.8;tree=$out/moons.tree;over=1;wait=.8;note=beside;click=900,850;wait=.4;talk;rclick=$solis;wait=.8;click=500,662;wait=1;talk"
go single "rclick=93,340;wait=.8;talk;tree=$out/single.tree;press=Pin to the top;wait=.3;desk"
size=1000x900 go carry "carry=$solis,500,662;wait=1;talk"
go named "press=studio · Translating the oven;wait=.8;talk"
# the card is a chat: it scrolls, up to its start, and back to the end
go scroll "watch=Solis/3;wait=.8;talk;wheel=580,700,4000;wait=.8;note=up;talk;tree=$out/scroll.tree"
# a computer is held: one message to everybody on it, or in one of its teams; and what Claude Code can be told to do there, after a "/"
attic="$(sed -n 's/.*Button "attic, [^"]*session" at \([0-9]*\),\([0-9]*\) size .*/\1 \2/p' "$out/work.tree" | head -1 | awk '{ print $1 + 276 "," $2 + 42 }')"
size=1000x900 go horn "rclick=$attic;wait=.8;tree=$out/horn.tree;type=/re;wait=.5;tree=$out/horn2.tree;key=down;wait=.2;key=return;wait=.3;key=return;wait=.4;tree=$out/horn3.tree;key=return;wait=3;tree=$out/horn4.tree"
# one oracle in all its places: out of the ring round its face
size=1000x900 go tellall "rclick=$solis;wait=.8;tree=$out/tell1.tree;press=Tell all 3;wait=.6;tree=$out/tell2.tree;shout=Where are you all?;tree=$out/tell3.tree;wait=2$(printf ';wait=1;rested%.0s' 1 2 3 4 5 6 7 8);watch=Solis/3;wait=1;tree=$out/tell4.tree"
go shout "call=studio/home;wait=.4;shout=Please push what is finished;press=Close;wait=.3;tree=$out/shout.tree"
go some "call=attic;wait=.4;press=At work, 4;wait=.2;shout=How far are you?"
# by what one works on, wherever it runs; and one message to everybody on it
go works "level=works;wait=.4;works;tree=$out/works.tree;press=harbour-works, ;wait=.4;tree=$out/works2.tree;press=Show 24 more;wait=.4;tree=$out/works3.tree;press=Only those at work;wait=.4;tree=$out/works4.tree"
go workhorn "level=works;call=work:harbour-works;wait=.4;tree=$out/workhorn.tree;shout=The harbour is closed today"
go joined "level=works;title=harbour-works/The harbour;wait=.3;works;title=The harbour/demo-co;wait=.3;note=one;works;tree=$out/joined.tree;apart=demo-co;wait=.3;note=apart;works"
# a computer that was there falls silent
go hush "hush=attic;wait=6;desk;tree=$out/hush.tree"
# an AI works the app, over a socket of its own
export OC_NEXT_DESK_SOCK="$out/ai.sock"; go ai "wait=9;tree=$out/ai.tree;desk"; unset OC_NEXT_DESK_SOCK
tell() { OC_NEXT_DESK_SOCK="$out/ai.sock" "$exe" tell "$@"; echo "rc=$?"; }
{ for _ in $(seq 50); do [ -S "$out/ai.sock" ] && break; sleep 0.1; done; sleep 2; ls -l "$out/ai.sock" > "$out/sock"
  tell list > "$out/list"; tell pin homekeeper > "$out/pin"; tell pin harbor > "$out/many"; tell pin nobody > "$out/none"; tell show lantern@attic > "$out/show"; tell level x > "$out/level"
  tell new --on attic --oracle night-watch --first "Look after the harbour" > "$out/new"; tell new --on studio --oracle solis > "$out/new2"
  printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}' '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"desk_unpin","arguments":{"who":"homekeeper"}}}' | OC_NEXT_DESK_SOCK="$out/ai.sock" "$exe" mcp > "$out/mcp"; } &
# what an AI does with notes: some lie there already, in the folder of a made-up app (it is a temporary one, by the number of its process), and it asks out of the
# folder of an oracle. In the second app somebody takes back whatever can be taken back
desk="$(cd "$(dirname "$exe")" && pwd)/$(basename "$exe")"; home="$out/github.com/demo-co/solis-oracle"; mkdir -p "$home"
one() { printf '"%s":{"id":"%s","text":"%s","by":"","at":%s,"changed":%s,"reads":true,"state":"%s"%s}' "$1" "$1" "$2" "$3" "$3" "$4" "${5:-}"; }
now="$(date +%s)000"
echo "{\"notes\":{$(one aaaaaa11-1 'The gate squeaks, says kim@attic.example' "$now" waiting),$(one abcdef11-1 'Paint the boat' "$now" waiting),$(one abcdef22-2 'Paint the oven' "$now" waiting),$(one bbbbbb11-1 'Which day?' "$now" waiting ',"question":"When?","choices":["Mon","Tue"],"answer":"Tue"'),$(one cccccc11-1 'Tell others' "$now" proposed ',"title":"Tell","repo":"demo-co/open","body":"B","wish":"approve"'),$(one dddddd11-1 'Long ago' "$now" done),$(one eeeeee11-1 'Ask me' "$now" waiting),$(one ffffff11-1 'For everybody' "$now" waiting),$(one 999999-11 'Taken back' "$now" open ',"issue":"demo-co/solis-oracle#3","wish":"undo"')}}" > "$out/seed.json"
echo '{"issues":[{"id":"demo-co/solis-oracle#7","title":"The gate","url":"https://github.example/7","at":1}],"at":'"$now"'}' > "$out/issues.json"
# a run of its own: note NAME WORDS... goes to the app $app, and what it says to the file NAME
note() { local to="$out/note.$1"; shift; (cd "$home" && OC_NEXT_DESK_SOCK="$out/$app.sock" "$desk" tell note "$@"; echo "rc=$?") > "$to"; }
begin() { app="$1"; export OC_NEXT_DESK_SOCK="$out/$1.sock"; go "$1" "$2"; pid=$!; disown; unset OC_NEXT_DESK_SOCK; }
seed() { data="${TMPDIR:-/tmp}/oc-next-places-$pid"; for _ in $(seq 200); do [ -S "$out/$app.sock" ] && [ -d "$data" ] && break; sleep 0.1; done; for f in issues seed; do cp "$out/$f.json" "$data/.$f"; done; mv "$data/.issues" "$data/issues.json"; mv "$data/.seed" "$data/notes.json"; }
state() { jq -c --arg i "$1" '.notes[] | select(.id | startswith($i)) | [.state, .issue, .joined, .title, .wish, .by, .reads]' "$data/notes.json"; }
limit=240 begin notes "wait=230"; { seed
  note list list; note list_all list --all; note add add "Call the harbour" ; note add2 add "Buy bread" --no-ai; note add0 add " "; note long add "$(head -c 20001 /dev/zero | tr '\0' a)"
  new="$(sed -n 's/.*written down: \([^"]*\)".*/\1/p' "$out/note.add")"; new2="$(sed -n 's/.*written down: \([^"]*\)".*/\1/p' "$out/note.add2")"; { state "$new"; state "$new2"; } > "$out/note.added"
  note two read abcdef; note short read aaaa; note nobody read 12345678; note gone task dddddd; note taken task 999999; note some read aaaaaa nobody12; state aaaaaa > "$out/note.untouched"
  note read read aaaaaa abcdef1; { state aaaaaa; state abcdef1; } > "$out/note.reading"; note again read cccccc
  for bad in 'demo-co/solis-oracle' 'solis-oracle#7' 'demo-co/solis-oracle#7x' 'demo-co/../x#1' "demo-co/solis-oracle#7
"; do note bad issue aaaaaa "$bad"; grep -q '^rc=1' "$out/note.bad" || echo "taken: $bad"; done > "$out/note.badids"; state aaaaaa > "$out/note.badafter"
  note issue issue aaaaaa demo-co/solis-oracle#12 --title "The gate squeaks"; state aaaaaa > "$out/note.issued"; note lost task aaaaaa
  note join join abcdef1 demo-co/solis-oracle#7; state abcdef1 > "$out/note.joined"
  note title task abcdef2 --title "$(printf 'x%.0s' $(seq 301))"; note task task abcdef2 --title "The oven"; state abcdef2 > "$out/note.tasked"
  note seven ask eeeeee "Which?" --choice 1 --choice 2 --choice 3 --choice 4 --choice 5 --choice 6 --choice 7; note ask ask eeeeee "Which one?" --choice Red --choice "Light blue"; jq -c '.notes["eeeeee11-1"] | [.state, .question, .choices, .answer]' "$data/notes.json" > "$out/note.asked"
  note nobody_said propose ffffff --repo demo-co/open --title T; note propose propose ffffff --repo demo-co/open --title "For all" --body "> For everybody"; jq -c '.notes["ffffff11-1"] | [.state, .repo, .title, .body]' "$data/notes.json" > "$out/note.proposed"
  note early issue ffffff demo-co/open#1; note yes issue cccccc demo-co/open#2; state cccccc > "$out/note.yes"
  note done done abcdef2; state abcdef2 > "$out/note.finished"; note unknown task bbbbbb --body x; note wrong edit bbbbbb "Other words"; note help
  printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"tools/list"}' '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"desk_note_add","arguments":{"text":"Out of a tool","no_ai":true}}}' \
    '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"desk_note_read","arguments":{"ids":["bbbbbb"]}}}' '{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"desk_note_ask","arguments":{"id":"bbbbbb","question":"Tuesday morning?","choices":["Yes","No"],"text":"Other words"}}}' \
    '{"jsonrpc":"2.0","id":5,"method":"tools/call","params":{"name":"desk_note_join","arguments":{"id":"bbbbbb","issue":"no issue"}}}' '{"jsonrpc":"2.0","id":6,"method":"tools/call","params":{"name":"desk_note_list","arguments":{"all":true}}}' | (cd "$home" && OC_NEXT_DESK_SOCK="$out/notes.sock" "$desk" mcp) > "$out/note.mcp"
  jq -r 'select(.id > 1) | "\(.id) \(.result.isError) \(.result.content[0].text)"' "$out/note.mcp" > "$out/note.mcpsaid"   # (the fields of a message come in any order)
  jq -c '.notes["bbbbbb11-1"] | [.state, .question, .choices, .answer]' "$data/notes.json" > "$out/note.mcpasked"
  for f in "$out/seed.json" "$data/notes.json"; do jq -c '[.notes[] | select(.id | length == 10 or . == "999999-11") | [.id, .text]] | sort' "$f"; done | uniq | wc -l | tr -d ' ' > "$out/note.texts"
  kill "$pid"; } &
limit=240 begin undone "wait=2$(for _ in $(seq 300); do printf ';wait=.5;press=Undo;tree=%s' "$out/undone.tree"; done)"; { seed
  # until the button was pressed: a busy computer takes its time
  back() { for _ in $(seq 60); do state "$1" | grep -q "$2" && break; sleep 0.25; done; state "$1"; }
  note u1 task aaaaaa --title "Other"; back aaaaaa '"waiting"' > "$out/note.back"
  note u2 add "Not meant"; back "$(sed -n 's/.*written down: \([^"]*\)".*/\1/p' "$out/note.u2")" dropped > "$out/note.dropped"
  note u3 issue abcdef1 demo-co/solis-oracle#12; sleep 2; state abcdef1 > "$out/note.stays"; kill "$pid"; } &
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
check "a team tells on how many computers it runs" team1.tree 'Button "home on all 2 computers, 9 session"' && check "and at first shows those of the one it was opened under" team1.tree 'Button "Petkeeper, working, The cat.s collar"' 'Button "Atlas, free'
check "a press shows all of them, and where each one is" team2.tree 'Button "Atlas, free, .*, garden ada"' && check "with those from here" team2.tree 'Button "Petkeeper, working, .*, studio"'
check "or those of one computer" team3.tree 'Button "Atlas, free' 'Button "Petkeeper, working, The cat.s collar'
check "one that runs on a single computer has nothing to choose" team4.tree 'Button "Beacon, finished' 'library on all' && check "nor has a page that shows everybody" team5.tree 'Button "Atlas, free' 'home on all'
check "a new session begins with the computer it was asked for" find.tree 'Open on attic'
check "a folder Claude Code was never in is asked about, and not answered for the person" trust.tree 'Yes, go on'
check "after a yes it is there, at work on its first task" trust 'DESK 39 sessions .*works 8 .* FRESH'
check "and stands in that herdr session" trust 'library kim 12 open: .*Night Watch/works'
check "after a no nothing is left behind" no 'STEP choosing'
awk '/^NOTE after/{on=1} on' "$out/no" > "$out/no2"; check "not in the list either" no2 '^DESK 38 sessions'
awk '/^NOTE left/{on=1} on' "$out/esc" > "$out/esc2"; check "Esc is a no, too, and leaves no terminal behind" esc2 'STEP trust.*pane: "w90:p1"' 'w91:p1'
check "a herdr session without anybody can be chosen" known 'spare ada 1 open: Homekeeper/works'
check "another computer keeps the oracle that was chosen" same.tree 'demo-co/solis-oracle' 'Find an oracle'
check "Cmd-N opens the page, Esc leaves it" keys '^DESK 38 sessions on 4 computers, needs 1 works 7 done 16 free 14$'
check "who works is told on top, and first whoever waits" work.tree 'Button "Homekeeper, garden, waiting for you'
check "and can be put away" work2.tree 'Button "At work' 'Button "Harbor, studio'
grep -c 'Button "Mosaic' "$out/work.tree" | sed 's/^/times /' > "$out/once"; check "an oracle stands there once, however many of its places work" once '^times 1$' && check "whoever worked a while ago stands behind them in the same line" work.tree 'Button "River, attic, free, Water level, north station, 1[0-9] min"'
check "and says how many" work.tree 'Button "Mosaic, studio, attic, working, 3 at work'
check "a click on one of its worktrees beside it reads there" named '^WATCH (Harbor|Mosaic)@studio open'
check "a pin stands over the page" pins.tree 'Button "Solis, .*(working|free)' && check "in the order in which they came" pins 'PINS Homekeeper@garden Solis@'
awk '/^NOTE less/{on=1} on' "$out/pins" > "$out/pins2"; check "and goes again" pins2 'PINS Solis@' 'PINS Homekeeper'
check "all places of an oracle in one, and each message says where" every.tree 'Button "Only .* · attic"' && check "and the other computer" every.tree 'Button "Only move db · garden ada"'
grep -Eo 'StaticText "((Yesterday|Today) )?[0-9]{2}:[0-9]{2}" at [0-9]+,-?[0-9]+' "$out/every.tree" | sed -E 's/.*"(Today |Yesterday )?([0-9:]+)" at [0-9]+,(-?[0-9]+)/\3 \1 \2/' | sort -n | awk '{ t = ($2 == "Yesterday" ? "0" : "1") $NF; if ($2 == "Today") d = 1; if ($2 == "Yesterday") d = 0; k = d $NF; if (k < was) bad = 1; was = k; n++ } END { print (bad ? "mixed" : "in order") " " (n > 5) }' > "$out/order"
check "by the clock" order '^in order 1$'
check "what one writes there goes to the place that is named" every.tree 'TextArea "To Weekly solar report at studio"' && check "and to that one alone" every2.tree 'How is the sun today'
check "a click on a place reads that one alone" every3.tree 'move the database|Move the database' 'Button "Only '
check "a picture is seen in the field before it goes, and can be taken out" bags1.tree '"look[.]png" at .* size 64x64' && check "all of them" bags1.tree 'Button "Remove second[.]png"' && check "a file, too" bags1.tree 'Button "Remove notes[.]txt"'
check "they go with the words, without the one that was taken out" bags 'last: I see 1 picture[.] I am at this computer' && check "and stand in the chat as they were picked" bags2.tree 'Button "Look at look[.]png"' 'second[.]png' && check "the file by its name" bags2.tree 'StaticText "notes[.]txt"'
check "a picture without a word goes to another computer" bag 'last: I see 1 picture[.] I am at kim@attic' && check "and the field is empty again" bag1.tree 'Look at look[.]png' 'Remove look'
check "one that cannot be read says so where it stands" bag2.tree 'empty[.]png did not get there' && check "and the words stay with it" bag3.tree 'Remove empty[.]png' && check "with the reason" bag 'PROBLEM That file could not be read'
check "the switch puts its terminal in the place of the messages" screen.tree '"Its terminal"' 'StaticText "The start of this chat"'
check "all of its places are a chat again" screen2.tree 'Button "Only .* · attic"' '"Its terminal"'
check "the keys do the same, for the place the words go to" screen3.tree '"Its terminal"' 'Button "Only ' && check "and it says which one that is" screen3.tree 'TextArea "To Weekly solar report at studio"'
check "a question there leads to its answers" screens.tree 'Button "Waits for you[.] Answer in the chat"' 'Button "2, Everything"' && check "in the chat" screens2.tree 'Button "2, Everything"' '"Its terminal"'
check "whoever was written to from here stays in front of what ran after it" wrote '^RESTED Tide, Pigment, River'
part() { awk -v n="NOTE $2" '$0 == n {on=1; next} /^NOTE /{on=0} on' "$out/$1" > "$out/$1.$2"; }
for p in one left two third three open shut; do part faces $p; done; part crossed gone; for p in off back bar; do part pinned $p; done
check "three faces and no more: whoever was looked at longest ago goes" three '^FACES Harbor .* [|] Pigment .* [|] River [^|]*$' 'Tide'
check "made small, somebody is a round face at the side" faces.one '^FACES Solis right small 1.00$' && check "the mouse takes it to the other side" faces.left '^FACES Solis left small 0[.]3'
check "pushed over the edge half of it is left, and there may be more of them" faces.two '^FACES Solis left away 0[.]3[0-9] [|] Tide right small 1.00$' && check "each a button" faces.tree 'Button "Solis, put away at the edge' && check "the other one, too" faces.tree 'Button "Tide, made small'
check "whoever comes next leaves them where they are" faces.third '^FACES Solis left away 0[.]3[0-9] [|] Tide right small 1.00 OPEN Harbor$' && check "and becomes the third" faces.three '^FACES Harbor right small 1.00 [|] Solis left away .* [|] Tide right small 1.00$'
check "a click opens it" faces.open 'OPEN Solis$' 'FACES .*Solis .*OPEN' && check "closed, it is gone, and the others stay" faces.shut '^FACES Harbor right small 1.00 [|] Tide right small 1.00$'
check "over the cross a face is gone" crossed.gone '^FACES $'
check "the pins can stand at the sides" pinned '^FACES Homekeeper right away 0.02 pin [|] Solis right away 0.12 pin$' 'STAGE' && check "and not in the bar" pinned.tree 'Button "Pins back into the bar"' 'Button "Solis, attic, (working|finished|free)"'
check "a pin goes with its face" pinned.off '^FACES Solis right away 0.12 pin$' && check "and is no pin any more" pinned.off 'PINS Solis@' 'PINS Homekeeper' && check "and it can be had back, where it was" pinned.back '^FACES Homekeeper right away 0.02 pin [|] Solis'
check "and all of them go back into the bar" pinned.bar '^FACES $' && check "which is there again" pinned2.tree 'Button "Pins to the sides"'
check "an address shows whose it is" address '^WATCH River@attic open 2 messages'; part address nobody; check "and one of nobody changes nothing" address.nobody '^WATCH River@attic open 2 messages'
check "a click on somebody brings them to the corner" look '^WATCH Solis@attic open 2 messages'
check "somebody in several places comes up with all of them" look '^WATCH Solis@attic open .* ALL ' && check "each with its messages" look.tree 'Button "Only move db · garden ada"'
check "but one that was pressed by its name comes alone" named '^WATCH (Harbor|Mosaic)@studio open' ' ALL '
check "and they stand by the clock" every '^EVERY [0-9]+ messages of 3 of 3 places, by the clock, .*unread 0, silent 0'
check "a place that does not answer is told, and the others stay" silent.tree 'cannot be read at the moment' && check "also what was read there before" silent '^EVERY [0-9]+ messages of 3 of 3 places, by the clock, .*unread 0, silent [1-9]'
check "with every place they are in, and the way to Oracle One" look.tree 'Button "garden ada . move db, finished'; check "with all the rest of the chat" look.tree 'Button "Open its chat in Oracle One'
awk '/^NOTE again/{on=1} on' "$out/look" > "$out/look2"; check "a second click makes the card small" look2 '^WATCH Solis@attic small'
check "and it can be put away at the edge" look2 '^WATCH Solis@attic away' && check "from where it comes back" away.tree 'Button "Solis, put away at the edge'
check "it scrolls up to the first word" scroll.tree 'StaticText "The start of this chat"' && check "from the newest, where it begins" scroll 'atBottom true holdsEnd true'
awk '/^NOTE up/{on=1} on' "$out/scroll" > "$out/scroll2"; check "and stays there" scroll2 'SCROLL offset 0 .*atBottom false'
check "words written there arrive, and the answer comes" write 'last: Got it\. I am at this computer'
check "a click on an answer answers its question" choose 'last: .*done as you chose' ' ASKS ' && check "and it is the one that was clicked" choose.tree 'done as you chose[.] [(]Everything[)]' && check "and it works on" choose 'needs 0 works 8'
check "while it asks, words do not go astray" early 'PROBLEM It is asking you something\. .* ASKS Only today'
check "a question is there to be read" asks "^WATCH Homekeeper@garden ada open .*ASKS Only today's changes / Everything"
check "a right click brings out all their places" moons.tree 'Button "attic . Sun forecast for tomorrow, working' && check "and what one can do" moons.tree 'Button "Pin"' 'Button "Pin to'
awk '/^NOTE beside/{on=1} on' "$out/moons" > "$out/moons2"; check "a click beside them closes it" moons2 '^WATCH nobody' ' HELD '
check "somebody who is in one place has none: the card comes at once" single '^WATCH Homekeeper@garden ada open' ' HELD '; check "and is pinned there" single 'PINS Homekeeper@garden'
check "a click on one of them goes there" moons2 '^WATCH Solis@garden ada open'
check "so does the held button, let go over it" carry '^WATCH Solis@garden ada open'
check "a computer that is held takes one message for everybody on it" horn.tree 'Group "Megaphone to attic"'; check "and says to how many it goes" horn.tree 'Button "Send to 20"'
check "what it can be told to do stands there after a slash" horn2.tree 'Button "/release-notes, ' 'Button "/weather'
check "a command is asked about once more" horn3.tree 'runs at once in 20 terminals' 'have it'
check "and then all of them have it" horn4.tree '20 of 20 have it · /review'
check "somebody in several places can be told something in all of them" tell1.tree 'Button "Tell all 3"' && check "each place is there" tell2.tree 'Group "Megaphone to Solis"' && check "by its computer" tell2.tree 'Button "Solis, garden ada, finished' && check "all of them are meant" tell2.tree 'Button "Send to 3"'
check "and all of them have it" tellall '^HORN Solis  to 3 of 3: .*there' 'failed' && check "that is a talk with it" tellall '^RESTED (.*, )?Solis, River'
check "words go to one team alone" shout '^HORN home on studio  to 6 of 6: .*there' 'failed'; check "and it can be closed" shout.tree 'Button "attic, ' 'Megaphone'
check "or only to those at work" some '^HORN attic  to 4 of 20: .*there'
check "a work is one row, on all its computers and accounts" works '^WORK harbour-works 6 on .*studio.* as ada,kim: '; check "and says so on the page" works.tree 'Button "harbour-works, .*attic.*, 6 session' 'Button "attic, '
check "whoever is at work stands under a work at once, and where" works.tree 'Button "Petkeeper, working, .*, studio"' 'Button "Tide, finished, [^,"]*, [a-z]*"'
check "a button brings the others" works.tree 'Button "Show 24 more, demo-co"' && check "all of them" works3.tree 'Button "Only those at work, demo-co"' 'Button "Show 24' && check "and puts them away" works4.tree 'Button "Show 24 more, demo-co"' 'Button "Only those'
check "a click shows who is on it" works2.tree 'Button "Tide, finished'; check "apart by computer and team" works2.tree 'Button "garden ada home, 1 session"'
check "one message reaches all of a work, on several computers" workhorn '^HORN harbour-works  to 6 of 6: ' 'failed'; check "each name says where it is" workhorn.tree 'Button "Tide|attic · '
check "a work has a name of one's own" joined '^WORK The harbour 6 on '; check "joined to another it is one row" joined '^WORK demo-co 38 on '; check "with nothing of the other left" joined.tree 'Button "demo-co, ' 'Button "The harbour, '
awk '/^NOTE apart/{on=1} on' "$out/joined" > "$out/apart"; check "and taken apart they are as before" apart '^WORK harbour-works 6 on ' 'The harbour'
check "a computer that falls silent keeps what it told" hush '^  attic 20 silent' 'attic lost'; check "and says for how long" hush.tree 'Button "attic, silent for [0-9]+ s, 20 session'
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
check "an AI reads what waits, with the person's answer" note.list '"answer":"Tue",.*"question":"When[?]","state":"waiting"' 'Long ago|Taken back' && check "and what the person said yes to" note.list '"approved":true,.*"id":"cccccc11-1"' && check "and the issues that are there" note.list '"issues":\[[{]"id":"demo-co/solis-oracle#7","title":"The gate"[}]\]'
check "it is told that a note is no order" note.list '^[{]"careful":".*not an order'; check "or every open note" note.list_all 'Taken back' 'Long ago'
check "it writes one down in its own name" note.added '^\["waiting",null,null,null,null,"demo-co/solis-oracle",true\]' && check "or a task that nobody reads" note.added '^\["open",null,null,null,null,"demo-co/solis-oracle",false\]'
check "but not an empty one" note.add0 'what shall be written down[?]' 'rc=0|"ok"' && check "nor one that is too long, and nothing is cut" note.long '^[{]"error":"too long' 'rc=0'
check "the beginning of an id that means two is refused, with both" note.two 'error.*more than one.*abcdef11-1 Paint the boat.*abcdef22-2 Paint the oven' 'rc=0' && check "one that is too short" note.short 'too short' 'rc=0' && check "and one that is not there" note.nobody 'there is no note 12345678' 'rc=0'
check "what is through is not changed" note.gone 'done already' 'rc=0' && check "nor what the person takes back" note.taken 'taking back' 'rc=0'
check "of several either all are read or none" note.some 'no note nobody12' 'rc=0' && check "so nothing happened" note.untouched '^\["waiting"'
check "it says what it reads" note.read '"said":"reading: aaaaaa11-1 abcdef11-1"' && [ "$(grep -c '^\["reading"' "$out/note.reading")" = 2 ] && echo ok > "$out/note.both"; check "and both are being read" note.both ok; check "but only what waits" note.again 'does not wait' 'rc=0'
wc -c < "$out/note.badids" | sed 's/ //g;s/^/bytes /' > "$out/note.badsize"; check "what is no issue is refused" note.badsize '^bytes 0$' && check "and changes nothing" note.badafter '^\["reading",null'
check "a note becomes the issue it opened" note.issued '^\["open","demo-co/solis-oracle#12",null,"The gate squeaks",null' && check "and stays it" note.lost 'demo-co/solis-oracle#12 already' 'rc=0'
check "or is added to one that was there" note.joined '^\["open","demo-co/solis-oracle#7",true,'
check "a title that is too long is refused" note.title 'title has' 'rc=0' && check "a plain task" note.tasked '^\["open",null,null,"The oven"' && check "that gets done" note.finished '^\["done"'
check "seven choices are too many" note.seven 'at most 6' 'rc=0' && check "it asks the person" note.asked '^\["asking","Which one[?]",\["Red","Light blue"\],null\]$'
check "a proposal needs its text" note.nobody_said 'a title and a body' 'rc=0' && check "and waits for the person" note.proposed '^\["proposed","demo-co/open","For all","> For everybody"\]$' && check "no issue before the yes" note.early 'not said yes' 'rc=0' && check "and one after it" note.yes '^\["open","demo-co/open#2",null,"Tell",null'
check "an option that is not known is refused" note.unknown 'does not know --body' 'rc=0' && check "and no command changes the words" note.wrong 'How a reader works' 'rc=0' && check "no words, no command" note.help 'How a reader works'
check "the notes as tools" note.mcp '"name":"desk_note_propose"' && check "one is written down" note.mcpsaid '^2 false .*written down' && check "one is asked about" note.mcpasked '^\["asking","Tuesday morning[?]",\["Yes","No"\],null\]$' && check "a no is an error there" note.mcpsaid '^5 true .*which issue' && check "and the list" note.mcpsaid '^6 false .*Out of a tool'
check "and the words of all of them are as they were" note.texts '^1$'
check "what became of a note can be taken back" note.back '^\["waiting",null,null,null,null' && check "and one that was written down" note.dropped '^\["dropped"' && check "but not what was done on GitHub" note.stays '^\["open","demo-co/solis-oracle#12"' && check "which is told without that button" undone.tree 'opened demo-co/solis-oracle#12 out of' 'Button "Undo"'
if [ $# -gt 0 ]; then
  port="${PORT:-4796}"; .build-one/debug/OracleOne --lang en --size 1000x700 --limit 620 --door "$port" --do "wait=600" > "$out/mac" 2>&1 & mac=$!   # (it is stopped below; on a busy computer the fingers need minutes)
  for _ in $(seq 60); do curl -s -o /dev/null "http://127.0.0.1:$port/one/hello" && break; sleep 0.1; done
  scripts/ios.sh shot desk "$1" "$out/pad.png" "" --lang en --server "http://127.0.0.1:$port/?pair=stage" --do "until=listed;wait=1.5;desk;pin=Homekeeper;new=attic/river;wait=1;oracle=night;first=Good evening;go;shot=$out/ask.png;yes;wait=2.5;desk" > "$out/pad" 2>&1
  # with a finger: held, carried to one of the places and let go; a tap, the chat in the other app, and the button that leads back. (No language is named: the
  # words that are looked for stand in both)
  scripts/ios.sh run one "$1" --server "http://127.0.0.1:$port/?pair=stage" > /dev/null 2>&1; sleep 3
  scripts/ios.sh tap desk "$1" "wait=3;carry=@512,955,Solis, attic;wait=1;has=It is moved;tap=Message Solis;wait=.6;type=Thank you;tap=Send;wait=4;has=Got it;tap=Homekeeper, garden;wait=3;has=Only today;tap=2, Everything;wait=6;has=as you chose;has=Waits for your answer;tap=Oracle One;app=one;wait=1;tap=Oracle Desk;app=desk;wait=2;tap=Teams;wait=1;hold=attic, 2 teams;wait=3;has=Megaphone to;drag=700,200,960,205;wait=1;has=Megaphone to" --server "http://127.0.0.1:$port/?pair=stage" > "$out/hand" 2>&1
  # the other way: a chat's menu leads here, with that oracle, and so does the button over the list
  scripts/ios.sh tap one "$1" "wait=3;tap=River;wait=1.5;tap=More;wait=.8;tap=Show in Oracle Desk;wait=2.5;app=desk;wait=1;has=Looking at River;tap=Open its chat in Oracle One;wait=2;app=one;wait=1;tap=Oracle Desk;wait=2;app=desk" --lang en --server "http://127.0.0.1:$port/?pair=stage" > "$out/over" 2>&1; kill $mac 2> /dev/null
  check "a chat in Oracle One leads here, with its oracle" over '^HAS Looking at River: yes'
  check "and the arrow leads back" over '^one is in front' && check "from where a button over the list comes here again" over '^tap Oracle Desk'
  check "the iPad has every session, through the Mac" pad '^DESK 9 sessions on 4 computers'
  check "and opens one there" pad '^DESK 10 sessions .* FRESH'
  check "and pins one" pad 'PINS Homekeeper@garden'
  check "held with a finger, and let go over one of the places, that one is read" hand '^HAS It is moved: yes'
  check "one writes back there with a finger, and gets an answer" hand '^HAS Got it: yes'
  check "a tap shows what somebody asks" hand '^HAS Only today: yes'
  check "another tap answers it" hand '^HAS as you chose: yes'; check "and the card knows that it waits no more" hand '^HAS Waits for your answer: no'
  check "and the button beside the field opens Oracle One" hand '^one is in front'
  check "and its button leads back" hand '^desk is in front'
  check "a computer that is held opens the megaphone" hand '^HAS Megaphone to: yes'; check "and a finger draws it away, also from one of its rows" hand '^HAS Megaphone to: no'
  s4=s%3A00000000-0000-4000-8000-000000000004
  scripts/ios.sh shot one "$1" "$out/back.png" "" --lang en --do "wait=2;url=oracle-one://chat/$s4?from=oracle-desk;wait=1.5;nav" > "$out/one" 2>&1
  check "a session opens in Oracle One by its address" one 'NAV chat=s:00000000-0000-4000-8000-000000000004'
fi
echo "$n failed, $out"
exit "$n"
