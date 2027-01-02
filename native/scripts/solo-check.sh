#!/bin/bash
# Proves the app of one oracle (Sources/OracleKit/Solo.swift, OracleDesk/SoloRoot.swift, scripts/solo.sh) on made-up computers: the real program, no network, nobody's window.
#   EXE=.build-release/release/OracleDesk scripts/solo-check.sh      all cases at once, under a minute; ends with the number of failures. APP=no leaves out the bundle
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-release/release/OracleDesk}"; out="$(mktemp -d)"; n=0; good=0
# go NAME WHOSE STEPS [ARGUMENTS]; WHOSE - is Oracle Desk itself
go() { local name="$1" who="$2" steps="$3"; shift 3; [ "$who" = - ] || set -- --solo "$who" "$@"; mkdir -p "$out/$name.data"
  OC_NEXT_DATA="$out/$name.data" OC_NEXT_ONE_SOCK="$out/$name.one" OC_NEXT_DESK_SOCK="$out/$name.sock" "$exe" --lang en --size 900x820 --limit 50 "$@" --do "settled;wait=1.5;$steps" > "$out/$name" 2>&1 & }
# check WHAT FILE PATTERN [not]
check() { local is=no; n=$((n + 1)); [ ! -s "$out/$2" ] || { grep -qE -- "$3" "$out/$2" && is=yes || is=none; }   # (a file that is not there proves nothing, neither way)
  if [ "$is" = "$([ "${4:-}" = not ] && echo none || echo yes)" ]; then good=$((good + 1)); echo "ok    $1"; else echo "FAIL  $1   ($2: $3)"; fi; }
go own demo-co/solis-oracle "two;faces;tree=$out/own.tree;menus"
go bare SOLIS-oracle "two"
go stays demo-co/solis-oracle "key=esc;wait=.6;two;watch=Solis/2;wait=.6;two;hold=Solis;wait=.4;tree=$out/hold.tree"
go keys demo-co/solis-oracle "key=cmd+1;wait=.5;two;key=cmd+2;wait=.5;two;key=cmd+3;wait=.5;two"
go other demo-co/solis-oracle "watch=River;wait=.6;two;faces"
go says demo-co/solis-oracle "reply=how is the sun;wait=1.5;sent;two"
go every demo-co/solis-oracle "call=oracle:Solis;wait=.8;tree=$out/every.tree;press=Close;wait=.8;two"
go home demo-co/solis-oracle "where;ownhome;wait=1;where;tree=$out/home1.tree;shot=$out/home1.png;ownhome=issues;wait=.3;tree=$out/home2.tree;press=Three days of the meter are missing;wait=.8;tree=$out/home3.tree;shot=$out/home3.png;press=Talk about it;wait=.5;where;goes"
go paper demo-co/solis-oracle "ownhome=pulls;wait=1;tree=$out/home5.tree;ownhome=labs;wait=.3;tree=$out/home6.tree;ownhome=inbox;wait=.3;press=the roof gate;wait=.8;tree=$out/home7.tree;press=Back;wait=.3;press=All read;wait=.3;tree=$out/home8.tree"
go asks demo-co/solis-oracle "ownasks=why is my robot deaf;wait=1.5;tree=$out/asks1.tree;shot=$out/asks1.png;press=quiet bot;wait=.8;tree=$out/asks2.tree" --clerk /usr/bin/false
go sky demo-co/solis-oracle "ownmap;wait=3;tree=$out/sky1.tree;ownmap=why is my robot deaf;wait=5;tree=$out/sky2.tree;press=Next;wait=2;tree=$out/sky3.tree;press=Read;wait=1;tree=$out/sky4.tree" --clerk /usr/bin/false --mascot icons/mascot
go asksday demo-co/solis-oracle "ownasks=sunshine forecast;wait=1.5;tree=$out/asks3.tree"
for w in one two; do for k in a b.part; do mkdir -p "$out/handed-$w/$k"; done; printf 'see https://example.com/gate' > "$out/handed-$w/a/-words.txt"; echo "six o'clock" > "$out/handed-$w/a/gate times.txt"; cp icons/desk.png "$out/handed-$w/a/gate.png"; echo half > "$out/handed-$w/b.part/half.txt"; done
go handed demo-co/solis-oracle "handed=$out/handed-one;wait=1.5;tree=$out/handed1.tree;shot=$out/handed1.png;two"
go handeddesk - "handed=$out/handed-two;wait=1;tree=$out/handed2.tree;shot=$out/handed2.png;press=River;wait=1.5;two;tree=$out/handed3.tree"
# (plugins: run by the program itself, as in the made-up Oracle Desk. With a socket named it would ask that one)
apps() { local name="$1" steps="$2"; shift 2; mkdir -p "$out/$name.data"; OC_NEXT_DATA="$out/$name.data" OC_NEXT_DESK_SOCK="$out/$name.sock" env -u OC_NEXT_ONE_SOCK "$exe" --solo demo-co/solis-oracle --lang en --size 1180x900 --limit 50 --plugins plugins --do "settled;wait=2.5;$steps" > "$out/$name" 2>&1 & }
apps plug "ownpack;wait=1;tree=$out/plug1.tree;ownpack=deploys;wait=1.5;tree=$out/plug2.tree;press=Apps;wait=.5;ownpack=bud;wait=1.5;tree=$out/plug3.tree;press=Give it a name;wait=.4;type=Kettle;key=return;wait=1.5;sent;note=before;press=Send to Solis;wait=2.5;sent;tree=$out/plug4.tree"
go ownapp - "watch=Solis;wait=.6;tree=$out/ownapp.tree;shot=$out/ownapp.png;ownapp;wait=1;shot=$out/ownask.png"
go none demo-co/nobody-oracle "two;tree=$out/none.tree"
go like demo-co/sol-oracle "two"
go quiet demo-co/river-oracle "two;wait=20" --looks "$out/quiet.looks"
go desk - "watch=Solis;wait=.6;two;tree=$out/desk.tree;press=Full screen;wait=1;two;key=esc;wait=1;two;wait=14" --looks "$out/desk.looks"
if [ "${APP:-yes}" = yes ]; then
  mkdir -p "$out/app/avatars"; cp icons/desk.png "$out/app/avatars/zz-check-oracle.png"; printf 'Zz "Check" & Co\n' > "$out/app/avatars/zz-check-oracle.name"
  ( OC_NEXT_DATA="$out/app" scripts/solo.sh demo-co/zz-check-oracle > "$out/app.made" 2>&1; echo "rc=$?" >> "$out/app.made"
    a='dist/Zz "Check" & Co.app'; plutil -p "$a/Contents/Info.plist" > "$out/app.plist"; codesign --verify --strict "$a" > "$out/app.signed" 2>&1; echo "signed=$?" >> "$out/app.signed"; ls "$a/Contents/MacOS" "$a/Contents/Resources" > "$out/app.files"
    # an app of the same name that is somebody else's stays as it is
    plutil -replace CFBundleIdentifier -string com.example.other "$a/Contents/Info.plist"
    OC_NEXT_DATA="$out/app" scripts/solo.sh demo-co/zz-check-oracle > "$out/app.again" 2>&1; echo "rc=$?" >> "$out/app.again"
    scripts/solo.sh "a/b/../c" > "$out/app.bad" 2>&1; echo "rc=$?" >> "$out/app.bad"; rm -r "$a" ) &
