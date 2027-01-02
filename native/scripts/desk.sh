#!/bin/bash
# Proves Oracle Desk on made-up computers (Sources/OracleCore/Demo/DemoShell.swift): the real app, no network. On an iPad the same steps go through the
# door of Oracle One; scripts/far.sh asks that one.
#   swift build --scratch-path .build-one --product OracleDesk && scripts/desk.sh [DEVICE]      ends with the number of failures
# With a simulator's name also the iPad app, through the door of a Mac app on made-up computers (scripts/ios.sh build desk one; about two minutes more).
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-one/debug/OracleDesk}"; out="$(mktemp -d)"; n=0
# (two at a time: each is a whole app, and somebody works on this Mac. MOST=60 is much quicker where nobody does)
export OC_NEXT_WAVE=0.3   # (seconds between the waves of a message to many)
go() { while [ "$(pgrep -P $$ -f -- "--do settled" | wc -l)" -ge "${MOST:-2}" ]; do sleep 0.2; done; "$exe" --lang en --size "${size:-760x900}" --limit "${limit:-60}" --do "settled;$2" > "$out/$1" 2>&1 & }
go all "desk;tree=$out/first.tree;press=library;wait=.3;tree=$out/team.tree;level=sessions;wait=.3;tree=$out/all.tree"
size=834x1150 go tear "watch=Solis;wait=.8;tear=50;snap=900;tear=-40;snap=0;tear=-50;snap=-900;tear=150;snap=0;tear=-150;snap=0;tear=50;snap=0;beside=Petkeeper;wait=.5;tear=300;snap=0;two;tear=-300;snap=0;two"
size=834x1150 go smart "talks=Tide/3;wait=.4;tree=$out/smart1.tree;smart;tree=$out/smart2.tree;press=Close;wait=.3;press=Not now;wait=.4;tree=$out/smart3.tree"
size=834x1150 go sprout "hold=Solis;wait=.4;stay;take=sprout;wait=.4;tree=$out/sprout.tree;sprout=fix the solar chart;sprouted;wait=.6;sent;two"
size=834x1150 go board "canvas=Pigment;wait=1;board=0.45,0,0;tree=$out/board.tree;press=45 percent;wait=.5;board=1.08,30,0;board=1,400,0"
for t in on off; do OC_NEXT_THRIFT=$t size=1000x900 go shots$t "watch=Pigment;wait=1.2;press=3 steps;wait=.4;press=Ran render;wait=1.5;tree=$out/shots$t.tree"; done
for t in stays goes; do OC_NEXT_THRIFT=off OC_NEXT_LOOKS=$t size=1000x900 go looks$t "watch=Solis/1;wait=1.6;tree=$out/looks$t.tree"; done
OC_NEXT_THRIFT=on OC_NEXT_LOOKS=stays size=1000x900 go lookson "watch=Solis/1;wait=1.6;tree=$out/lookson.tree"
OC_NEXT_WAVE=6 size=1000x900 go waves "call=attic;wait=.4;tree=$out/waves0.tree;shouts=Where are you all?;wait=1.2;waves;tree=$out/waves1.tree;press=Close;wait=.4;tree=$out/waves2.tree;press=Do not send the rest;wait=6.6;sent;tree=$out/waves3.tree"
OC_NEXT_WAVE=5 size=1000x900 go hurry "call=attic;wait=.4;shouts=All of you now;wait=1;press=Send the rest at once;wait=2.5;waves;sent"
# a face brought up to the pins is one, where the mark was; a pin brought along the line stands there; and one step of a mission, opened
size=1000x700 go bypin "pin=Homekeeper;pin=Tide;pin=River;pins=bar;wait=.8;pull=320,425,300,72;wait=1;pinned;note=moved;pull=480,70,150,72;wait=.8;pinned;note=back;pull=320,425,500,300;wait=.6;pinned;note=undone;pull=434,425,900,70;wait=.8;pinned;press=Undo;wait=.4;pinned"; size=1000x700 go nopin "pins=bar;wait=.8;pull=320,425,500,60;wait=.8;pinned"
size=1000x900 go recall "doze=River;asleep;recall=River/is the water high;tree=$out/recall.tree;press=Back to the chat;wait=.3;tree=$out/recall1.tree"
size=1000x900 go minds "watch=Tide/2;wait=1.2;mind;tree=$out/minds.tree;think=Sonnet/high;note=there;tree=$out/minds1.tree;watch=Harbor;wait=.8;watch=Tide/2;wait=1;mind"
size=1000x700 go ranks "pin=Pigment;pins=bar;talks=Tide/3;talks=River/4;talks=Pigment/5;talks=Ember/6;wait=.5;behind"
size=1000x1250 go detail "watch=Solis;wait=2.5;mission;wait=.5;tree=$out/folded.tree;press=1 step done;wait=.4;press=Read 90 days;press=Hold it against;wait=.4;tree=$out/detail.tree;press=Forecast the sun;press=2 milestones done;wait=.4;press=A reading every;wait=.4;tree=$out/detail2.tree;press=Ask for it;wait=1;sent"
# a mission by the clock (its file changes while the app is open), and a card that was closed or put away by mistake
mkdir -p "$out/clock"; scripts/desk/mission.sh "$exe" "$out/clock" & clock=$!
size=1000x800 go mislaid "talks=Tide/9;talks=Solis/6;watch=Tide;wait=1;tuck;wait=.8;watch=Solis;wait=.8;press=Make it small;wait=.8;lastaway;tree=$out/mislaid.tree;watch=Harbor;wait=.8;note=other;lastaway;press=Close;wait=.5;tree=$out/mislaid2.tree;two;press=Open again;wait=.8;note=again;two"
# a token that is used up: its card in the chat, the best other one chosen, one press; and the same card by hand, out of the menu
size=1000x900 go spent "spent;watch=Tide;wait=2;tree=$out/spent.tree;press=Go on with blue;wait=.6;tree=$out/spent1.tree;wait=9;sent;tree=$out/spent2.tree"; size=1000x900 go anew "watch=Harbor;wait=1.5;hold=Harbor/card;take=token;wait=2;tree=$out/anewcard.tree;press=Only restart;wait=9;sent"
# who shall sleep, by computer and by herdr session: only who is shown goes; and the oracle of a card is called into its chat
size=1000x900 go picks "smart;wait=1.5;tree=$out/picks0.tree;press=garden,;wait=.5;tree=$out/picks1.tree;press=All,;wait=.4;tree=$out/picks2.tree"; size=1000x900 go calls "level=tasks;wait=1;press=Board;wait=.6;press=Only Solis;wait=.5;tree=$out/calls.tree;press=Open Solis;wait=1;talk"
size=1000x1100 go mission "watch=Solis;wait=2.5;mission;wait=.5;tree=$out/mission.tree;press=Yes, Friday;wait=1;sent;tree=$out/mission2.tree;watch=Tide;mission;wait=.5;tree=$out/mission3.tree;press=Ask for it;wait=1;sent"
size=1000x860 go brim "watch=Petkeeper;stand=small;side=right;wait=.8;pull=942,802,500,12;wait=1;standing"
size=1000x860 go brimless "watch=Petkeeper;stand=small;side=right;wait=.8;pull=942,802,500,120;wait=1;standing"
size=834x1150 go both "watch=Solis/2;wait=.5;beside=Petkeeper;wait=.8;tree=$out/both.tree;both=Good night;wait=1;sent"
size=834x1150 go face "watch=Solis/2;wait=.8;press=Ask for a picture;wait=1.5;sent;tree=$out/face.tree;pass=Good night;wait=.3;takes1=1;sent"
go fold "level=computers;wait=.3;desk;press=garden, 2 teams;wait=.3;tree=$out/fold.tree;level=sessions;wait=.3;tree=$out/fold2.tree"
# one team on two computers: its people here, everywhere, over there; and a team that is on one computer only
go team "level=computers;unfold=studio/home;wait=.5;tree=$out/team1.tree;press=home on all;wait=.5;tree=$out/team2.tree;press=home on garden;wait=.5;tree=$out/team3.tree"
go teams "level=computers;unfold=attic/library;wait=.5;tree=$out/team4.tree;level=sessions;wait=.5;tree=$out/team5.tree"
go find "new=attic/library;wait=.6;oracle=night;desk;tree=$out/find.tree"
# (its first task takes two seconds: looked at once, a busy computer misses it)
go trust "new=attic/library;wait=.6;oracle=night;first=Say hello;go;desk;tree=$out/trust.tree;yes$(printf ';wait=.5;desk%.0s' 1 2 3 4 5 6 7 8)"
go no "new=attic/library;wait=.6;oracle=night;go;no;desk;leave;wait=1.2;note=after;desk"
go esc "new=attic/library;wait=.6;oracle=night;go;key=esc;wait=1;note=left;desk;new=attic/library;wait=.6;oracle=night;go;desk"
# everything is an app: our own pages and those of plugins in one list. In the bar stand the list, Tasks, Canvas and the nine dots
go packs "packs;level=apps;wait=.4;packs;tree=$out/packs.tree;press=Projects;wait=.4;packs;away=works;packs;away=teams;away=sessions;away=tasks;away=computers;packs;place=works;level=works;packs"
# with another agent than Claude Code, where it is installed: what it asks first, its trust and then its hooks, is answered on the page. On a computer that has only Claude Code nothing is asked
size=1000x900 go runs "new=attic/library;wait=.8;runs=omx;oracle=night;first=Say hello;tree=$out/runs.tree;go;desk;tree=$out/runs1.tree;yes;desk;tree=$out/runs2.tree;says=Trust all and continue;wait=.6;desk"
go plain "new=attic/library;wait=.8;runs=omp;oracle=solis;tree=$out/plain.tree;computer=garden;wait=.8;tree=$out/plain1.tree;runs=omp;go;wait=.8;desk"
go known "new=garden/spare;wait=.6;oracle=homekeeper;first=What is left from last night?;go;desk;wait=.5;desk;wait=.9;desk"
go same "new=attic;wait=.8;oracle=solis;computer=studio;wait=.8;desk;tree=$out/same.tree"
go pins "pin=Homekeeper;pin=Solis;wait=.3;desk;tree=$out/pins.tree;unpin=Homekeeper;wait=.2;note=less;desk"
# where Solis stands in the line of those at work: there the mouse goes
size=1000x900 go work "tree=$out/work.tree;press=At work;wait=.3;tree=$out/work2.tree"; wait $!
# (looked at when the faces have come to rest: they glide to their places)
# the window opens under the pointer, and the other computers answer a second and a half later. Then somebody begins to work, and at last the pointer goes
OC_NEXT_LATE=1.5 "$exe" --lang en --size 1000x900 --limit 90 --do "hover=page;settled;wait=1.5;tree=$out/under1.tree;watch=Tide;wait=2;reply=How is the tide?;wait=4;tree=$out/under2.tree;hover=;wait=.6;tree=$out/under3.tree" > "$out/under" 2>&1 &
# the same, and the others answer at once: this computer stands on the page alone, and with the next picture everybody is there
OC_NEXT_HERE=1.2 "$exe" --lang en --size 1000x900 --limit 90 --do "hover=page;settled;wait=1.5;tree=$out/once.tree" > "$out/onceout" 2>&1 &
home="$(sed -n 's/.*Button "Homekeeper, garden, waiting[^"]*" at \([0-9]*\),\([0-9]*\) size \([0-9]*\)x.*/\1 \2 \3/p' "$out/work.tree" | head -1 | awk '{ print int($1 + $3 / 2) "," $2 + 37 }')"
solis="$(sed -n 's/.*Button "Solis, attic, working[^"]*" at \([0-9]*\),\([0-9]*\) size \([0-9]*\)x.*/\1 \2 \3/p' "$out/work.tree" | head -1 | awk '{ print int($1 + $3 / 2) "," $2 + 37 }')"
# somebody is looked at, and somebody is held: with the mouse, and then where their places come out round the middle of the window
# the line of those at work: the newest in front; who stops stays a moment, and has its place again when it soon goes on; and those for whom there is no room
limit=120 go line "line;watch=Tide;wait=.6;reply=How is the tide?;wait=1.2;note=tide;line;watch=River;wait=.6;reply=And the river?;wait=1.2;note=river;line;wait=7;note=ended;line;watch=Tide;wait=.5;reply=Once more;wait=1.2;note=again;line;wait=32;note=gone;line"
# those at work are large on the first page, the list as it is grouped by choice, and one line on the others, always at the same height; and a page keeps what the person turned
go folds "tree=$out/fold1.tree;turn;wait=.4;tree=$out/fold2.tree;turn;wait=.4;tree=$out/fold3.tree;turn;wait=.4;tree=$out/fold4.tree;press=At work;wait=.4;tree=$out/fold5.tree;turn;wait=.4;tree=$out/fold6.tree;turn;wait=.4;tree=$out/fold7.tree;level=tasks;wait=.4;tree=$out/fold8.tree;level=works;wait=.4;press=At work;wait=.4;level=computers;wait=.4;tree=$out/fold9.tree"
size=420x900 go room "tree=$out/room.tree"
# somebody is found by name: with the keys alone, by a part of it, by a computer, by a Thai name without its marks
go sought "behind;seek=Ember;wait=.5;key=return;wait=.8;behind;seek=Tide;wait=.5;key=return;wait=.8;behind;seek=Solis;wait=.5;key=return;wait=.8;behind"
go seek "key=cmd+k;wait=.6;type=tid;wait=.4;tree=$out/seek.tree;key=return;wait=1.2;talk;key=cmd+k;wait=.6;type=zzz;wait=.4;tree=$out/seek2.tree;key=esc;wait=.5;tree=$out/seek3.tree;seek=keep;seek=garden;seek=solis attic;seek=tasks;seek="
mkdir -p "$out/seekth.data/avatars"; echo "แม่น้ำ Oracle" > "$out/seekth.data/avatars/river-oracle.name"; OC_NEXT_DATA="$out/seekth.data" "$exe" --lang en --limit 60 --do "settled;wait=1.5;seek=แมนำ" > "$out/seekth" 2>&1 &
size=1100x900 go look "press=Solis, attic;wait=.8;talk;tree=$out/look.tree;note=again;press=Solis, attic;wait=.4;talk;stand=away;wait=.4;talk;tree=$out/away.tree"
go every "watch=Solis/3;wait=.8;press=All 3 places;wait=1.5;every;tree=$out/every.tree;talk;reply=How is the sun today?;wait=5;tree=$out/every2.tree;press=Only move db;wait=.8;tree=$out/every3.tree;talk"
go issue "level=tasks;board=on;wait=1.5;card=river chart;wait=1;tree=$out/issue.tree"
size=1100x1300 go kids "hold=Solis;wait=.4;stay;take=sprout;wait=.4;sprout=mend the pump;sprouted;wait=.6;press=Close;wait=.6;level=sessions;wait=1;tree=$out/kids.tree"
size=834x1150 go lowest "watch=Tide;wait=.5;tuck;wait=.8;watch=Harbor;wait=.5;tuck;wait=.8;watch=Solis;wait=.5;tuck;wait=1.2;tree=$out/lowest.tree"
size=834x1150 OC_NEXT_DOCK=1 go dock "talks=River/9;talks=Tide/7;talks=Homekeeper/5;talks=Pigment/4;talks=Solis/3;pin=Solis;wait=.6;tree=$out/dock0.tree;level=tasks;wait=1;tree=$out/dock1.tree;press=Tide, studio, done, unread, Dock;wait=1;tree=$out/dock2.tree;press=Close;wait=.8;tree=$out/dock3.tree"
size=834x1150 OC_NEXT_DOCK=1 go docklow "talks=River/9;talks=Tide/7;pin=Solis;wait=.4;level=tasks;wait=.8;sink=20;wait=.5;sink=60;wait=.8;tree=$out/low1.tree;level=voice;wait=.8;tree=$out/low2.tree;press=Bring the Dock back;wait=.8;tree=$out/low3.tree"
go silent "watch=Solis/3;wait=.8;every;hush=garden;wait=16;every;tree=$out/silent.tree"
# pictures and a file, picked and sent from the sidebar: to this computer, and one without a word to another; and one that cannot be read
sips -s format png -Z 300 ../docs/pictures/one.jpg --out "$out/look.png" > /dev/null; cp "$out/look.png" "$out/second.png"; echo hello > "$out/notes.txt"
go bags "watch=Solis/3;wait=.8;bag=$out/look.png;bag=$out/second.png;bag=$out/notes.txt;wait=.8;tree=$out/bags1.tree;press=Remove second.png;wait=.3;reply=Is this high?;wait=5;talk;tree=$out/bags2.tree"
go bag "watch=Solis/1;wait=.8;bag=$out/look.png;reply=;wait=5;talk;tree=$out/bag1.tree;bag=$out/empty.png;wait=.6;tree=$out/bag2.tree;reply=Words;wait=1.5;talk;tree=$out/bag3.tree"
go asks "watch=Homekeeper;wait=.4;talk"
# Oracle One sends somebody here, by an address
go address "url=oracle-desk://chat/s%3A00000000-0000-4000-8000-000000000004?from=oracle-one;wait=1.2;talk;note=nobody;url=oracle-desk://;url=oracle-desk://chat/nobody;wait=.5;talk"
# round faces at the sides: several of them, carried with the mouse, one onto the cross; and the pins there
size=1000x900 go faces "watch=Solis;wait=.6;stand=small;wait=1;note=one;faces;carry=[Solis, made small],200,300;wait=1;note=left;faces;tree=$out/facesleft.tree;carry=[Solis, made small],8,300;wait=1;watch=Tide;wait=.6;stand=small;wait=1;note=two;faces;tree=$out/faces.tree;watch=Harbor;wait=.6;note=third;faces;stand=small;wait=1;note=three;faces;click=[Solis, put away];wait=1;note=open;faces;press=Close;wait=.8;note=shut;faces"
size=1000x900 go sayslong "watch=Tide;wait=.5;stand=small;wait=.6;says.small=Done, and read.;wait=.5;tree=$out/sayshort.tree;says.small=The dust values went out every hour since midnight, but between three and five in the morning two of them came late: the net was away, and both were sent again by themselves at ten past five;wait=.6;tree=$out/sayslong.tree"
size=1000x900 go three "watch=Tide;wait=.5;stand=small;wait=.6;watch=Harbor;wait=.5;stand=small;wait=.6;watch=River;wait=.5;stand=small;wait=.6;watch=Pigment;wait=.5;stand=small;wait=.8;faces"
# drawn to the edge: the last one waits in the middle of it, a short pull brings it back, and whoever has a place of its own goes back there
size=1000x900 go tucked "watch=Tide;wait=.6;tuck;wait=1;note=one;faces;watch=Harbor;wait=.6;tuck;wait=1;note=two;faces;tree=$out/tucked.tree;carry=990,561,900,566;wait=1;note=out;faces;tuck;wait=1;note=again;faces;click=960,470;wait=1;note=before;faces;stand=small;wait=1;carry=942,381,60,300;wait=1;click=60,300;wait=1;tuck;wait=1;note=own;faces"
size=1000x900 go crossed "watch=Tide;wait=.6;stand=small;wait=1;faces;carry=942,842,500,824;wait=1.2;note=gone;faces"
size=1000x900 go pinned "pin=Homekeeper;pin=Solis;wait=.3;press=Pins to the sides;wait=.8;faces;tree=$out/pinned.tree;carry=962,100,500,824;wait=1.2;note=off;faces;desk;press=Undo;wait=.8;note=back;faces;press=Pins back;wait=.8;note=bar;faces;tree=$out/pinned2.tree"
# its terminal in the place of the messages, and back to them: with the switch, with the keys, and from a question
go screen "watch=Solis/3;wait=.8;press=Screen;wait=2.2;tree=$out/screen.tree;press=All 3 places;wait=1;tree=$out/screen2.tree;key=cmd+shift+i;wait=1.5;tree=$out/screen3.tree"
go screens "watch=Homekeeper;wait=1;screen;wait=1.5;tree=$out/screens.tree;press=Waits for you;wait=.5;tree=$out/screens2.tree"
# somebody is written to, and then two others get work with one message to both
go wrote "watch=Tide;wait=.6;reply=How is the tide?;wait=6;call=attic/studio;wait=.3;shout=Hello there;press=Close;wait=7;rested"
# and one writes back: words, an answer to a question, and words while a question stands
go write "watch=Solis/3;wait=1;reply=How much did we make today?;wait=8;talk"
go choose "watch=Homekeeper;wait=1.5;pick=2;wait=1.4;desk;wait=7;talk;tree=$out/choose.tree"
go early "watch=Homekeeper;wait=1.5;reply=Only the tests;wait=.6;talk"
size=1000x900 go moons "rclick=$solis;wait=.8;tree=$out/moons.tree;note=beside;click=900,850;wait=.4;talk;rclick=$solis;wait=.8;press=garden ada · move db;wait=1;talk"
size=1000x900 go single "rclick=$home;wait=.8;talk;tree=$out/single.tree;press=Pin;wait=.3;desk"
size=1000x900 go carry "hang=$solis,$solis;wait=.4;lines;letgo=$solis;key=esc;wait=.3;desk"
wait; chip="$(grep -m1 '^RING' "$out/carry" | grep -oE 'spot [0-9]+,[0-9]+' | sed -n '2s/spot //p')"
size=1000x900 go carry "held=$solis,$chip;wait=1;talk"
go named "press=studio · Translating the oven;wait=.8;talk"
# the card is a chat: it scrolls, up to its start, and back to the end
go scroll "watch=Solis/3;wait=.8;talk;wheel=580,700,4000;wait=.8;note=up;talk;tree=$out/scroll.tree"
# a computer is held: one message to everybody on it, or in one of its teams; and what Claude Code can be told to do there, after a "/"
# (on a device by holding it; on a Mac it is the first line of its menu, and a menu of the system cannot be opened unseen)
size=1000x900 go horn "call=attic;wait=.8;tree=$out/horn.tree;type=/re;wait=.5;tree=$out/horn2.tree;key=down;wait=.2;key=return;wait=.3;key=return;wait=.4;tree=$out/horn3.tree;key=return;press=Send the rest at once;wait=3;tree=$out/horn4.tree"
# those who are free, in the line of a computer and in the head of a card (all of sleeping: sleep.sh)
go moon "level=computers;wait=.3;tree=$out/moon1.tree;press=Let the free ones sleep (;wait=.6;tree=$out/moon2.tree"; go moonat "watch=Solis;wait=.8;tree=$out/moon3.tree"
# one oracle in all its places: out of the menu at its face
size=1000x900 go tellall "rclick=$solis;wait=.8;tree=$out/tell1.tree;press=Tell all 3;wait=.6;tree=$out/tell2.tree;shout=Where are you all?;tree=$out/tell3.tree;wait=2$(printf ';wait=1;rested%.0s' 1 2 3 4 5 6 7 8);watch=Solis/3;wait=1;tree=$out/tell4.tree"
go shout "call=studio/home;wait=.4;shout=Please push what is finished;press=Close;wait=.3;tree=$out/shout.tree"
go some "call=attic;wait=.4;press=At work, 4;wait=.2;shout=How far are you?"
# by what one works on, wherever it runs; and one message to everybody on it
go works "level=works;wait=.4;works;tree=$out/works.tree;press=harbour-works, ;wait=.4;tree=$out/works2.tree;press=Show 24 more;wait=.4;tree=$out/works3.tree;press=Only those at work;wait=.4;tree=$out/works4.tree"
go workhorn "level=works;call=work:harbour-works;wait=.4;tree=$out/workhorn.tree;shout=The harbour is closed today"
go joined "level=works;title=harbour-works/The harbour;wait=.3;works;title=The harbour/demo-co;wait=.3;note=one;works;tree=$out/joined.tree;apart=demo-co;wait=.3;note=apart;works"
# two of them at the same time (TwoZones.swift, Two.swift). Where the faces stand: with nobody open, and with one at the right; and in the usual window
size=1100x900 go two0 "tree=$out/two0.tree;watch=Harbor;wait=.8;tree=$out/two1.tree"; a=$!; size=760x820 go two2 "tree=$out/two2.tree;watch=Solis;wait=.8;tree=$out/two3.tree;press=Close;stand=small;watch=Petkeeper;wait=.5;stand=small;wait=1;tree=$out/two4.tree"; wait $a $!
at() { sed -nE "s/^Button \"$2.* at (-?[0-9]+),(-?[0-9]+) size ([0-9]+)x([0-9]+)$/\1 \2 \3/p" "$out/$1.tree" | head -1 | awk '{ print int($1 + $3 / 2) "," $2 + 37 }'; }
row() { sed -nE "s/^Button \"$2.* at (-?[0-9]+),(-?[0-9]+) size ([0-9]+)x([0-9]+)$/\1 \2 \3 \4/p" "$out/$1.tree" | head -1 | awk '{ print int($1 + $3 / 2) "," int($2 + $4 / 2) }'; }
# taken by the mouse at once, held first, let go somewhere else, and over a side where somebody is; one who is open comes over
size=1100x900 go drag "pull=$(at two0 'Solis, attic'),1070,300;wait=1;two;note=second;pull=$(at two1 'Homekeeper, garden'),30,500;wait=1;two;note=full;pull=$(at two0 'Petkeeper, studio'),600,700;wait=.6;two"
size=1100x900 go hang "hang=$(at two0 'Solis, attic'),1070,300;wait=.3;tree=$out/hang.tree;lines;letgo=1070,300;wait=1;two;note=away;press=Close;wait=.8;held=$(at two0 'Solis, attic'),860,700;wait=.6;two;lines;note=menu;hang=$(at two0 'Solis, attic'),$(at two0 'Solis, attic');wait=.3;lines;letgo=$(at two0 'Solis, attic');wait=.3;lines;two"
# two side by side at the right: by the button of the left one and back, and by letting go right beside the one that is open
size=1240x820 go pair "together=;watch=Solis;wait=.8;beside=Homekeeper;wait=1;press=Put both at the right;wait=.8;two;press=One at each side;wait=.8;two;together="
size=1240x820 go fills "together=;watch=Solis;wait=.8;beside=Homekeeper;wait=1;press=Homekeeper in full screen;wait=.8;two;press=Leave full screen;wait=.8;two"
size=1240x820 go drop "together=;watch=Homekeeper;wait=1;pull=$(at two0 'Solis, attic'),795,300;wait=1.2;two;together="
size=1100x900 go onto "watch=Harbor;wait=.8;pull=$(at two1 'Solis, attic'),1070,300;wait=1.2;two;faces;note=comes;pull=$(at two1 'Solis, attic'),30,300;wait=1;two;faces"
size=760x960 go tile "unfold=attic/library;wait=.6;tree=$out/tile.tree"; wait $!
size=760x960 go tiled "unfold=attic/library;wait=.6;pull=$(row tile 'Harbor, working'),20,300;wait=1;two;note=named;press=Close;wait=.8;pull=$(row tile 'attic . Translating'),740,300;wait=1.2;two;talk"
size=760x820 go sided "watch=Solis;wait=.6;stand=small;wait=1;faces;held=702,762,30,400;wait=1.2;two;faces"
# whoever is moved to the other side stays there, and the next one opens at the free one; then the last one gives way. Option-click, Command-Return, and what a second press does
size=1100x900 go stays "watch=Solis;wait=.6;hold=Solis/1/card;take=side;wait=.8;two;note=next;watch=Tide;wait=.8;two;note=third;watch=River;wait=.8;two;faces;note=same;watch=Solis;wait=.6;two;note=closed;press=Close River;wait=.8;two;note=after;watch=Tide;wait=.8;two;press=Close Solis;wait=.6;press=Close Tide;wait=.8;note=none;two;watch=River;wait=.8;two"
size=1100x900 go beside "watch=Harbor;wait=.8;oclick=$(at two1 'Homekeeper, garden');wait=1;two;note=keys;press=Close Homekeeper;wait=.8;key=cmd+k;wait=.6;type=tide;wait=.4;key=cmd+return;wait=1;two;note=again;hold=River;lines;key=esc;press=Make Tide small;wait=.8;hold=River;lines;take=beside;wait=.8;two;faces"
# half of the window for each where there is no room for a page: nothing of the page then. Too small for two: one of them goes, and comes back with the room
size=760x820 go half "watch=Solis;wait=.6;two;beside=Homekeeper;wait=.8;two;faces;tree=$out/half.tree;note=wide;size=1060x820;wait=1;two;note=slim;size=690x820;wait=1;two;faces;note=back;size=760x820;wait=1;two;press=Close Solis;wait=.8;note=one;two;tree=$out/half2.tree"
# each has its own words, scroll and way of reading; the keys go to the one with the cursor
size=1100x900 go each "watch=Solis/3;wait=.8;beside=Homekeeper;wait=.8;press=Screen;wait=.3;two;key=cmd+opt+left;wait=.4;two;type=Good morning;wait=.2;key=cmd+opt+right;wait=.4;type=Only today;wait=.2;two;wheel=930,600,3000;wait=.6;two;note=other;key=cmd+opt+left;wait=.3;key=cmd+shift+i;wait=.6;two;key=cmd+shift+i;wait=.5;key=return;wait=6;two;talk;tree=$out/each.tree;note=esc;key=cmd+opt+right;wait=.4;key=esc;wait=1;two;faces;key=esc;wait=1;two;faces"
size=1100x900 go drawn "watch=Solis;wait=.6;beside=Tide;wait=.8;tuck=left;wait=1.2;two;faces;note=left;tuck=right;wait=1.2;two;faces"
# a card taken by its head: out to its own edge, and across the window to the other side, alone and with a second one; a short way is no way
size=1100x900 go across "watch=Solis;wait=1;pull=840,120,200,125;wait=1;two;note=back;pull=100,120,760,125;wait=1;two;note=short;pull=840,120,700,122;wait=1;two;note=held;grab=840,120,400,125;wait=.3;tree=$out/across.tree;letgo=400,125;wait=1;two;note=out;pull=240,120,80,122;wait=1;two;faces"
# whoever one talks to a lot stands behind those at work by itself: three times in a day, not two, not two days ago, not who is pinned already; and is taken out of there by its menu
size=1000x900 go often "pin=Harbor;pins=bar;talks=Solis/4;talks=Tide/3;talks=River/2;talks=Beacon/5/2;talks=Harbor/6;wait=.5;oftens;tree=$out/often.tree;note=out;hold=Tide;take=unoften;wait=.4;oftens;note=pinned;pin=Solis;wait=.4;oftens"; size=1000x900 go oftmany "talks=Tide/3;many=attic;wait=.8;tree=$out/oftmany.tree"
# what was done on the way to an answer: folded in one line, then each step, then what it was asked and what came back
size=1000x900 go steps "watch=Solis/2;wait=1;tree=$out/steps0.tree;press=5 steps;wait=.4;tree=$out/steps1.tree;press=Ran for h in;wait=.4;tree=$out/steps2.tree"
# the way home, in the corner: from the foot of another page, and out of a card that fills the window; those at work are unfolded again
go goes "press=At work;wait=.4;tree=$out/goes0.tree;level=tasks;wait=.4;press=Home;wait=.6;lit;tree=$out/goes.tree"; size=1100x900 go gohome "watch=Solis;wait=.8;press=Full screen;wait=.8;two;note=home;key=cmd+shift+h;wait=1;two"
size=1100x900 go swaps "together=;watch=Solis;wait=.8;beside=Tide;wait=1;two;note=swap;pull=100,120,800,125;wait=1;two"
# the megaphone stands where the last one was
size=1100x900 go horned "watch=Solis;wait=.6;beside=Tide;wait=.8;two;call=attic;wait=.8;two;note=read;watch=River;wait=.8;two"
# from one start to the next: a home of its own, so that nobody else's is touched
keeps() { mkdir -p "$out/keeps"; CFFIXED_USER_HOME="$out/keeps" "$exe" --lang en --size 1100x900 --limit 60 --remembers --do "settled;wait=1;$2" > "$out/$1" 2>&1; }
{ keeps kept1 "watch=Solis;wait=.6;beside=Tide;wait=1;two;wait=1"; keeps kept2 "two;press=Close Tide;wait=1"; keeps kept3 "two;watch=River;wait=.8;two"; } &
# a computer that was there falls silent
go hush "hush=attic;wait=6;desk;tree=$out/hush.tree"
# an AI works the app, over a socket of its own
export OC_NEXT_DESK_SOCK="$out/ai.sock"; go ai "wait=9;tree=$out/ai.tree;desk"; unset OC_NEXT_DESK_SOCK
tell() { OC_NEXT_DESK_SOCK="$out/ai.sock" "$exe" tell "$@"; echo "rc=$?"; }
{ for _ in $(seq 50); do [ -S "$out/ai.sock" ] && break; sleep 0.1; done; sleep 2; ls -l "$out/ai.sock" > "$out/sock"
  tell list > "$out/list"; tell pin homekeeper > "$out/pin"; tell pin harbor > "$out/many"; tell pin nobody > "$out/none"; tell show lantern@attic > "$out/show"; tell level x > "$out/level"
  tell new --on garden --oracle homekeeper --with omp > "$out/new0"; tell new --on attic --oracle night-watch --with omx --first "Look after the harbour" > "$out/new"; tell new --on studio --oracle solis > "$out/new2"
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
# what lies over the page on the Mac lies over it on the iPad, too (a card for a new worktree was only here, and there a press did nothing)
sed -n '/^struct Root/,/coordinateSpace/p' Sources/OracleDesk/App.swift | grep -oE '^ +(if let [a-z] = desk\.[a-z]+ \{ )?[A-Z][A-Za-z]+\(desk: desk' | grep -oE '[A-Z][A-Za-z]+' | sort -u | while read -r v; do grep -q "$v(desk: desk" ios/Desk/App.swift || echo "missing $v"; done > "$out/roots"; [ -s "$out/roots" ] || echo same > "$out/roots"
check "the iPad has every layer that the Mac has" roots '^same$'
check "it counts computers and sessions" all '^DESK 38 sessions on 4 computers, needs 1 works 7 done 16 free 14'
check "at first every computer shows its teams, folded" first.tree 'Button "river , 7 session"' 'Button "Beacon, done, unread'
check "a click opens one of them" team.tree 'Button "Beacon, done, unread' 'Button "Pigment, free'
check "the list, Tasks and Canvas stand in the bar" packs 'PACKS computers, teams, sessions, works, tasks 2, canvas 1, rooms, voice, ranks . bar teams tasks canvas [+] [0-9] . page teams' && check "the nine dots bring all apps" packs 'page apps$' && check "with their number on top" packs.tree 'apps on your desk' && check "  and without the list of computers" packs.tree 'Button "Tasks' 'garden, '
check "a press on an icon opens its page" packs 'page works$' && check "a way to group the list that is put away makes room for one that is left" packs 'works away.* bar [a-z]* tasks canvas [+] [0-9] . ways computers teams sessions . page ' && check "one of them always stays" packs 'computers, teams away, sessions away, works away, tasks away 2, canvas 1, rooms, voice, ranks . bar computers canvas [+] [0-9] . ways computers .'
check "and one level further everybody is there" all.tree 'Button "Homekeeper, waiting for you'
check "with what it is about" all.tree 'Button "Harbor, working, Translating the oven'
check "a computer that does not answer says why" all 'barn lost: ssh: connect to host barn port 22'
check "folded, the computers alone are left" fold.tree 'Button "attic, 3 teams, 20 session"' 'Button "library'
check "and one of them unfolds by itself" fold.tree 'Button "studio ada, 2 session"' 'Button "library'
check "the switch brings all of them back" fold2.tree 'Button "Homekeeper, waiting for you'
check "a team tells on how many computers it runs" team1.tree 'Button "home on all 2 computers, 9 session"' && check "and at first shows those of the one it was opened under" team1.tree 'Button "Petkeeper, working, The cat.s collar"' 'Button "Atlas, ready'
check "a press shows all of them, and where each one is" team2.tree 'Button "Atlas, ready, .*, garden ada"' && check "with those from here" team2.tree 'Button "Petkeeper, working, .*, studio"'
check "or those of one computer" team3.tree 'Button "Atlas, ready' 'Button "Petkeeper, working, The cat.s collar'
check "one that runs on a single computer has nothing to choose" team4.tree 'Button "Beacon, done, unread' 'library on all' && check "nor has a page that shows everybody" team5.tree 'Button "Atlas, ready' 'home on all'
check "a new session begins with the computer it was asked for" find.tree 'Open on attic'
check "a folder Claude Code was never in is asked about, and not answered for the person" trust.tree 'Yes, go on'
check "after a yes it is there, at work on its first task" trust 'DESK 39 sessions .*works 8 .* FRESH'
check "and stands in that herdr session" trust 'library kim 12 open: .*Night Watch/works'
check "after a no nothing is left behind" no 'STEP choosing'
awk '/^NOTE after/{on=1} on' "$out/no" > "$out/no2"; check "not in the list either" no2 '^DESK 38 sessions'
awk '/^NOTE left/{on=1} on' "$out/esc" > "$out/esc2"; check "Esc is a no, too, and leaves no terminal behind" esc2 'STEP trust.*pane: "w90:p1"' 'w91:p1'
check "what runs it can be chosen where there is more than one" runs.tree 'What runs it' && check "  with what one has to know of it" runs.tree 'omx runs Codex, and lets only one run in a folder'
check "another agent asks whether it may trust the folder, under its own name" runs1.tree 'Codex was never in this folder'
check "what it asks next stands on the page, too" runs2.tree 'Codex asks something first' && check "  each choice is one line to press" runs2.tree 'Button "2, Trust all and continue' && check "  and answered there it comes up with its first task" runs 'DESK 39 sessions .*works 8 .* FRESH'
check "the next one says that it asks for nothing" plain.tree 'omp runs commands without asking first'
check "where only Claude Code is installed nothing is asked" plain1.tree 'Its first task' 'What runs it' && check "  and it is Claude Code that comes" plain 'omp is not there' && check "  on that computer" plain 'DESK 39 sessions .* FRESH'
check "a herdr session without anybody can be chosen" known 'spare ada 1 open: Homekeeper/works'
check "another computer keeps the oracle that was chosen" same.tree 'demo-co/solis-oracle' 'Find an oracle'
check "Cmd-N opens the page, Esc leaves it" keys '^DESK 38 sessions on 4 computers, needs 1 works 7 done 16 free 14$'
check "who works is told on top, and first whoever waits" work.tree 'Button "Homekeeper, garden, waiting for you'
check "and can be put away" work2.tree 'Button "At work' 'Button "Harbor, studio'
grep -cE 'Button "Mosaic.* size 1[0-9]{2}x1[0-9]{2}$' "$out/work.tree" | sed 's/^/times /' > "$out/once"; check "an oracle stands there once, however many of its places work" once '^times 1$' && check "and behind them who stopped last" work.tree 'Button "Petkeeper, studio, working' && check "  the last one first" work.tree 'Button "River, attic, ready'
# the large faces, from the left to the right
large() { sed -nE 's/^Button "([A-Za-z]+), .* size 1[0-9]{2}x1[0-9]{2}$/\1/p' "$out/$1.tree" | head -"${2:-8}" | tr '\n' ' '; }
{ echo "without: $(large work)"; echo "under: $(large under1)"; echo "begins: $(large under2 6)"; echo "goes: $(large under3 2)"; [ "$(large work)" = "$(large under1)" ] && echo same; } > "$out/underline"
check "opened under the pointer they stand as they do without it" underline '^same$' && check "  whoever waits first" underline '^under: Homekeeper ' && check "  then nobody changes places under it" underline '^begins: Homekeeper Petkeeper Solis Mosaic Harbor Tide $' && check "  and when it goes, the newest comes to the front" underline '^goes: Homekeeper Tide $'
computers() { sed -nE 's/^Button "([a-z]+), .*[0-9]+ session.*" at 24,.*/\1/p' "$out/$1.tree" | tr '\n' ' '; }
{ echo "without: $(large work)/ $(computers work)"; echo "once: $(large once)/ $(computers once)"; [ "$(large work)" = "$(large once)" ] && echo faces; } > "$out/atonce"
check "when all the others answer at once, the faces stand right under the pointer" atonce '^faces$' && check "  and the computers, most sessions first" atonce '^once: .*/ attic studio garden barn $'
check "whoever begins to work comes in at the front, behind those who wait" line '^LINE Homekeeper [a-z]+, Tide works, ' && awk '/^NOTE river/{on=1} on' "$out/line" > "$out/line2"; check "and pushes the others on" line2 '^LINE Homekeeper [a-z]+, River works, Tide '
awk '/^NOTE ended/{on=1} on' "$out/line" | head -2 > "$out/line3"; check "who has stopped stands there a moment longer" line3 '^LINE Homekeeper [a-z]+, River (done, unread|ready|done|free), Tide (done|free), '
awk '/^NOTE again/{on=1} on' "$out/line" | head -2 > "$out/line4"; check "who goes on soon has the place it had" line4 '^LINE Homekeeper [a-z]+, River (done, unread|ready|done|free), Tide works, '
awk '/^NOTE gone/{on=1} on' "$out/line" > "$out/line5"; check "and then they are gone" line5 '^LINE ' 'River|Tide'
cat "$out"/fold[1-9].tree | grep -oE 'Button "At work[^"]*" at [0-9]+,[0-9]+ size [0-9]+x[0-9]+' | sed 's/.*" //' | sort -u | wc -l | sed 's/^ */heights /' > "$out/heights"; check "on every page the line of those at work stands at the same height" heights '^heights 1$'
check "on the first page they are large" fold1.tree 'Button "Petkeeper, studio, working' && check "walking past the other ways to group the list they are one line" fold2.tree 'Button "At work, 7, 1 waiting for you"' 'Button "Petkeeper, studio, working' && check "  on Tasks, too" fold4.tree 'Button "At work, 7' 'Button "Petkeeper, studio, working' && check "  and round again they are large" fold7.tree 'Button "Petkeeper, studio, working'
check "unfolded by hand they stay so on that page" fold5.tree 'Button "Petkeeper, studio, working' && check "  on no other one" fold6.tree 'Button "At work, 7' 'Button "Petkeeper, studio, working' && check "  also when one comes back to it" fold8.tree 'Button "Petkeeper, studio, working' && check "put away on the first page, they stay so however the list is grouped" fold9.tree 'Button "At work, 7, 1 waiting for you"' 'Button "Petkeeper, studio, working'
check "nobody at work is hidden behind a number" room.tree 'Button "Harbor, ' 'more at work' && check "  they stand there all" room.tree 'Button "Mosaic, '
check "⌘K finds by a few letters" seek.tree 'Button "Tide, Sorting the birthday photos' 'Button "River, .*size [0-9]+x54' && check "Return opens it, one place of it" seek '^WATCH Tide@(studio|attic) open' ' ALL '
check "nobody of that name" seek2.tree 'Nobody is called that' && check "Esc puts it away" seek3.tree 'Button "Find an oracle"' 'TextField "zzz"'
check "by a part of a name" seek '^FOUND Petkeeper, Homekeeper [|] 2|^FOUND Homekeeper, Petkeeper [|] 2' && check "by a computer" seek '^FOUND (Solis|Homekeeper), .*Ember.* [|] 5' && check "by two words" seek '^FOUND Solis [|] 1' && check "a page, too" seek '^FOUND Tasks [|] 1' && check "a Thai name, without its marks" seekth '^FOUND แม่น้ำ'
check "and says how many" work.tree 'Button "Mosaic, studio, attic, working, 3 at work'
check "a click on one of its worktrees beside it reads there" named '^WATCH (Harbor|Mosaic)@studio open'
check "a pin stands over the page" pins.tree 'Button "Solis, .*(working|ready)' && check "in the order in which they came" pins 'PINS Homekeeper@garden Solis@'
awk '/^NOTE less/{on=1} on' "$out/pins" > "$out/pins2"; check "and goes again" pins2 'PINS Solis@' 'PINS Homekeeper'
check "all places of an oracle in one, and each message says where" every.tree 'Button "Only .* · attic"' && check "and the other computer" every.tree 'Button "Only move db · garden ada"'
grep -Eo 'StaticText "((Yesterday|Today) )?[0-9]{2}:[0-9]{2}" at [0-9]+,-?[0-9]+' "$out/every.tree" | sed -E 's/.*"(Today |Yesterday )?([0-9:]+)" at [0-9]+,(-?[0-9]+)/\3 \1 \2/' | sort -n | awk '{ t = ($2 == "Yesterday" ? "0" : "1") $NF; if ($2 == "Today") d = 1; if ($2 == "Yesterday") d = 0; k = d $NF; if (k < was) bad = 1; was = k; n++ } END { print (bad ? "mixed" : "in order") " " (n > 5) }' > "$out/order"
check "by the clock" order '^in order 1$'
check "what one writes there goes to all of them, and the field says so" every.tree 'TextArea "To all 3 places"' && check "  and it says how many have it" every2.tree '3 places have it'
check "a click on a place reads that one alone" every3.tree 'move the database|Move the database' 'Button "Only '
check "a face that is drawn to the upper edge opens as large as the window" brim '^STANDING full Petkeeper' && check "  let go under it, it stands there" brimless '^STANDING no one full . open  ' 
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
# (300 of words, and 17 of the tail that leads to the face)
high_() { sed -nE 's/^Button "Tide, made small[.] Open" at [0-9]+,[0-9]+ size ([0-9]+)x([0-9]+).*/\1 \2/p' "$out/$1" | awk '$1 > 90 {print ($2 > 95 ? "tall" : "flat"), ($1 <= 317 ? "fits" : "wide")}' > "$out/$1.high"; }
high_ sayshort.tree; high_ sayslong.tree; check "what a small one says in few words is one line" sayshort.tree.high '^flat fits$'; check "  and a long thing is not cut: its bubble grows, and stays beside the button for an idea" sayslong.tree.high '^tall fits$'
sed -nE 's/^Button "Tide, made small[.] Open" at ([0-9]+),([0-9]+) size ([0-9]+)x([0-9]+).*/\2 \4/p' "$out/sayslong.tree" | awk '$1 + $2 > 900 {n++} END {print (NR == 0 ? "nobody" : (n > 0 ? "cut" : "whole"))}' > "$out/sayslong.foot"; check "  low down it moves up into the window, and is not cut" sayslong.foot '^whole$'
check "three faces and no more: whoever was looked at longest ago goes" three '^FACES Harbor .* [|] Pigment .* [|] River [^|]*$' 'Tide'
check "made small, somebody is a round face at the side" faces.one '^FACES Solis right small 1.00$' && check "the mouse takes it to the other side" faces.left '^FACES Solis left small 0[.][0-9]+$'
high="$(sed -nE 's/^FACES Solis left small (0[.][0-9]+)$/\1/p' "$out/faces.left")"; row facesleft 'Solis, made small' > "$out/dropped"; check "  and it stands at the height where it was let go" dropped '^[0-9]+,(29[89]|30[012])$'
check "pushed over the edge half of it is left, and there may be more of them" faces.two "^FACES Solis left away ${high:-nowhere} [|] Tide right small 1.00$" && check "each a button" faces.tree 'Button "Solis, put away at the edge' && check "the other one, too" faces.tree 'Button "Tide, made small'
check "whoever comes next leaves them where they are" faces.third "^FACES Solis left away ${high:-nowhere} [|] Tide right small 1.00 OPEN Harbor$" && check "and becomes the third" faces.three '^FACES Harbor right small 1.00 [|] Solis left away .* [|] Tide right small 1.00$'
check "a click opens it" faces.open 'OPEN Solis$' 'FACES .*Solis .*OPEN' && check "closed, it is gone, and the others stay" faces.shut '^FACES Harbor right small 1.00 [|] Tide right small 1.00$'
for p in one two out again before own; do part tucked $p; done
check "drawn away, its face waits in the middle of the edge" tucked.one '^FACES Tide right away 0.50$' && check "and so does the next one" tucked.two '^FACES Harbor right away 0.50 [|] Tide right away 0.50$' 'STAGE'
check "a short pull brings back the last one" tucked.out '^FACES Tide right away 0.50 OPEN Harbor$' && check "which goes there again" tucked.again '^FACES Harbor right away 0.50 [|] Tide right away 0.50$'
check "the one before stands above it" tucked.before 'OPEN Tide$' && check "and who has a place of its own goes back there" tucked.own '^FACES Harbor right away 0.50 [|] Tide left away 0[.][23]'
for p in second full; do part drag $p; done; for p in away menu; do part hang $p; done; part onto comes; part tiled named; for p in next third same closed after none; do part stays $p; done; for p in keys again; do part beside $p; done
for p in wide slim back one; do part half $p; done; for p in other esc; do part each $p; done; part drawn left; part horned read
check "pressed and drawn to the right, a face at work opens there" drag '^TWO right Solis@attic. last chat PAGE 0..752 foot NEXT right$' && check "another one, taken to the left, stands beside it" drag.second '^TWO left Homekeeper@.* last chat . right Solis@attic chat PAGE 348..752 foot'
check "let go in the middle nothing has happened" drag.full '^TWO left Homekeeper@.* . right Solis@' && check "held first it is the same, and its menu is gone" hang '^MENU closed$' && check "  and it opens" hang '^TWO right Solis@attic. last chat'
check "one card fills the window" fills '^TWO left Homekeeper[^|]* PAGE none' && check "  small again, the other one is there still" fills '^TWO left Homekeeper.* right Solis.* PAGE 348..892 foot'
check "side by side: the page has all the rest at the left" pair '^TWO left Homekeeper.* right Solis.* PAGE 0..544 foot' && check "  and back, one at each side" pair '^TWO left Homekeeper.* right Solis.* PAGE 348..892 foot' && check "let go right beside the one that is open, they stand together" drop '^TWO left Solis.* right Homekeeper.* PAGE 0..544 foot'
check "held and let go elsewhere: nobody is open" hang.away '^TWO  PAGE 0..1100 foot' && check "  and no menu" hang.away '^MENU closed$'; check "held and let go where it stands, the satellites stay" hang.menu '^RING Solis@attic . 3 places .* stays$' '(MENU|RING) closed|TWO [lr]'
check "taken onto a side where somebody is: that one goes to its edge" onto '^TWO right Solis@attic. last chat PAGE 0..752' && check "  as a face in the middle of it" onto '^FACES Harbor right away 0.50 OPEN Solis$' && check "who is open already comes over to the other side" onto.comes '^TWO left Solis@attic. last chat PAGE 348..1100 .*NEXT left$'
check "so does a tile" tiled '^TWO left Harbor@attic. last chat PAGE 348..760' && check "and one of the places by its own name, alone" tiled.named '^TWO right (Harbor|Mosaic)@' && check "  that one" tiled.named '^WATCH (Harbor|Mosaic)@' ' ALL '
check "a face at a side is held first, and opens at the other one" sided '^TWO left Solis@attic. last chat PAGE 348..760'
check "whoever was moved to the other side stands there" stays '^TWO left Solis@attic.* last chat PAGE 348..1100 .*NEXT left$' && check "and stays, the next one opens at the free side" stays.next '^TWO left Solis@attic chat . right Tide@.* last chat PAGE 348..752 foot'
check "a third one takes the place of the last" stays.third '^TWO left Solis@attic chat . right River@.* last chat' 'Tide'; check "one who is open is not opened twice: the cursor goes there" stays.same '^TWO left Solis@attic[*] chat . right River@attic last chat'
check "one of them is closed, the other stays" stays.closed '^TWO left Solis@attic[*] last chat PAGE 348..1100 foot NEXT left$' && check "and the next one stands beside it again" stays.after '^TWO left Solis@attic chat . right Tide@.* last chat PAGE 348..752' && check "after the last one it opens where that one stood" stays.none '^TWO right River@' 'TWO left'
check "Option and a click: beside" beside '^TWO left Homekeeper@.* last chat . right Harbor@.* chat PAGE 348..752' && check "Command and Return in the finder, too" beside.keys '^TWO left Tide@.* last chat . right Harbor@'
check "with room for one more its menu has a line for that" beside.again '^MENU River@attic . 2 places . Chat, Open beside, ' && check "  which does it" beside.again '^TWO left River@.* last chat . right Harbor@' && check "  and whoever was made small is a face there" beside.again '^FACES Tide left small 1.00 OPEN River, Harbor$'
check "without room for a page both have half of the window" half '^TWO left Homekeeper@.* last chat . right Solis@attic chat PAGE none NEXT right$'
sed -nE 's/^Group "Looking at (Solis|Homekeeper)" at (-?[0-9]+),[0-9]+ size ([0-9]+)x[0-9]+$/\2 \3/p' "$out/half.tree" | sort -n | tr '\n' ' ' > "$out/halves"; check "  the same for each, with a small gap" halves '^8 368 384 368 $'
check "  and nothing stands at the foot of a page that is not there" half.tree 'Looking at Solis' 'Button "(Write an idea down|Shows Teams)' && check "with one gone the page is back" half2.tree 'Button "Write an idea down"' && check "  beside the other" half.one '^TWO left Homekeeper@.* last chat PAGE 348..760 foot'
check "in a wider window the page stands between them" half.wide '^TWO left .* PAGE 348..712 foot'; check "too small for two, the first one waits as a face" half.slim '^TWO left Homekeeper@.* last chat PAGE 0..690 NEXT' && check "  at its side" half.slim '^FACES Solis right small 1.00 OPEN Homekeeper$' && check "  and with the room it is back" half.back '^TWO left Homekeeper@.* last chat . right Solis@attic chat PAGE none'
check "each is read in its own way" each '^TWO left Homekeeper@garden ada[*]? last screen . right Solis@.* chat ' && check "the keys take the cursor to the other one" each '^TWO left Homekeeper@garden ada[*] last screen . right Solis@studio chat'
check "each has its own words" each '^TWO left Homekeeper@.* “Good morning” . right Solis@studio[*] chat “Only today”' && check "  and its own place in what was said" each '“Good morning” . right Solis@studio[*] chat “Only today” up' && check "the keys for its terminal are meant for the one with the cursor" each.other '^TWO left Homekeeper@garden ada[*] last chat “Good morning” . right Solis@studio chat “Only today” up'
check "Esc makes the one with the cursor small" each.esc '^TWO left Homekeeper@garden ada[*] last chat .*PAGE 348..1100' && check "  and then the other" each.esc '^FACES Homekeeper left small 1.00 . Solis right small 1.00$'
check "drawn to its own edge one of them is a face there, and the other stays" drawn '^TWO right Solis@attic.* PAGE 0..752 foot' && check "  in the middle of the edge" drawn '^FACES Tide left away 0.50 OPEN Solis$' && check "the other one goes to the right" drawn.left '^FACES Solis right away 0.50 . Tide left away 0.50$'
for p in out pinned; do part often $p; done
check "whoever one talks to a lot is known" often '^OFTEN Solis, Tide$' && check "  and says why" often.tree 'Button "Tide, .*3rd of those you talk to, 3 mess' 'Button "(River|Beacon), .*of those you talk to' && check "  the pinned one is ranked, too" often.tree 'Button "Harbor, .*1st of those you talk to, 6 messages' && check "  its menu takes it out" often.out '^OFTEN Solis$' && check "  pinned by hand it stands there once" often.pinned '^OFTEN $' && check "who shall sleep: it has no tick, and says why" oftmany.tree 'of those you talk to'
check "an answer says in one line how many steps it took" steps0.tree 'Button "5 steps"' 'Ran pg_dump' && check "  unfolded they stand there" steps1.tree 'Button "Ran pg_dump' 'StaticText "Result"' && check "  and each says what came back" steps2.tree 'garden 1251'
part gohome home
/usr/bin/grep '^BEHIND' "$out/sought" | cut -d, -f1,2 | tr '\n' ';' > "$out/sought.way"; check "whom one looked for and opened stands first behind those at work, the last one first" sought.way '^BEHIND River, Pigment;BEHIND Ember, River;BEHIND Tide, Ember;' && check "  but not who is at work: that one stands there already" sought.way ';BEHIND Tide, Ember;$'
check "Home leads to the first page" goes '^LIT .* first$' && check "  with those at work unfolded, though they were folded" goes.tree 'Button "Petkeeper, studio, working' && check "  (they were)" goes0.tree 'Button "At work, 7' 'Button "Petkeeper, studio, working' && check "  and brings the page back from under a full screen" gohome.home '^TWO right Solis.* PAGE 0..752'
for p in back short held out; do part across $p; done; part swaps swap
check "a card taken across the window stands at the other side" across '^TWO left Solis@attic.* last chat PAGE 348..1100' && check "  and comes back the same way" across.back '^TWO right Solis@attic.* PAGE 0..752 foot' && check "  a short way and it stays" across.short '^TWO right Solis@attic' && check "  past the middle it is over there already" across.held '^TWO left Solis@attic'
check "a card is torn open, over the page" tear '^TEAR 0.1.* PAGE there'; [ "$(/usr/bin/grep '^SNAPPED' "$out/tear" | tr '\n' ' ')" = "SNAPPED open SNAPPED open SNAPPED back SNAPPED open SNAPPED back SNAPPED back SNAPPED open SNAPPED back " ] && echo "ok    a short quick pull is enough, and a long one; a short slow one goes back" || { echo "FAIL  torn: $(/usr/bin/grep '^SNAPPED' "$out/tear" | tr '\n' ' ')"; n=$((n + 1)); }
check "the app says how many may well sleep" smart1.tree 'Button "[0-9]+ may well sleep. See who"' && check "  they have a tick; whoever works, waits or talks a lot has none" smart '^SMART now: \+[^|-]*\| look: .* \| awake: .*-Homekeeper' '\+(Homekeeper|Petkeeper|Tide|Mosaic)' && check "  with the hour of their last words" smart2.tree '[0-9][0-9]:[0-9][0-9] · [0-9]+ (h|min|d)' && check "  put away it stays away" smart3.tree 'Button "attic' 'may well sleep'
check "a worktree is made out of the satellites" sprout '^SPROUT wt/fix-the-solar-chart-solis-' && check "  it hears what it is about, and one is in its chat" sprout 'SENT .*fix the solar chart' && check "  " sprout '^TWO .*Solis@' && check "  the card says that the chat it has goes on" sprout.tree 'New worktree of Solis'
check "the endless canvas gets small, and says how small" board '^BOARD 0.45' && check "  near its width it snaps there" board '^BOARD 1.00 at 0,' && check "  a press brings it back" board.tree 'Button "45 percent. Back to the width'
check "what one at work looks at stands under its line" looksstays.tree 'Image "The picture it looks at"' && check "  and is gone when it does something else" looksgoes.tree 'Running bun run forecast --again' 'The picture it looks at' && check "  and does not come where power is saved" lookson.tree 'Reading sketch.png' 'The picture it looks at'
check "a step that made a picture shows it" shotsoff.tree 'Button "Look at two.png"' && check "  saving power or data it asks first" shotson.tree 'Button "Show the picture' 'Look at two.png' && check "  one that looked at a picture has it small in its line" shotsoff.tree 'Button "Look at sketch.png" at [0-9]+,[0-9]+ size 38x26' && check "  and not where power is saved" shotson.tree 'Button "Read sketch.png"' 'Look at sketch.png'
check "a message to many goes in waves, and says so before" waves0.tree 'Goes to 5 at a time' && check "  five have it, the others wait" waves '^WAVES 5 there, 1[0-9] wait' && check "  with the way to stop and to hurry" waves1.tree 'Button "Send the rest at once"' && check "  the card may be closed, the page says how far it is" waves2.tree 'Telling attic: 5 of' && check "  stopped, nobody else gets it" waves '^SENT 5$' && check "  and the line is gone" waves3.tree 'Button "attic' 'Telling attic'
check "the rest at once, when one says so" hurry '^SENT (1[0-9]|20)$'
for p in moved back undone; do part bypin $p; done
check "a face let go among the pins stands there" bypin '^PINNED Homekeeper, Solis, Tide, River$' && check "  a pin can be put before another one" bypin.moved '^PINNED Tide, Homekeeper, Solis, River$' && check "  let go in the middle of the page nothing has happened" bypin.back '^PINNED Tide, Homekeeper, Solis, River$'
check "  behind the last one it is the last, and can be taken back" bypin.undone '^PINNED Tide, Homekeeper, Solis, River$' && check "without pins a line for them comes up" nopin '^PINNED Solis$'
check "one who sleeps is asked without waking it" recall '^RECALL [1-9]' && check "  what was said stands in the place of the chat" recall.tree 'nobody woke, no tokens' && check "  the words stay in the field, and both ways are there" recall1.tree 'Button "Search, let it sleep"' && check "    and the one that wakes" recall1.tree 'Button "Wake"'
for p in there; do part minds $p; done
check "over the field stands with which model somebody thinks, and how hard" minds '^MIND Opus 5.6 medium$' && check "  small, and it can be pressed" minds.tree 'MenuButton "Model Opus 5.6, effort medium"' && check "  another one for this one alone" minds '^THOUGHT Sonnet 5.6 high [|] $' && check "  stands there at once" minds1.tree 'Model Sonnet 5.6, effort high' && check "  and still when one comes back" minds.there '^MIND Sonnet 5.6 high$'
check "those behind who works stand in the order of their rank, a pinned one, too" ranks '^BEHIND Ember, Pigment, River, Tide' && check "  and the row goes on with whom one talked to last" ranks "^BEHIND ([A-Z][a-z]+, ){8}"
check "what is through in a mission is folded away" folded.tree 'Button "2 milestones done"' 'Button "(Read 90 days|A reading every)' && check "  and one line for the steps" folded.tree 'Button "1 step done"'
check "a step of a mission tells what was done" detail.tree 'Two are missing, the power was out' && check "  with a page to hold it against" detail.tree 'Button "Open commit 4f1c2a9 at github.com"' && check "  and what a check said" detail.tree '88 days ok, 2 missing' && check "  its smaller steps stand in it" detail.tree 'Pair them day by day, at it' && check "  and whether it goes on without the person" detail.tree 'goes on while you are away' 'Give the numbers to Homekeeper, still to come, goes on'
check "what is said to be done without a word of proof says so" detail2.tree 'No details and no proof yet' && check "  and can be asked for it" detail 'SENT .*tell more of .A reading every 5 minutes'
wait "$clock"; for p in other again; do part mislaid $p; done
check "a step that is through has the time at which the app saw it" clock/s2.tree 'Forecast the sun, was through, the app saw it' && check "  and what the oracle tells of others" clock/s2.tree 'commit 11aa22b, proof' 'commit 11aa22b, proof, the app'
check "how long somebody is at it, by both clocks" clock/s3.tree 'own clock: at it for 1 min' 'STAGE' && check "  far apart it says so" clock/s3.tree 'These two are [45][0-9] minutes apart' && check "  and that it is late" clock/s3.tree 'was due [0-9]+:[0-9]+' && check "  with what was said in the chat then" clock/s3.tree 'In the chat at that time'
check "a new mission in the same file: the one before is kept" clock/s4.tree 'Mission 1 of 2' && check "  as it was" clock/s4.tree 'Run the house on the sun' 'Ask for an update' && check "a new one begins at the press, without Return" clock/log 'SENT .*.mission. This one is through[.] Please start a new one in .*solis-oracle[.]json now.*Choose what comes next yourself' && check "  once, and the field stays empty" clock/log '^SENT 1$' && check "  (the field)" clock/log '^FIELD ""'
check "the face that was put away last is known" mislaid '^LAST Solis$' && check "  until somebody is opened" mislaid.other '^LAST nobody$' && check "a rank stands at the edge, too" mislaid.tree '1st of those you talk to' && check "a closed card says how to have it back" mislaid2.tree 'Button "Open again"' && check "  and it comes back at its side" mislaid.again '^TWO right Harbor'
check "a token that is used up says so in the chat, by its name" spent.tree 'The token red is used up' && check "  with what is left of the others" spent.tree 'blue, 99 % left' && check "  the best one is chosen" spent.tree 'Button "Go on with blue"' && check "  and it tells who else is on it" spent.tree 'others on red'
check "which token it is on stands beside its model" anewcard.tree 'Button "On the token [a-z]+' && check "  and after the change the new one" spent2.tree 'Button "On the token blue, 99 % of the week is left'
check "one press, and it says what goes on" spent1.tree 'Going on with blue' && check "  it is up again and hears that it shall go on" spent 'SENT .*You are on the token blue now' && check "  and the page says so" spent2.tree 'is on blue now, and goes on'
check "by hand, somebody at work: what stops is told" anewcard.tree 'What runs in the background stops' && check "  and only started again it keeps its token" anew 'SENT .*You were just started again'
check "who shall sleep, of all computers" picks0.tree 'Let 25 sleep' && check "  of one alone: only who is shown goes" picks1.tree 'Let 4 sleep' 'Tide, 3 h' && check "  with the herdr sessions there" picks1.tree 'home, 3' && check "  and all of them again" picks2.tree 'Let 25 sleep'
check "on the board its oracle can be called" calls.tree 'Button "Open Solis.s chat . attic"' && check "  into its own chat" calls '^WATCH Solis@attic open'
check "what an oracle is after stands on its card" mission.tree '2 of 4 milestones' && check "  with the steps of the milestone it is at" mission.tree 'Hold it against the clouds, at it, 41 of 90' && check "  its question is answered with a press, in its chat" mission 'SENT .*\[mission\] On .Clouds tomorrow. Wash on Friday\?. I take: Yes, Friday' && check "  once" mission2.tree 'You said: Yes, Friday' 'Button "No, tomorrow"' && check "who has none can be asked for one" mission3.tree 'has not written down a mission' && check "  and is told where and how" mission 'SENT .*missions/tide-oracle.json.*milestones'
check "one field under two, and what is written there goes to each" both 'SENT .*→ Petkeeper \+ Solis\] Good night' && check "  it says who hears it" both.tree 'To both: Petkeeper and Solis'
check "who has only letters can be asked for a picture" face 'SENT .*/oracle-avatar' && check "  once" face.tree 'Asked for a picture' && check "words that are passed on stand in the field there, not sent" face '^PASSED to Homekeeper: Good night' 'SENT .*Good night'
check "out over its own edge it is put away, as ever" across.out '^FACES Solis left away 0.50$' && check "of two each goes to the side of the other" swaps.swap '^TWO left Solis@.* right Tide@.*'
check "the megaphone takes the place of the last one" horned '^TWO left MEGAPHONE attic[*] . right Solis@attic chat PAGE 348..752' && check "and gives it to whoever comes next" horned.read '^TWO left River@.* last chat . right Solis@attic chat'
check "both are there again after a start" kept2 '^TWO left Tide@.* chat . right Solis@attic.* PAGE 348..752 foot' && check "and one that was closed is not" kept3 '^TWO  PAGE ' 'Tide'
check "over the cross a face is gone" crossed.gone '^FACES $'
check "the pins can stand at the sides" pinned '^FACES Homekeeper right away 0.02 pin [|] Solis right away 0.12 pin$' 'STAGE' && check "and not in the bar" pinned.tree 'Button "Pins back into the bar"' 'Button "Solis, attic, (working|finished|free)"'
check "a pin goes with its face" pinned.off '^FACES Solis right away 0.12 pin$' && check "and is no pin any more" pinned.off 'PINS Solis@' 'PINS Homekeeper' && check "and it can be had back, where it was" pinned.back '^FACES Homekeeper right away 0.02 pin [|] Solis'
check "and all of them go back into the bar" pinned.bar '^FACES $' && check "which is there again" pinned2.tree 'Button "Pins to the sides"'
check "an address shows whose it is" address '^WATCH River@attic open 2 messages'; part address nobody; check "and one of nobody changes nothing" address.nobody '^WATCH River@attic open 2 messages'
check "a click on somebody brings them to the corner" look '^WATCH Solis@attic open 2 messages'
check "somebody in several places comes up with its main chat alone" look '^WATCH Solis@attic open' ' ALL ' && check "  and all of them are behind the megaphone" look.tree 'Button "All 3 places, by time"'
check "but one that was pressed by its name comes alone" named '^WATCH (Harbor|Mosaic)@studio open' ' ALL '
grep 'put away at the edge' "$out/lowest.tree" | sed -E 's/Button "([A-Za-z]+), .* at -?[0-9]+,([0-9]+).*/\2 \1/' | sort -n | awk '{ last = $2 } END { print last }' > "$out/lowestline"; check "whoever was put away last stands under the others" lowestline '^Solis$'
check "a card shows what stands in its issue, and what was said under it" issue.tree 'The meter was away' && check "  with the comments" issue.tree '1 comment'
grep -E ', Dock"' "$out/dock1.tree" | sed -E 's/Button "([A-Za-z]+), .* at ([0-9]+),.*/\2 \1/' | sort -n | awk '{ printf "%s ", $2 }' > "$out/dockline"; check "the four one talks to most stand in a Dock at the foot, in their order" dockline '^River Tide Homekeeper Pigment $' && check "  not on the first page" dock0.tree 'At work' ', Dock"' && check "  the pins stay over the page" dock1.tree 'Button "Solis, attic, working[",]' && check "  a press opens one, and the Dock makes way for the card" dock2.tree 'Looking at Tide|TextArea' ', Dock"' && check "  closed, it is there again" dock3.tree 'Button "River, .*Dock"'
grep -E 'Button "Solis, (working|ready|done)[^"]*" at [0-9]+,[0-9]+ size' "$out/kids.tree" | sed -nE 's/.*Button "Solis, ([^"]*)" at ([0-9]+),([0-9]+) size ([0-9]+)x([0-9]+).*/\2 \3 \5 \1/p' | awk '$3 < 70 { if ($0 ~ /forecast/) { x = $1; y = $2; h = $3 } if ($0 ~ /mend the pump/) { kx = $1; ky = $2 } } END { print (x && kx > x && kx < x + 40 && ky >= y + h && ky < y + h + 12 ? "under" : "elsewhere"), x, y, kx, ky }' > "$out/kid"
check "what an oracle does in a worktree stands under it, as in herdr" kid '^under'
check "a short pull on the Dock, and it comes back up" docklow '^DOCK up' && check "  a longer one takes it down, out of the way" docklow '^DOCK low' && check "  an arrow is left of it" low1.tree 'Button "Bring the Dock back"' ', Dock"' && check "  it stays down on the next page" low2.tree 'Button "Bring the Dock back"' ', Dock"' && check "  a press brings it back" low3.tree 'Button "River, .*Dock"' 'Bring the Dock back'
awk '/Button "Listen"/ { if (match($0, /at [0-9]+,[0-9]+/)) { split(substr($0, RSTART + 3, RLENGTH - 3), p, ","); l = p[2] } } /Button "River, .*Dock"/ { if (match($0, /at [0-9]+,[0-9]+/)) { split(substr($0, RSTART + 3, RLENGTH - 3), p, ","); d = p[2] } } END { print "LISTEN " l " DOCK " d, (l && d && l + 60 < d ? "clear" : "covered") }' "$out/low3.tree" > "$out/listen"; check "with pins over the page the button of Voice does not lie under the Dock" listen 'clear$'
check "and they stand by the clock" every '^EVERY [0-9]+ messages of 3 of 3 places, by the clock, .*unread 0, silent 0'
check "a place that does not answer is told, and the others stay" silent.tree 'cannot be read at the moment' && check "also what was read there before" silent '^EVERY [0-9]+ messages of 3 of 3 places, by the clock, .*unread 0, silent [1-9]'
check "with every place they are in, and the way to Oracle One" look.tree 'Button "garden ada . move db, done, unread'; check "with all the rest of the chat" look.tree 'Button "Open its chat in Oracle One'
awk '/^NOTE again/{on=1} on' "$out/look" > "$out/look2"; check "a second click makes the card small" look2 '^WATCH Solis@attic small'
check "and it can be put away at the edge" look2 '^WATCH Solis@attic away' && check "from where it comes back" away.tree 'Button "Solis, put away at the edge'
check "it scrolls up to the first word" scroll.tree 'StaticText "The start of this chat"' && check "from the newest, where it begins" scroll 'atBottom true holdsEnd true'
awk '/^NOTE up/{on=1} on' "$out/scroll" > "$out/scroll2"; check "and stays there" scroll2 'SCROLL offset 0 .*atBottom false'
check "words written there arrive, and the answer comes" write 'last: Got it\. I am at this computer'
check "a click on an answer answers its question" choose 'last: .*done as you chose' ' ASKS ' && check "and it is the one that was clicked" choose.tree 'done as you chose[.] [(]Everything[)]' && check "and it works on" choose 'needs 0 works 8'
check "while it asks, words do not go astray" early 'PROBLEM It is asking you something\. .* ASKS Only today'
check "a question is there to be read" asks "^WATCH Homekeeper@garden ada open .*ASKS Only today's changes / Everything"
check "a right click brings their menu, with all their places" moons.tree 'Button "attic . Sun forecast for tomorrow, working' && check "and what one can do" moons.tree 'Button "Pin"' 'Button "Pin to'
awk '/^NOTE beside/{on=1} on' "$out/moons" > "$out/moons2"; check "a click beside them closes it" moons2 '^WATCH nobody' ' MENU'
check "somebody who is in one place has the same menu, without places" single '^WATCH nobody.* MENU' && check "  and only what one can do" single.tree 'Button "Screen"' 'places"'; check "and is pinned there" single 'PINS Homekeeper@garden'
check "a click on one of them goes there" moons2 '^WATCH Solis@garden ada open'
check "so does the held button, let go over it" carry '^WATCH Solis@garden ada open'
check "a computer that is held takes one message for everybody on it" horn.tree 'Group "Megaphone to attic"'; check "and says to how many it goes" horn.tree 'Button "Send to 20"'
check "the line of a computer says how many of it are free" moon1.tree 'Button "Let the free ones sleep \(16, about 6 GB\), attic"'; check "a press shows them ticked, and nothing sleeps yet" moon2.tree 'Button "Let [0-9]+ sleep"' 'asleep"'
check "of an oracle in several places the moon of its card says which one" moon3.tree 'Button "Let attic sleep"'
check "what it can be told to do stands there after a slash" horn2.tree 'Button "/release-notes, ' 'Button "/weather'
check "a command is asked about once more" horn3.tree 'runs at once in 20 terminals' 'have it'
check "and then all of them have it" horn4.tree '20 of 20 have it · /review'
check "somebody in several places can be told something in all of them" tell1.tree 'Button "Tell all 3"' && check "each place is there" tell2.tree 'Group "Megaphone to Solis"' && check "by its computer" tell2.tree 'Button "Solis, garden ada, done, unread' && check "all of them are meant" tell2.tree 'Button "Send to 3"'
check "and all of them have it" tellall '^HORN Solis  to 3 of 3: .*there' 'failed' && check "that is a talk with it" tellall '^RESTED (.*, )?Solis, '
check "words go to one team alone" shout '^HORN home on studio  to 6 of 6: .*there' 'failed'; check "and it can be closed" shout.tree 'Button "attic, ' 'Megaphone'
check "or only to those at work" some '^HORN attic  to 4 of 20: .*there'
check "a work is one row, on all its computers and accounts" works '^WORK harbour-works 6 on .*studio.* as ada,kim: '; check "and says so on the page" works.tree 'Button "harbour-works, .*attic.*, 6 session' 'Button "attic, '
check "whoever is at work stands under a work at once, and where" works.tree 'Button "Petkeeper, working, .*, studio"' 'Button "Tide, done, unread, [^,"]*, [a-z]*"'
check "a button brings the others" works.tree 'Button "Show 24 more, demo-co"' && check "all of them" works3.tree 'Button "Only those at work, demo-co"' 'Button "Show 24' && check "and puts them away" works4.tree 'Button "Show 24 more, demo-co"' 'Button "Only those'
check "a click shows who is on it" works2.tree 'Button "Tide, done, unread'; check "apart by computer and team" works2.tree 'Button "garden ada home, 1 session"'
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
check "  with the agent that it names" new 'night-watch-oracle on attic, with omx' && check "  one that is not installed there is not taken for another" new0 'omp is not on garden: with what then[?].*claude'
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
  scripts/ios.sh tap desk "$1" "wait=3;hold=Solis, attic;wait=1;tap=garden ada · move db;wait=1;has=It is moved;tap=Message Solis;wait=.6;type=Thank you;tap=Send;wait=4;has=Got it;tap=Homekeeper, garden;wait=3;has=Only today;tap=2, Everything;wait=6;has=as you chose;has=Waits for your answer;tap=Oracle One;app=one;wait=1;tap=Oracle Desk;app=desk;wait=2;tap=Teams;wait=1;hold=attic, 2 teams;wait=3;has=Megaphone to;drag=700,200,960,205;wait=1;has=Megaphone to" --server "http://127.0.0.1:$port/?pair=stage" > "$out/hand" 2>&1
  # (the test has ended it, and Oracle One opens it without an address: it has to know this Mac by itself, as after a pairing)
  SIMCTL_CHILD_OC_NEXT_PAIR="http://127.0.0.1:$port/?pair=stage" scripts/ios.sh run desk "$1" > /dev/null 2>&1; sleep 3
  # the other way: a chat's menu leads here, with that oracle, and so does the button over the list
  scripts/ios.sh tap one "$1" "wait=3;tap=River;wait=1.5;tap=More;wait=.8;tap=Show in Oracle Desk;wait=2.5;app=desk;wait=1;has=Looking at River;tap=Open its chat in Oracle One;wait=2;app=one;wait=1;tap=Oracle Desk;wait=2;app=desk" --lang en --server "http://127.0.0.1:$port/?pair=stage" > "$out/over" 2>&1; kill $mac 2> /dev/null
  check "a chat in Oracle One leads here, with its oracle" over '^HAS Looking at River: yes'
  check "and the arrow leads back" over '^one is in front' && check "from where a button over the list comes here again" over '^tap Oracle Desk'
  check "the iPad has every session, through the Mac" pad '^DESK 9 sessions on 4 computers'
  check "and opens one there" pad '^DESK 10 sessions .* FRESH'
  check "and pins one" pad 'PINS Homekeeper@garden'
  check "held with a finger the menu comes, and a tap on one of the places reads that one" hand '^HAS It is moved: yes'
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
