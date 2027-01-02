# The tiles that somebody has put on the first page of Oracle Desk: where they stand, what folds, what a press does, and the face that brings something. Read by plugins.sh after host.sh, whose begin, does, by and finish
# it uses. OC_NEXT_MOTION: this Mac may be set to less motion, and then nothing flies.
mkdir -p "$out/data/canvas"   # (nothing made up lies on a canvas then: that tile would stand before all others)
# (One thing takes an open note, and without one it has no button to press)
[ -s "$out/data/notes.json" ] || echo '{"notes":{"t1":{"id":"t1","text":"Buy a copper kettle","by":"","at":1798546500000,"changed":1798546500000,"reads":false,"state":"open"}}}' > "$out/data/notes.json"
# (orbit has a tile, too, and is no part of this)
made() { "$exe" --plugins plugins --lang "${lang:-en}" --size "${size:-760x900}" --limit 60 --do "settled;away=orbit;$2" > "$out/$1" 2>&1; }
made g.all "first.on=deploys;first.on=one-thing;first.on=plan-left;first.on=who-waits;first.on=sun;tile=deploys/small;wait=2.5;tree=$out/g.one.tree;tile=sun/tall;wait=1;tree=$out/g.two.tree;press=Fold the apps;wait=.6;tree=$out/g.fold.tree;press=Unfold the apps;wait=.4;press=25 min;wait=1.2;tree=$out/g.runs.tree;press=Stop;away=sun;wait=.6;tree=$out/g.away.tree;place=sun;level=tasks;wait=.4;tree=$out/g.tasks.tree;level=teams;wait=.6;dclick=100,720;wait=.6;packs"
has() { /usr/bin/grep -Eo "Plugin · [a-z-]+" "$out/$1" | sort -u | sed 's/^Plugin · //' | tr '\n' ' '; }
note "one row of four cells; the others are round" "$(has g.one.tree)" "deploys one-thing plan-left who-waits " && check "with what they say" g.one.tree 'Button "Sun on the roof, 18.4 kWh so far today"' && check "a small one says where it is" g.one.tree 'shop 4.2, .*Tests: now'
check "a tall one makes two rows" g.two.tree 'Plugin · who-waits'
note "folded, all stand round" "$(has g.fold.tree)" "" && check "  also that one" g.fold.tree 'On its way, shop 4.2, Tests'
check "a button in a tile takes its own press: the 25 minutes run" g.runs.tree 'Button "Stop"' && check "put away: it is gone" g.away.tree 'Plugin · deploys' 'Sun on the roof' && check "none on the page of tasks" g.tasks.tree . 'Plugin · '
check "a press on one opens its page" g.all 'page deploys$'
# round beside "New session": three at most, its tile comes up from there, and with little room the words go first
by="wait=2;by.on=who-waits;by.on=plan-left;by.on=one-thing;by.on=sun;wait=2.5"
size=1024x900 made by.wide "$by;by;tree=$out/by.wide.tree;by=one-thing;wait=1;by;press=25 min;wait=1;tree=$out/by.runs.tree;by.off=plan-left;wait=.5;by;level=rooms;wait=.5;tree=$out/by.rooms.tree" & size=650x900 made by.mid "$by;tree=$out/by.mid.tree" & size=480x900 made by.slim "$by;tree=$out/by.slim.tree" & wait
check "beside New session stand three, in the order in which they came, and no fourth" by.wide '^BESIDE who-waits plan-left one-thing open -' 'BESIDE.* sun' && check "  each says its one thing in a circle of 44" by.wide.tree 'Button "What is left, 64% of this week" at [0-9,]+ size 44x44'
check "  a press brings its tile, and the buttons in it work" by.wide 'open one-thing$' && check "  (the 25 minutes run)" by.runs.tree 'Button "Stop"' && check "  away from there by a press" by.wide '^BESIDE who-waits one-thing open'
check "  with little room some stand there, and the white button keeps its sign" by.mid.tree 'Button "Waits longest' && check "  with none, none" by.slim.tree 'Button "New session"' 'Waits longest'
# the face that brings it
data="$h/data3"; mkdir -p "$data" "$h/github.com/demo-co/solis-oracle"; export OC_NEXT_ONE_SOCK="$h/one.sock"; begin
by solis f.add add "$here/plugins/sun"; does "wait=.2" "plugin=sun" "wait=.8" "press=Activate"
by solis f.0 call sun set '{"hours":[1,2,3],"expected":[2,1]}'
trees=""; for i in 1 2 3 4 5 6 7 8 9 10 11; do trees="$trees;wait=.8;tree=$out/f$i.tree"; done
OC_NEXT_MOTION=1 OC_NEXT_DATA="$data" "$exe" --plugins none --lang en --size 760x900 --limit 60 --do "settled;first.on=sun;wait=3;packs$trees" > "$out/f.desk" 2>&1 & d=$!
for _ in $(seq 300); do /usr/bin/grep -q "^PACKS" "$out/f.desk" && break; sleep 0.1; done; by solis f.1 call sun set '{"hours":[1,2,4,3],"expected":[1]}'; wait "$d"
first="$(/usr/bin/grep -l 'Best hour today: 8:00' "$out"/f?.tree "$out"/f1?.tree 2> /dev/null | head -1)"
[ -n "$first" ] && echo "ok    an oracle brings something: its sentence stands there" || { echo "FAIL  an oracle brings something: its sentence stands there"; n=$((n + 1)); }
check "  with the new number" "$(basename "${first:-f1.tree}")" '10, kWh|10 kWh|"10"' && check "  and after a few seconds it is as always, and says who" f11.tree 'brought by Solis' 'Best hour today'
finish; unset OC_NEXT_ONE_SOCK
