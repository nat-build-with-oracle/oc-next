# What a plugin may say of itself and draw since the tiles became alive: read by plugins.sh (check, to, wrong, draws and the folders come from there). Each part once as it should be, once with
# everything in it wrong; and that what one app says to the other can be read by an older one.
# ── plugin.json ──
wrong "no place that is known, and no tool" 'nothing could ever call it. places: no place is called .*dock' 'j["places"]=["dock"];j["tools"]=[]'
wrong "a size there is none of" 'size: .*huge.*; there is small, wide, tall' 'j["size"]="huge"'; wrong "round: that is for the person" 'there is small, wide, tall' 'j["size"]="round"'
wrong "fresh for a second" 'fresh: whole seconds, 60 to' 'j["fresh"]=1'; wrong "a ring that is no object" 'ring: . .weight.: 45' 'j["ring"]=45'; wrong "the weight 0" 'ring.weight: a whole number, 1 to 99' 'j["ring"]={"weight":0}'; wrong "a weight of a half" 'ring.weight: a whole number' 'j["ring"]={"weight":4.5}'; wrong "a weight beyond all numbers" 'ring.weight: a whole number' 'j["ring"]={"weight":1e300}'
wrong "in the ring, and not round an oracle" 'ring: it stands round an oracle, so places needs' 'j["ring"]={"weight":45}; j["places"]=["tile"]'; wrong "a colour of its own" 'there is gold, green, blue' 'j["colour"]="#FF00FF"'
wrong "a sample of no tool" 'sample.0.: it has no tool' 'j["sample"]=[{"tool":"x"}]'; wrong "one that its tool does not take" 'sample.0.: app is missing' 'j["tools"][0]["input"].update({"properties":{"app":{}},"required":["app"]});j["sample"]=[{"tool":"t"}]'; wrong "nine of them" 'up to 8 calls, not 9' 'j["sample"]=[{"tool":"t"}]*9'
for p in computers apps pins; do mkdir "$out/$p"; cp "$m/plugin.json" "$m/plugin.wasm" "$out/$p/"; to "id.$p" check "$out/$p"; check "refused: the name $p" "id.$p" 'is a part of Oracle Desk itself'; done
mark="$out/marks"; mkdir "$mark"
python3 -I - "$mark" <<'P'
import json, os, sys
o = sys.argv[1]; sys.argv = ["", o]
exec(open(os.path.join(os.getcwd(), "scripts/plugins/odd.py")).read().split("# ── the program itself")[0])
now = 1798546500
says("kind", {"view": {"parts": [{"part": "big", "value": 7}]}}, places=["tile", "dock", "chat"], size="wide", fresh=7200, colour="teal", sample=[{"tool": "t", "input": {}}])
good = [{"part": "big", "value": "18.4", "unit": "kWh", "about": "so far today", "change": "+3.1 on yesterday", "good": True, "ink": "text"},
  {"part": "ring", "all": [{"value": 64, "of": 100, "show": "64%", "short": "week", "about": "of this week", "sub": "new on Sat 09:00", "ink": "done"}, {"from": now - 600, "until": now + 900, "ink": "accent"}]},
  {"part": "chart", "look": "bars", "ink": "works", "low": 0, "top": 4.4, "now": 1, "line": {"value": 3, "ink": "danger"}, "all": [{"value": 0.2, "about": "6"}, {"value": 0.8}, {}]},
  {"part": "faces", "all": [{"agent": "a1", "ink": "needs", "sub": "garden"}]},
  {"part": "steps", "title": "shop 4.2", "sub": "since 13:20", "all": [{"title": "Build", "state": "done"}, {"title": "Tests", "state": "now"}, {"title": "Live"}]}]
