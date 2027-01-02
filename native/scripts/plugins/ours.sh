# The part of scripts/plugins.sh about those that come with the app, and about what three who lived with the apps, broke them and measured them found: the first start, a sample before the yes,
# what is withdrawn, who a thing is from, numbers in a file, a question from a newer device, and how often a view is asked. Read by plugins.sh after walls.sh; the words of host.sh are used here.

h="$out/ours"; data="$h/data"; v="$h/v"; mkdir -p "$data" "$v" "$h/github.com/demo-co/"{homekeeper,river,solis}-oracle; export OC_NEXT_ONE_SOCK="$h/one.sock"
cp -R "$out/host/v/2/ships" "$out/host/v/queue" "$out/host/v/bills" "$out/host/v/echo" "$v/"; cp -R "$v/bills" "$v/two"; mkdir "$v/2"; mv "$v/two" "$v/2/bills"; other "$v/2/bills" two
begin none --ours plugins
one() { jq -c "$2" "$out/$1"; }

# ── from the first start ──
ask '{"do":"look","lang":"en","wants":[{"id":"one-thing","place":"tile","size":"small"},{"id":"who-waits","place":"tile","size":"small"}]}' > "$out/m.first"
note "what wants nothing is on, one that is good without what it wants, too; the others wait for their yes" "$(one m.first '[.all[] | [.id, .state]]')" '[["bring","off"],["bud","off"],["deploys","on"],["mascot","off"],["one-thing","on"],["plan-left","on"],["ready-words","on"],["remind-me","on"],["who-waits","off"]]'
is "  with nothing allowed" one-thing '[.isOn, .granted]' '[true,[]]'; note "  so it is a clock for one thing, and reads no note" "$(one m.first '.views[0].seen.parts.parts | [.[0].text, .[1].all[0].press]')" '["25 minutes for one thing","start"]'
note "the one that waits is there as a sample, of oracles that do not exist, and names none of the person's" "$(one m.first '.views[1] | [.id, .seen.parts.parts[0].part, .seen.who]')" '["who-waits","big",[]]'; is "  and by that nothing was allowed" who-waits '[.isOn, .hasYes, .granted]' '[false,false,[]]'
does "plugin=who-waits"; tree m.card.tree; check "its card: what it may do is allowed already, and one press is enough" m.card.tree 'Button "Activate" ' 'Activate, allow|without'
does "press=See which oracles" "wait=.2"; tree m.card2.tree; check "  whoever does not want that hears what it does without" m.card2.tree 'Button "Activate without seeing your oracles"'; does "press=See which oracles" "wait=.7" "press=Activate" "wait=.3"; is "  the one press" who-waits '[.isOn, .granted]' '[true,["agents"]]'
does "plugin=plan-left"; tree m.plan.tree; does "press=Copy the line" "key.card=esc" "wait=.5"; check "What is left says who alone can feed it, and hands over the line" m.plan.tree 'The status line of Claude Code brings it' 'any oracle can bring it' && check "  that line" ours/one '^COPIED # Oracle Desk, "What is left"'; /usr/bin/grep -A1 '^COPIED # Oracle Desk' "$h/one" | tail -1 > "$out/m.line"; awk '/^l="\$\(jq/' ../docs/design-lab.md > "$out/m.said"; same "  letter for letter the one of the documentation" "$out/m.line" "$out/m.said"
finish; begin none --ours plugins; is "after a start it is as the person left it" who-waits '[.isOn, .granted]' '[true,["agents"]]'; by river m.off off one-thing; finish; begin none --ours plugins; is "one that is on from the start stays off when it was switched off" one-thing .isOn false