fi
wait
ls "$out" > "$out/there"
k="$(ls "$out"/asks.data/meanings/*.notes 2> /dev/null | head -1)"; [ -n "$k" ] && grep -aq quiet-bot "$k" && ! grep -aq "hears nothing" "$k" && [ "$(stat -f %Lp "$k")" = 600 ] && echo ok > "$out/kept" || echo no > "$out/kept"
check "it opens by itself, and there is one card" own '^TWO (left|right) Solis@[a-z]+\*? '
check "  nobody stands at the sides" own '^FACES  OPEN Solis$'
check "  all its places are there" own.tree 'attic' && check "  and here" own.tree 'studio' && check "  and in the other account" own.tree 'garden ada'
check "  nobody else is in the window" own.tree 'River|Tide|Harbor|Homekeeper' not
check "  nothing makes it smaller or closes it" own.tree 'Button "(Close|Make it small|Full screen|Leave full screen)' not
check "⌘1 to ⌘3 are its places" keys '^TWO (left|right) Solis@studio' && check "  the third, too" keys '^TWO (left|right) Solis@garden ada' && check "  and there is no new session" own 'New Session|Find an Oracle' not
check "the repository alone is enough, in whatever letters" bare '^TWO (left|right) Solis@'
check "Esc leaves it where it is, and another of its places opens in the same card" stays '^TWO (left|right) Solis@' && check "  the menu cannot put it at a side" hold.tree 'To the other side|Open beside' not
check "somebody else opens in Oracle Desk" other '^OPENED oracle-desk://chat/' && check "  and not here" other '^TWO (left|right) Solis@' && check "  never here" other 'River@' not
check "words go to it" says 'how is the sun'
check "words to all its places have their card" every.tree 'Solis' && check "  and then it is there again" every '^TWO (left|right) Solis@'
check "its home is a tab" home '^TAB home' && check "  with what came into its inbox" home1.tree 'the roof gate' && check "  the issues of its repository" home2.tree 'Three days of the meter' && check "  and no pull request among them" home2.tree "comes from two models" not
check "  an issue is read there" home3.tree 'ask the meter again' && check "  and talked about in the chat, in words that wait in the field" home '^GOES chat About issue #38'
check "  pull requests" home5.tree "comes from two models" && check "  labs" home6.tree 'sun from pictures' && check "  a letter is read" home7.tree 'six' && check "  and then none is new" home8.tree 'All read' not
check "its memory is asked in a sentence, and finds what means that in other words" asks1.tree 'quiet bot' && check "  with the part that says so" asks1.tree 'hears nothing when two' && check "  and nothing that is about something else" asks1.tree 'the roof gate|roof gate opens' not && check "  a note opens from there" asks2.tree 'Talk about it'
check "  both ways in one list, each note once" asks3.tree 'two models' && [ "$(grep -c 'Button "two models' "$out/asks3.tree")" = 1 ] && echo ok > "$out/once"; check "  once" once ok
check "  the numbers are kept, and not the words" kept ok
check "its notes are a sky" sky1.tree 'A map of [0-9]+ notes' && check "  asked, the kitten runs to the one that answers" sky2.tree 'quiet bot' && check "  then to the next one" sky3.tree 'Next 2/' && check "  and it is read there" sky4.tree 'Talk about it'
check "what another app shared waits in the field of this oracle" handed1.tree 'gate times.txt' && check "  the picture, too" handed1.tree 'gate.png' && check "  and the words" handed '^TWO .*see https://example.com/gate' && check "  what is still on its way is left alone" handed1.tree 'half.txt' not
ls "$out/handed-one" > "$out/handed.left"; check "  that stays there, and the rest is taken" handed.left '^b.part$' && check "  once" handed.left '^a$' not
check "in Oracle Desk it asks for whom" handed2.tree 'Image "Forward"' && check "  and then it waits in that field" handed3.tree 'gate times.txt' && check "  of the one that was chosen" handeddesk '^TWO (left|right) River@'
check "Oracle Desk has a way to its own app" ownapp.tree 'Open its own app' && check "  and looks for the right one" ownapp '^OWNAPP demo-co-solis-oracle' && check "  which is not in such an app itself" own.tree 'Open its own app' not && [ "$(grep -c 'Button "Home"' "$out/ownapp.tree")" = 1 ] && echo ok > "$out/onehome"; check "  nor is there a home on the card in Oracle Desk" onehome ok
check "plugins are in its menu: those about an oracle, and those with a page" plug '^OWNPACKS bring bud .*deploys' && check "  the others wait under them" plug1.tree 'Activate Sun on the roof' && check "  a figure for the screen is not among them" plug '^OWNPACKS.*mascot' not
check "  the page of one" plug2.tree 'api 3.9' && check "  one that speaks of this oracle" plug3.tree 'out of Solis' && check "  sends nothing by itself" plug '^SENT 0' && check "  and with a press what it offered" plug 'bud kettle --dry-run' && check "  then the chat is there" plug4.tree 'The start of this chat'
check "one that is nowhere: the window says so" none.tree 'It is open on no computer' && check "  and has no button for an idea" none.tree 'Idea' not
check "a name that only begins like it is another oracle" like 'Solis' not
# (Oracle Desk asks every computer every four seconds. In twenty seconds that is five times)
looks() { awk -v w="$2" '$2 ~ w { n++ } END { print n + 0 }' "$out/$1.looks"; }
echo "garden and barn, solo $(looks quiet 'garden|barn') desk $(looks desk 'garden|barn'); attic, solo $(looks quiet attic) desk $(looks desk attic)" > "$out/looks"; cat "$out/looks"
[ "$(looks quiet 'garden|barn')" -gt 0 ] && [ $(($(looks quiet 'garden|barn') * 2)) -le "$(looks desk 'garden|barn')" ] && echo ok > "$out/rare"; check "computers without it are asked seldom" rare ok
[ "$(looks quiet attic)" -ge 4 ] && echo ok > "$out/often"; check "  and the one where it lives as often as ever" often ok
check "it does not take the place of the command desk" there '^own\.sock$' not && check "  which is there for Oracle Desk" there '^desk\.(data|sock)$'
check "Oracle Desk is as it was: a card beside the page" desk.tree 'Button "Make it small' && check "  with the others on the page" desk.tree 'River'
if [ "${APP:-yes}" = yes ]; then
  check "an app is made, called as the oracle calls itself" app.made 'rc=0' && check "  in all its letters" app.plist '"CFBundleName" => "Zz \\?"Check\\?" & Co"'
  check "  it knows whose it is" app.plist '"OracleSolo" => "demo-co/zz-check-oracle"' && check "  has an id of its own" app.plist '"CFBundleIdentifier" => "com.buildwithoracle.ocnext.solo.demo-co-zz-check-oracle"'
  check "  and not the address of Oracle Desk" app.plist 'CFBundleURLSchemes' not && check "  nor its command" app.files '^desk$' not
  check "  its signature holds" app.signed 'signed=0'
  check "an app of somebody else with that name stays" app.again 'rc=3' && check "a strange repository is refused" app.bad 'rc=2'
fi
echo "$good of $n"; [ $good = $n ] || echo "what was printed: $out"; exit $((n - good))