table = {"part": "table", "columns": ["Bill", "Due in", "Baht"], "sort": 1, "all": [{"icon": "bolt", "ink": "needs", "cells": ["Electricity", {"until": now + 200000, "ink": "needs"}, 2140], "button": {"words": "Paid", "press": "paid", "value": "b1"}}, {"cells": ["Water", {"until": now + 900000}, {"value": 1400, "ink": "second"}]}]}
head = {"value": "6,480", "about": "baht to pay", "sub": "the first in 2 days"}
page = [{"part": "section", "title": "To pay", "count": 5}, table, {"part": "section", "title": "Month by month", "half": True}] + good
view("good", good, wants={"agents": "r"})
says("page", {"view": {"head": head, "parts": page}}, places=["page", "tile"], wants={"agents": "r"})
says("bad", {"view": {"head": {"about": "x"}, "parts": [{"part": "big", "value": "1234567890", "unit": "kilowatt", "good": "yes", "size": 40}, {"part": "ring", "all": [{"value": 140}, {"from": now, "until": now - 5}, {"value": 1}]}, {"part": "chart", "look": "pie", "now": 9, "all": [{"value": "x"}, {"value": 2}]},
  {"part": "chart", "all": [{"value": None}]}, {"part": "steps", "all": [{"title": "One", "state": "gone"}, {"title": "a title that is long"}]}, {"part": "faces", "all": [{"agent": "zz"}]}, {"part": "table", "columns": ["A"], "all": []}, {"part": "table", "columns": ["A", "B"], "sort": 7, "all": [{"cells": ["x"]}, {}]}]}}, places=["page"], wants={"agents": "r"})
view("room", good + [{"part": "rows", "all": [{"title": "x"}] * 9}], sample=[{"tool": "t"}], wants={"agents": "r"})
rows = [{"title": t, "icon": "xmark.circle", "ink": "danger"} for t in ("Notes", "Mail", "Shop")]
view("strokes", [{"part": "big", "value": 3, "unit": "of 4", "about": "ran"}, {"part": "ticks", "all": [{"count": 4, "ink": "done"}]}, {"part": "rows", "all": rows}])
for k, v in {"one": [7], "thirty": [5 + i % 4 for i in range(30)], "spike": [1] * 5 + [90] + [1] * 6, "zeros": [0] * 12}.items():
  says("chart-" + k, {"view": {"parts": [{"part": "section", "title": "Nights"}, {"part": "chart", "look": "bars", "ink": "done", "all": [{"value": x, "about": "d"} for x in v]}]}}, places=["page"])
says("halves", {"view": {"parts": [{"part": "section", "title": "One", "half": True}, {"part": "rows", "all": [{"agent": "a1", "title": "Solis"}]}, {"part": "buttons", "all": [{"words": "Run them now", "press": "x", "look": "primary"}]},
  {"part": "section", "title": "Six", "half": True}, {"part": "rows", "all": rows * 2}]}}, places=["page"], wants={"agents": "r"})