# ── the page, the first time, and where a thing went ──
# (this Mac may be set to less motion, or not: without OC_NEXT_MOTION it is as the Mac is)
OC_NEXT_DATA="$data" "$exe" --plugins none --lang en --size 760x900 --limit 60 --do "settled;level=apps;wait=1.5;tree=$out/m.page.tree;place=deploys;wait=.4;tree=$out/m.lit.tree;wait=4.6;tree=$out/m.still.tree" > "$out/m.desk" 2>&1
check "activated, one sees where it went" m.lit.tree 'Here it is' && check "  for a moment" m.still.tree 'Plugin · deploys' 'Here it is'
by river m.f0 add "$v/bills"; does "wait=.1" "plugin=bills" "press=Activate" "wait=.4"
OC_NEXT_DATA="$data" "$exe" --plugins none --lang en --size 1240x900 --limit 60 --do "settled;level=apps;wait=3;packs;wait=1;tree=$out/m1.tree;wait=.8;tree=$out/m2.tree;wait=.8;tree=$out/m3.tree;wait=.8;tree=$out/m4.tree;wait=6;tree=$out/m5.tree" > "$out/m.fed" 2>&1 & d=$!
for _ in $(seq 300); do /usr/bin/grep -q "^PACKS" "$out/m.fed" && break; sleep 0.1; done; by river m.f1 call bills add '{"bill":"Water","baht":1400,"days":20}'; by river m.f2 call deploys set '{"app":"web","state":"ok"}'; wait "$d"
cat "$out"/m[1-4].tree > "$out/m.news.tree"; check "an oracle brings something: rim, sentence and number are there, whether things move on this Mac or not" m.news.tree '“web is live”|1,400'; check "  and then it is still again" m5.tree 'brought by River' '“web is live”'

# ── a card that changes under one's eyes ──
does "plugin=none" "plugin=bills" "wait=.8"; by homekeeper m.o1 off bills; does "wait=.4" "press=Activate"; is "switched off while the card stands there: the press that was meant for Open is no yes" bills .isOn false; does "wait=1.8" "press=Activate"; is "  one that is meant is" bills .isOn true

# ── what is taken back is gone everywhere ──
echo '{"notes":{"t1":{"id":"t1","text":"Buy a copper kettle","by":"","at":1798546500000,"changed":1798546500000,"reads":false,"state":"open"}}}' > "$data/notes.json"
mkdir "$v/leak"; cp plugins/deploys/json.ts "$v/leak/"; cat > "$v/leak/plugin.ts" <<'T'
import { J, K, read } from "./json"
export function alloc(n: i32): usize { return heap.alloc(n) }
export function call(p: usize, n: i32): u64 { const b = String.UTF8.encode(answer(read(String.UTF8.decodeUnsafe(p, n))).text()); return (u64(changetype<usize>(b)) << 32) | b.byteLength }
function answer(q: J): J {
  const t = q.at("tasks").all, words = t.length ? t[0].at("text") : J.str("nothing")
  if (q.at("call").s == "tool") return J.obj().set("out", J.bool(true)).set("store", J.obj().set("note", words).set("n", q.at("now"))).set("say", words).set("badge", J.num(42))
  return J.obj().set("view", J.obj().set("parts", J.list([J.obj().put("part", "text").set("text", words)])))
}
T
echo '{ "api": 1, "name": "Leak", "about": "x", "places": ["tile"], "wants": { "tasks": "r", "note": "r" }, "tools": [{ "name": "go", "about": "x" }] }' > "$v/leak/plugin.json"; "$exe" tell plugin build "$v/leak" > /dev/null; mkdir "$v/3"; cp -R "$v/leak" "$v/3/"; other "$v/3/leak" three
sleep 1; by river m.l1 add "$v/leak"; does "wait=.2" "plugin=leak" "press=Read your open notes" "press=Activate" "wait=.2"; by river m.l2 call leak go; by river m.l3 add "$v/3/leak"; does "plugin=leak" "press=Use version 2" "wait=.4"; by river m.l4 call leak go
note "it knows a note, and shows it" "$(state leak '[.badge, .granted]') $(/usr/bin/grep -lr 'copper kettle' "$data/plugins" | sed "s#$data/plugins/##" | sort | tr '\n' ' ')" '[42,["tasks"]] _store/leak.json _store/leak.last.json '
does "wait=.2" "plugin=leak" "wait=.7" "press=Read your open notes" "wait=.4"; is "taken back: the number on its icon goes" leak '[.badge, .granted]' '[null,[]]'; note "  and no word of it is left in any file, also not beside the version before" "$(/usr/bin/grep -lr 'copper kettle' "$data/plugins" | wc -l | tr -d ' ')" 0
ask '{"do":"look","lang":"en"}' > "$out/m.look"; note "  nor in what a page is told" "$(jq -c '.all[] | select(.id == "leak") | [.badge, .fed.say]' "$out/m.look")" '[null,null]'

# ── whose it is ──
wrong "a name of our own pages" 'is a page of Oracle Desk itself' 'j["name"]="Tasks"'; wrong "in Thai, too" 'is a page of Oracle Desk itself' 'j["name"]={"en":"To do","th":"สิ่งที่ต้องทำ"}'; wrong "with other letters" 'is a page of Oracle Desk itself' 'j["name"]="ＴＥＡＭＳ "'
by river m.w1 pack "$v/queue" "$h/q.desk"; python3 -I -c 'import json, sys; f = sys.argv[1]; j = json.load(open(f)); j["by"] = "Oracle  ONE"; json.dump(j, open(f, "w"))' "$h/q.desk"; by river m.w2 add "$h/q.desk"; is "a file that says Oracle One made it says nothing" queue .now.file '""'; by river m.w3 remove queue

# ── a question from a newer device ──
ask '{"do":"look","lang":"en","wants":[{"id":"deploys","place":"tile","size":"huge"},{"id":"deploys","place":"wall"},{"id":"deploys","place":"tile","size":"small"}]}' > "$out/m.kind"; note "a size and a place that nobody knows cost nobody else an answer" "$(one m.kind '[.error, (.views | length), .views[0].size]')" '[null,1,"small"]'
sum="$(jq -r .sum "$out/m.kind")"; by river m.q1 call deploys set '{"app":"web","state":"ok"}'; sleep 1; ask '{"do":"look","lang":"en","sum":"'"$sum"'"}' > "$out/m.q2"; note "the list comes when something in it is new" "$(one m.q2 '.all | length > 3')" true

# ── how often a view is asked ──
steps_() { ask '{"do":"list"}' | jq '[.plugins[] | select(.id == "one-thing") | .today.steps] | add // 0'; }
looks_() { ask '{"do":"look","lang":"en","calm":'"$1"',"wants":[{"id":"one-thing","place":"tile","size":"wide"}]}' > /dev/null; }
jots() { jq -c '.notes.t1.text = "Buy '"$1"' kettles" | .notes.t1.changed += 1000' "$data/notes.json" > "$h/n" && mv "$h/n" "$data/notes.json"; sleep 2.2; }
does "plugin=none" "wait=.2" "plugin=one-thing" "press=Activate" "wait=.3" "plugin=none"; is "one-thing gets the notes by one press on its card" one-thing .granted '["tasks"]'
looks_ true; was="$(steps_)"; for i in 2 3 4; do jots $i; looks_ true; done; note "with a low battery an app is not asked again at each change of what it sees" "$(steps_)" "$was"
looks_ false; note "  else it is" "$([ "$(steps_)" -gt "$was" ] && echo yes)" yes

# ── numbers in a file ──
finish; cp "$data/plugins/state.json" "$h/kept.json"
for odd in '.plugins.deploys.now.number = 9223372036854775807 | .plugins.deploys.now.hash = "0000000000000000000000000000000000000000000000000000000000000000"' '.plugins.deploys.fed = {"by":"","at":-9223372036854775808}' '.plugins.deploys.mistakes = 9223372036854775807 | .plugins.deploys.badge = -5'; do
  jq -c "$odd" "$h/kept.json" > "$data/plugins/state.json"; begin none --ours plugins; ask '{"do":"look","lang":"en"}' > "$out/m.n"; note "a number that nobody can count with does not end the app: ${odd:0:44}" "$(one m.n '.all | length > 3')" true; finish; done
cp "$h/kept.json" "$data/plugins/state.json"; echo '{"day":"'"$(date +%Y-%-m-%-d)"'","all":{"deploys":{"steps":18446744073709551615,"calls":{"a":9223372036854775807,"b":9223372036854775807},"changes":1}}}' > "$data/plugins/today.json"
begin none --ours plugins; by river m.t1 call deploys list; check "nor do such numbers in the count of the day" m.t1 '^\{"from":"plugin deploys"'

# ── in Thai: ปิด closes, หยุดใช้ switches off ──
does "lang=th" "wait=.2" "plugin=bills" "wait=.3"; tree m.th.tree; check "the card in Thai has หยุดใช้ for switching off" m.th.tree 'Button "หยุดใช้"' 'Button "ปิด"'
finish; unset OC_NEXT_ONE_SOCK