view("long", [{"part": "ring", "all": [{"value": 1, "of": 2}]}, {"part": "text", "look": "title", "text": "a sentence with many words " * 3}, {"part": "buttons", "all": [{"words": "Stop", "press": "x"}]}])
says("told", {"out": 1, "store": {"n": 1}, "say": "x" * 60, "badge": 120}); says("mute", {"out": 1, "say": 5, "badge": -1})
P
g=(--grant agents --now "2026-12-29 19:15" --lang en)
to k.kind check "$mark/kind"; check "a place that nobody knows costs nothing but itself" k.kind '"left_out":\["places: no place is called .{2}dock.*chat.{2}, not yet.*"ok":true.*"places":\["tile"\]'
to k.good try "$mark/good" view tile "${g[@]}"; check "the five parts of a tile, word for word" k.good '"part":"big","unit":"kWh","value":"18.4".*"from":[0-9]+,"ink":"accent","until".*"line":\{"ink":"danger","value":3\},"look":"bars","low":0,"now":1.*"agent":"a1".*"state":"now".*"state":"next"' 'left out'
to k.page try "$mark/page" view page "${g[@]}"; check "a page: head, boxes, a table, and the same parts" k.page '"head":\{"about":"baht to pay".*"count":5.*"columns":\["Bill","Due in","Baht"\].*"half":true' 'left out'
to k.tile try "$mark/page" view tile "${g[@]}"; check "in a tile a table is left out, and it says so" k.tile 'a table is for a page alone' '"columns"' && check "a section, too, and the head" k.tile 'a section is for a page alone' '"head":' && check "  by its name" k.tile 'view.head: a head is for a page alone'
to k.bad try "$mark/bad" view page "${g[@]}"
said() { check "named: $1" k.bad "$2"; }
said "a head without a number" 'head: it needs "value"'; said "a number that is too long" 'parts.0..value: up to 9'; said "its unit" 'unit: up to 6'; said "true or false" 'good: "yes" where true or false'; said "a size" 'nothing is called "size"'
said "a ring over the full" 'value: 140 is not between 0 and 100'; said "one that ends before it begins" 'needs "from" and a later "until"'; said "a third one" 'parts.1..all: 3, only the first 2'; said "a pie" 'no look is called "pie"; there is bars, line, squares'; said "a value that is no number" 'value: "x" where a number'
said "a now that is not there" 'now: 9; it says which one'; said "a chart without a number" 'parts.3..all: a chart has 1 to 84'; said "a state" 'no state is called "gone"; there is done, now, no, next'; said "a step with long words" 'title: up to 14'; said "a face nobody has" 'no oracle has the id "zz"'
said "one column" 'columns: a table has 2 to 6'; said "a column to sort by" 'sort: 7; a column, 0 to 1'; said "a line with too few" 'cells: 1 where there are 2 columns'; said "one without any" 'a line needs a list called "cells"'
to k.press try "$mark/page" press page paid b1 "${g[@]}"; check "a button in a table can be pressed" k.press '^\{"view"|"ok":true' 'no button'
to k.room check "$mark/room"; check "check says what has no room in which size" k.room '"no_room":\["small: no room for .*parts.5. .rows..*"wide: no room for'
to k.told try "$mark/told" tool t; check "a sentence is as long as it may be" k.told 'say: up to 48 characters' '"say":'; to k.mute try "$mark/mute" tool t; check "what is none is named" k.mute 'say: 5 where words are wanted' && check "a number under nothing, too" k.mute 'badge: -1 where a whole number from 0 to 99'
for s in small wide tall round; do to "k.$s" try "$mark/good" view tile "${g[@]}" --size $s --shot "$out/good-$s.png"; check "a picture of it, $s" "k.$s" '^picture: '; done; to k.shot try "$mark/page" view page "${g[@]}" --shot "$out/page.png"; check "and of the page" k.shot '^picture: '
# how they stand, read out of the pictures (seen.py)
b=("${g[@]:2}" --look dark); for c in one thirty spike zeros; do to "c.$c" try "$mark/chart-$c" view page "${b[@]}" --width 400 --shot "$out/chart-$c.png"; done
to c.halves try "$mark/halves" view page --grant agents "${b[@]}" --width 720 --shot "$out/halves.png"; to c.strokes try "$mark/strokes" view tile "${b[@]}" --size wide --shot "$out/strokes.png"; python3 -I scripts/plugins/seen.py "$out" > "$out/c.seen" 2>&1
if /usr/bin/grep -q 'no Pillow' "$out/c.seen"; then echo "look  without Pillow nobody reads the pictures"; else
  for c in one thirty spike; do check "a chart on a page is 76 high: $c" c.seen "^chart $c 7[5-7]$"; done; check "  nothing but zeros is still a line" c.seen '^chart zeros [34]$'
  check "in a tile strokes stand in line with what is under them" c.seen '^strokes 1[789] in line$' && check "  and nothing comes near its foot, where a face stands" c.seen '^foot free$'; check "beside something higher a row stays as high as it is" c.seen '^button under its row$'
fi
to c.long try "$mark/long" view tile "${b[@]}"; check "a long text gives way before a button is left out" c.long 'no room: small' 'no room: (wide|tall)'
