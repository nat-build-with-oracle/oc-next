#!/bin/bash
# Proves that an oracle can be let sleep and woken (Sources/OracleCore/Reach/Sleeping.swift, OracleDesk/Sleep.swift): the real Oracle Desk, the real scripts and the real herdr, in a
# home and a herdr session made up for this, with a stand-in for Claude Code (scripts/sleep/claude.py). No oracle, no account and no pane of yours is touched, and nothing is seen.
#   swift build -c release --scratch-path .build-release --product OracleDesk && EXE=.build-release/release/OracleDesk scripts/sleep.sh      ends with the number of failures
# Four minutes. ONE=.../OracleOne asks the way of a device, too, and OLD=… beside it an Oracle One from before servers. KEEP=1 leaves its home there. PORT= the first port to try for its door.
# One at a time on a computer: two of them have a herdr session of the same name and panes of the same numbers, and each then counts the servers of the other one, too.
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-one/debug/OracleDesk}"; case "$exe" in /*) ;; *) exe="$PWD/$exe";; esac; one="${ONE:-}"; case "$one" in /*|"") ;; *) one="$PWD/$one";; esac; old="${OLD:-}"; out="$(mktemp -d /tmp/oc-sleep.XXXXXX)" || exit 2; n=0; 
command -v herdr > /dev/null || { echo "herdr is not there" >&2; exit 2; }; herdr="$(command -v herdr)"
export HOME="$out/home" CFFIXED_USER_HOME="$out/home" SHELL=/bin/bash
for v in $(/usr/bin/env | grep -oE '^(HERDR|CLAUDE|ANTHROPIC|XDG)[A-Z_]*'); do unset "$v"; done
r="$HOME/Code/github.com/demo-co"; data="$out/data"; log="$HOME/heard"; mkdir -p "$HOME/.local/bin" "$r" "$data" "$HOME/.config/purrbot"
ln -s "$herdr" "$HOME/.local/bin/herdr"; cp scripts/sleep/claude.py "$HOME/.local/bin/claude"; chmod +x "$HOME/.local/bin/claude"; cp scripts/sleep/server.py "$HOME/"
export PATH="$HOME/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
echo 'export PATH="$HOME/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin" BASH_SILENCE_DEPRECATION_WARNING=1 PS1="$ "' > "$HOME/.bash_profile"
echo '{"accounts":[],"purrbots":[],"asksHerdr":false}' > "$data/places.json"
h() { herdr --session fern "$@" < /dev/null; }
field() { python3 -I -c 'import json,sys
d=json.load(sys.stdin)
for k in sys.argv[1].split("."): d=d[int(k)] if k.isdigit() else d.get(k) if isinstance(d,dict) else None
print("" if d is None else json.dumps(d) if isinstance(d,(dict,list)) else d)' "$1"; }
quit() { herdr session stop fern > /dev/null 2>&1; [ -z "${purr:-}" ] || kill "$purr" 2> /dev/null; [ -z "${other:-}" ] || kill $other 2> /dev/null; for f in "$HOME"/serves.*; do [ -s "$f" ] && read -r p _ < "$f" && ps -ww -p "$p" -o args= | grep -qF "$HOME/server.py" && kill -9 "$p"; done 2> /dev/null; [ -n "${KEEP:-}" ] && echo "kept: $out" || rm -r "$out" 2> /dev/null; }
trap quit EXIT
# a purrbot's stand-in: writes down what it is told
python3 -I - "$out/purr" > /dev/null 2>&1 <<'P' &
import http.server, sys
class P(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        b = self.rfile.read(int(self.headers.get("Content-Length") or 0)).decode()
        ends = open(__import__("os").path.expanduser("~/heard")).read().count("END")
        open(sys.argv[1], "a").write(f"{self.path} {b} after {ends}\n"); self.send_response(200); self.end_headers()
    def log_message(self, *a): pass
s = http.server.HTTPServer(("127.0.0.1", 0), P); open(sys.argv[1] + ".port", "w").write(str(s.server_port)); s.serve_forever()
P
purr=$!; for _ in $(seq 50); do [ -s "$out/purr.port" ] && break; sleep 0.1; done; export PURRBOT_URL="http://127.0.0.1:$(cat "$out/purr.port")"
(cd "$out" && nohup herdr --session fern server > "$out/herdr.log" 2>&1 &)
for _ in $(seq 60); do h pane list > /dev/null 2>&1 && break; sleep 0.1; done

# one in a workspace of its own: NAME [flags]. Its pane and its session go into files
new() { local who="$1" dir="${DIR:-$r/$1-oracle}" w; shift; mkdir -p "$dir"; w="$(h workspace create --cwd "$dir" --label "$who" --no-focus)"; echo "$w" | field result.root_pane.pane_id > "$out/$who.pane"
  h agent start "$who" --kind claude --pane "$(cat "$out/$who.pane")" --timeout 30000 -- "$@" | field result.agent.agent_session.value > "$out/$who.id"; [ -s "$out/$who.id" ] || echo "$who did not start" >&2; }
id() { cat "$out/$1.id"; }; pane() { cat "$out/$1.pane"; }
say() { h agent prompt "$(pane "$1")" "$2" > /dev/null; for _ in $(seq 30); do grep -q "SAID .* $2" "$log" && break; sleep 0.1; done; sleep 0.3; }
# steps in the real app, on this home
desk() { local f="$1"; OC_NEXT_DATA="$data" OC_NEXT_CONTACTS="$out/none" "$exe" --live --lang en --size 760x820 --limit "${limit:-90}" --do "settled;$2" > "$out/$f" 2>&1; }
who() { h agent list | python3 -I -c 'import json,sys
for a in json.load(sys.stdin)["result"]["agents"]: print(a["pane_id"], a.get("name"), (a.get("agent_session") or {}).get("value"), a["agent_status"], a["cwd"].split("/")[-1])'; }
spaces() { h workspace list | python3 -I -c 'import json,sys
for w in json.load(sys.stdin)["result"]["workspaces"]: print(w["number"], w["label"], w["pane_count"], "focused" if w["focused"] else "-")'; }
nap() { python3 -I -c 'import json,sys
n=json.load(open(sys.argv[1])).get(sys.argv[2]); print("none" if n is None else json.dumps(n, sort_keys=True))' "$data/sleeping.json" "$(id "$1")" 2> /dev/null || echo none; }
screen() { local p; p="$(who | awk -v s="$(id "$1")" '$3 == s { print $1 }')"; h pane read "$p" --source visible | sed 's/ *$//'; }
check() { if grep -Eq -- "$3" "$out/$2" 2> /dev/null && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1"; n=$((n + 1)); fi; }

new home --dangerously-skip-permissions; h workspace focus w1 > /dev/null
# (as a person starts one: their shell takes what herdr would not, and gives it no name)
mkdir -p "$r/solis-oracle"; w="$(h workspace create --cwd "$r/solis-oracle" --label solis --no-focus)"; echo "$w" | field result.root_pane.pane_id > "$out/solis.pane"; sleep 1
cat > "$HOME/solis" <<'S'
claude --dangerously-skip-permissions --model opus --settings '{"env":{"ANTHROPIC_AUTH_TOKEN":"sk-ant-secret"}}' --append-system-prompt 'Be brief,
and "kind" $(id)' --dangerously-skip-permissions "First words"
S
h pane run "$(pane solis)" ". ~/solis" > /dev/null; for _ in $(seq 50); do h agent get "$(pane solis)" 2> /dev/null | field result.agent.agent_session.value > "$out/solis.id" 2> /dev/null; [ -s "$out/solis.id" ] && break; sleep 0.1; done
h agent rename "$(pane solis)" solis > /dev/null
new river --dangerously-skip-permissions; h pane split "$(pane river)" --direction right --no-focus | field result.pane.pane_id > "$out/shell.pane"; sleep 1; h pane run "$(cat "$out/shell.pane")" "sleep 900" > /dev/null
new kettle; new lantern; new harbor; new tide; new compass; new beacon; new orchard; new mosaic; new atlas
mkdir -p "$r/ember-oracle/.discord"; printf '#!/bin/bash\necho "LAUNCH $RESUME" >> ~/heard\nexec claude --channels=plugin:discord@demo --resume "$(cat ~/ember)"\n' > "$r/ember-oracle/.discord/launch.sh"; chmod +x "$r/ember-oracle/.discord/launch.sh"
new ember --channels=plugin:discord@demo; id ember > "$HOME/ember"
for w in solis river beacon orchard mosaic atlas ember; do say $w "Good evening $w"; done
say kettle "LONG work"; say lantern "BACK one"; say harbor "ASK me"; say tide "STUBBORN now"
echo "{\"$(id beacon)\": {
    \"sleep\": \"longrun\",
    \"quietMin\": 90
  }}" > "$HOME/.config/purrbot/keep.json"
h pane send-text "$(pane solis)" "And then a sentence that is so long that it does not fit into one line of this terminal, because it goes on and on until the next one
a second line" > /dev/null; sleep 0.5
who > "$out/who1"; spaces > "$out/spaces1"

# ── to sleep ──
desk sleep1 "level=sessions;doubts=Solis;wait=.6;tree=$out/sleep0.tree;press=Cancel;wait=.4;naps;note=yes;doze=Solis;naps;wait=.6;tree=$out/sleep1.tree;doze=River;doze=Beacon;doze=Orchard;doze=Mosaic;doze=Atlas;doze=Compass;naps"
who > "$out/who2"; spaces > "$out/spaces2"; nap solis > "$out/nap"; nap river > "$out/nap.river"; cp "$log" "$out/heard1"; h pane list > "$out/panes2"; ls "$HOME"/.claude/projects/*/ > "$out/talks"
desk sleep2 "doze=Kettle;note=again;doze=Kettle;note=lantern;doze=Lantern;doze=Lantern;note=harbor;doze=Harbor;doze=Harbor;note=ember;doze=Ember;doze=Ember;naps"
who > "$out/who3"; cp "$log" "$out/heard2"
limit=170 desk sleep3 "doze=Tide;naps"; nap tide > "$out/nap.tide"; screen tide > "$out/tide"
awk '/^NOTE again/{on=1} on' "$out/sleep2" > "$out/again"; for w in lantern harbor ember; do awk -v w="$w" '/^NOTE/{on = $2 == w} on' "$out/sleep2" > "$out/two.$w"; done

check "it is asked first, and a no changes nothing" sleep0.tree 'Let Solis.* sleep[?]' && check "a yes lets one sleep" sleep1 '^DOZE Solis sleeps' 'DOZE Solis (asks|trouble)'
check "nothing is said of lost work, of files or of commits" sleep1.tree 'Solis sleeps' 'commit|lost|files that|unsaved'
check "its Claude Code was ended as a person ends it" heard1 "SAID $(id solis | tail -c 5) /exit" && check "and is gone" heard1 "END $(id solis)"
check "its pane is closed" who1 "$(id solis)" && check "and its workspace with it" spaces2 'river' ' solis '
check "the conversation lies on the disk" talks "$(id solis).jsonl"
check "it is written down beside the other notes of the apps: whose, where, and which conversation" nap "\"cwd\": \"[^\"]*/demo-co/solis-oracle\".*\"hsession\": \"fern\".*\"label\": \"solis\".*\"name\": \"solis\".*\"number\": 2.*\"session\": \"$(id solis)\""
check "and how it was started, once each, without its first words" nap '"flags": \["--dangerously-skip-permissions", "--model", "opus", "--append-system-prompt", "Be brief, and \\"kind\\" \$\(id\)"\]' 'First words'
check "never a key: what held one is named and left out" nap '"without": \["--settings"\]' 'sk-ant|TOKEN'
check "what was typed and not sent is kept" nap '"draft": "And then a sentence .* because it goes on and on until the next one\\na second line"'
check "of a workspace with another pane only its own one goes" spaces2 '^[0-9]+ river 1 ' && check "the other one stays" panes2 "\"pane_id\":\"$(cat "$out/shell.pane")\"" "\"pane_id\":\"$(pane river)\""
check "a purrbot that keeps it awake hears of it when Claude Code has ended, before the pane goes" purr "sessions/$(id beacon)/keep \{\"sleep\":\"adhoc\"\} after 3"
grep -v "$(id beacon)" "$out/purr" > "$out/purr.others"; [ -s "$out/purr.others" ] && { echo "FAIL  a purrbot hears only of those it keeps"; n=$((n + 1)); } || echo "ok    a purrbot hears only of those it keeps"
check "one at work: one short question" sleep2 '^DOZE Kettle asks: It is at work\. Let it sleep anyway\?' && check "and it goes on working until the same press comes again" again '^DOZE Kettle sleeps' && check "then what it did is stopped first" heard2 "END $(id kettle)"
check "something in the background is asked about, too" two.lantern '^DOZE Lantern asks: It is at work' && check "and ends with the second press" two.lantern '^DOZE Lantern sleeps' && check "answered on its way out" heard2 "END $(id lantern)"
check "one that asks the person something" two.harbor '^DOZE Harbor asks: It asks you something' && check "sleeps with the second press" two.harbor '^DOZE Harbor sleeps'
check "one with a bot" two.ember '^DOZE Ember asks: Its bot goes offline\. Let it sleep anyway\?' && check "sleeps with the second press" two.ember '^DOZE Ember sleeps'
check "one that does not end stays as it was, and says so" sleep3 '^DOZE Tide trouble: Its program did not end' && check "nothing is written down of it" nap.tide '^none$' && check "and its field is empty" tide '^❯.Try'
check "those who sleep stand with nobody at work" sleep1 '^NAPS .*Solis@.*\| awake [0-9]+' && check "but in the last line of their list" sleep1.tree 'Button "1 asleep"'

# ── awake again ──
desk wake1 "naps;rouse=Solis;naps;rouse=River;rouse=Atlas;rouse=Compass"
who > "$out/who4"; spaces > "$out/spaces4"; screen solis > "$out/solis"; nap solis > "$out/nap2"; cp "$log" "$out/heard4"
check "after a new start of the app they are still known" wake1 '^NAPS .*Solis@'
check "a press wakes it" wake1 '^ROUSE Solis awake in [0-9.]+ s'
check "it is the same conversation, with its own flags" heard4 "START \\[\"--dangerously-skip-permissions\", \"--model\", \"opus\", \"--append-system-prompt\", \"Be brief, and \\\\\"kind\\\\\" \\\$\\(id\\)\", \"--resume\", \"$(id solis)\"\\] in .*/solis-oracle"
check "called as before, so that maw finds it, too" who4 " solis $(id solis) " && check "in a workspace of its old name, at its old place" spaces4 '^2 solis 1 '
check "nobody's focus moves" spaces4 '^1 home 1 focused'
check "what was typed stands in its prompt again, and was not sent" solis '^❯.And then a sentence' && check "with its second line" solis '^  a second line' && check "not sent" heard4 '.' 'SAID .* And then'
check "the note of its sleep is gone" nap2 '^none$'
check "one that had a neighbour goes back beside it" spaces4 '^[0-9]+ river 2 '
check "one in which nothing was said begins anew" heard4 "START \\[\\] in .*/compass-oracle" && check "and is awake" wake1 '^ROUSE Compass awake'
desk wake2 "rouse=Beacon/Good morning;wait=.3;naps;wait=5;naps"; cp "$log" "$out/heard5"
check "a word to it wakes it" wake2 '^NAPS .*Beacon@[^,]* waking' && check "and goes in when its prompt is there" heard5 "SAID $(id beacon | tail -c 5) Good morning"
check "the purrbot has its long run back" purr "sessions/$(id beacon)/keep \{\"sleep\":\"longrun\",\"hsession\":\"fern\",\"quietMin\":90\}"
touch "$r/orchard-oracle/.long" "$r/mosaic-oracle/.trust"
desk wake3 "rouse=Orchard;rouse=Mosaic;tree=$out/wake3.tree;trustit=yes;wait=.6;naps;rouse=Ember"; cp "$log" "$out/heard6"; who > "$out/who6"
check "of a long talk it takes all of it, not a summary" heard6 '^WHOLE 1' && check "and is awake" wake3 '^ROUSE Orchard awake'
check "whether files may be trusted only the person says" wake3 '^ROUSE Mosaic stands' && check "on its card" wake3.tree 'Claude Code asks whether it may trust' && check "after a yes it is awake" who6 "$(id mosaic)"
check "a bot comes up with its own launch script" heard6 '^LAUNCH 1' && check "and is awake" wake3 '^ROUSE Ember awake'

# ── somebody else ──
spaces | wc -l > "$out/many1"
python3 -I -c 'import pty,sys,os
os.chdir(sys.argv[1]); pty.spawn([sys.argv[2], "--resume", sys.argv[3]])' "$r/kettle-oracle" "$HOME/.local/bin/claude" "$(id kettle)" > /dev/null 2>&1 < <(sleep 30) & other=$!; disown; sleep 1.5
desk taken "rouse=Kettle;naps"; nap kettle > "$out/nap.kettle"; kill $other $(pgrep -f "claude --resume $(id kettle)") 2> /dev/null; other=
f="$(ls "$HOME"/.claude/projects/*/"$(id lantern)".jsonl)"; mv "$f" "$out/away"; desk lost "rouse=Lantern;naps"; mv "$out/away" "$f"
spaces | wc -l > "$out/many2"
check "one that another process has taken up is left alone, and it says so" taken '^ROUSE Kettle trouble: Another process has taken up this conversation\. Nothing was changed' && check "it sleeps on" nap.kettle '"session"'
check "one whose transcript is gone says that" lost '^ROUSE Lantern trouble: Its conversation is not on that computer any more'
cmp -s "$out/many1" "$out/many2" && echo "ok    and nothing was opened for either" || { echo "FAIL  and nothing was opened for either"; n=$((n + 1)); }
# by hand, and as `maw herdr wake` does it: a new conversation in its folder under its name. And a third one that is nobody's
p="$(h workspace create --cwd "$r/kettle-oracle" --label kettle --no-focus | field result.root_pane.pane_id)"; sleep 1; h pane run "$p" "claude --resume $(id kettle)" > /dev/null
p="$(h workspace create --cwd "$r/lantern-oracle" --label x --no-focus | field result.root_pane.pane_id)"; h agent start somebody --kind claude --pane "$p" > /dev/null
sleep 1.5; desk hand "wait=1;naps"; nap lantern > "$out/nap.lantern"
p="$(h workspace create --cwd "$r/lantern-oracle" --label lantern --no-focus | field result.root_pane.pane_id)"; h agent start lantern --kind claude --pane "$p" > /dev/null
sleep 1; desk maw "wait=1;naps"; nap lantern > "$out/nap.lantern2"
check "one that was woken by hand counts as awake at once" hand '^NAPS ' 'Kettle@' && check "another one in the same folder does not take its place" nap.lantern '"session"' && check "one that maw woke does, and its note goes" nap.lantern2 '^none$'

# ── many at once, and back ──
p="$(who | awk '$2 == "solis" { print $1 }')"; echo "$p" > "$out/solis.pane"; say solis "LONG again"; h agent prompt "$(who | awk '$2 == "river" { print $1 }')" "Hello" > /dev/null; sleep 0.5
m="$(hostname -s | tr '[:upper:]' '[:lower:]')"
desk many "many=$m;wait=.3;tree=$out/many.tree;ticks=Home;ticks=Solis;sleeps;wait=9;naps;undo;wait=8;naps"
awk '/^NAPS/{n++} n==1' "$out/many" > "$out/many.one"; awk '/^NAPS/{n++} n==2' "$out/many" > "$out/many.two"
check "a whole computer: those who are free have a tick, those at work, asking or with a bot none" many '^MANY .*\+River.*' '\+(Solis|Tide bot|Ember)' && check "and they say why" many '\-Solis works' && check "a bot stands there, too" many '\-Ember bot'
check "one press, how many and how much" many.tree 'Button "Let [0-9]+ sleep"' && check "nobody is asked again: who was ticked at work sleeps, too" many.one 'NAPS .*Solis@' 'Home@' && check "for a moment all of them can be had back" many.two '\| awake 1[0-9]'

# ── the commands, for an agent and for a hand in a terminal ──
export OC_NEXT_DESK_SOCK="$out/d.sock"; : > "$out/steps"; desk cmd "follow=$out/steps" & app=$!; for _ in $(seq 100); do [ -S "$OC_NEXT_DESK_SOCK" ] && break; sleep 0.1; done; sleep 2
tell() { (cd "$r/river-oracle" && "$exe" tell "$@" 2>&1); }
step() { echo "$1" >> "$out/steps"; sleep "${2:-1}"; }
tell list > "$out/list"; tell sleep solis > "$out/cmd1"; step "tree=$out/cmd1.tree"
CLAUDE_CODE_SESSION_ID="$(id river)" tell sleep > "$out/cmd2"; sleep 4; step naps; tell list > "$out/list2"
tell wake river "The gate is open" > "$out/cmd3"; tell wake river > "$out/cmd4"; tell wake nobody > "$out/cmd5"
sleep 9.5   # (the question comes back when the words that came between are gone)
step "press=Let it sleep" 5; step naps; step quit; wait $app; unset OC_NEXT_DESK_SOCK; cp "$log" "$out/heard7"
check "an agent may let itself sleep, when its turn is over" cmd2 '"said":"good night: river@' && check "and does" list2 '"asleep":\[\{[^]]*"oracle":"River"'
check "for somebody else the person is asked" cmd1 'the person is asked: solis@' && check "in the app" cmd1.tree 'wants Solis on .* to sleep' && check "and until then nothing happens" list2 '"oracle":"Solis","pinned":false,"state":"(working|free|finished)"'
check "waking is free, with words, which say whose they are" cmd3 'awake: river@.* and it has your words' && check "they arrive" heard7 "SAID $(id river | tail -c 5) \[[a-z0-9-]+: River, desk\] The gate is open"
check "who is awake is not woken" cmd4 'river@.* is awake' && check "nor who is not there" cmd5 'nobody is called nobody'
check "desk list says who sleeps" list '"asleep":[0-9]+'
check "a press gives the yes" cmd 'NAPS .*Solis@'

# ── a herdr that sees late that somebody has gone ──
# On a busy computer herdr still names an agent for a moment after it has ended. Here it always does so once: either by itself, or the answer before is given again when the first one without it is due
rm "$HOME/.local/bin/herdr"; cat > "$HOME/.local/bin/herdr" <<W
#!/bin/bash
case "\$*" in
  *"agent get"*) [ -e "$HOME/late" ] && { o="\$("$herdr" "\$@" 2>&1)"; c=\$?; f="$out/seen.\${!#}"
    case "\$o" in *'"agent_session":{'*) printf '%s\n' "\$o" > "\$f"; i="\$(printf %s "\$o" | sed -E 's/.*"agent_session":[{][^}]*"value":"([^"]*)".*/\1/')"; grep -qsF "END \$i" "$HOME/heard" && echo "\${!#}" >> "$out/stale";; *) [ -s "\$f" ] && { cat "\$f"; rm "\$f"; echo "\${!#}" >> "$out/stale"; exit 0; };; esac; printf '%s\n' "\$o"; exit \$c; };;
  *"pane read"*) [ -e "$HOME/dull" ] && sleep 0.6;;
  *"pane close"*) [ -e "$HOME/stuck" ] && { echo '{"error":{"code":"busy","message":"not now"}}'; exit 1; };;
esac
exec "$herdr" "\$@"
W
chmod +x "$HOME/.local/bin/herdr"
new linden; new maple; say linden "Good evening"; say maple "Good evening"
touch "$HOME/late"; desk late "doze=Linden;naps"; rm "$HOME/late"; h pane list > "$out/panes.late"; spaces > "$out/spaces.late"; desk late2 "rouse=Linden"; spaces > "$out/spaces.late2"
touch "$HOME/stuck"; desk stuck "doze=Maple;naps"; rm "$HOME/stuck"; nap maple > "$out/nap.maple"
grep -qx "$(pane linden)" "$out/stale" 2> /dev/null && echo "ok    herdr names one that has ended once more" || { echo "FAIL  herdr names one that has ended once more"; n=$((n + 1)); }
check "its pane goes all the same" late '^DOZE Linden sleeps' && check "and none is left over" panes.late . "\"pane_id\":\"$(pane linden)\"" && check "nor its workspace" spaces.late 'home' ' linden ' && check "awake again it has one pane, not two" spaces.late2 '^[0-9]+ linden 1 '
check "a pane that cannot be closed is told of" stuck '^NAPS .*TOLD Maple .*It sleeps, but its empty terminal stays open' && check "and it sleeps, and is written down" nap.maple '"session"'

# each look at the screen takes long, and Tide does not go: the app hears of it while it still listens
touch "$HOME/dull"; limit=170 desk dull "doze=Tide;naps"; rm "$HOME/dull"; nap tide > "$out/nap.dull"
check "one that does not end says so in time on a slow computer, too" dull '^DOZE Tide trouble: Its program did not end' && check "  and is not written down as asleep" nap.dull '^none$'

# ── what else stands in its space ──
# an empty shell goes with the last agent of a space, and what stood in it is kept; a pane in which something runs or is typed stays
split() { h pane split "$(pane "$1")" --direction "${3:-right}" --no-focus | field result.pane.pane_id > "$out/$2.pane"; sleep 1; }
into() { local p; p="$(pane "$1")"; shift; h pane run "$p" "$1" > /dev/null; sleep 0.8; }
new quarry; split quarry over; into over "echo 'Take it up again with: demo --go-on 42'; echo 'password=hunter2'"
new thicket; split thicket front; into front "sleep 901"; split thicket empty down
new meadow; split meadow behind; into behind "sleep 902 &"
new gully; split gully orphan; into orphan "(sleep 903 &)"
new marsh; split marsh typed; into typed "true"; h pane send-text "$(pane typed)" "echo all of it, 100%" > /dev/null
new cliff; split cliff wide; into wide "true"; h pane send-text "$(pane wide)" "echo $(printf 'word%.0s ' $(seq 50))\$" > /dev/null
mkdir -p "$r/brook-oracle"; new delta; h pane split "$(pane delta)" --direction right --cwd "$r/brook-oracle" --no-focus | field result.pane.pane_id > "$out/mate.pane"; split delta rest down; sleep 1; h agent start brook --kind claude --pane "$(pane mate)" --timeout 30000 | field result.agent.agent_session.value > "$out/mate.id"
for w in quarry thicket meadow gully marsh cliff delta; do say $w "Good evening $w"; done; h pane list > "$out/panes.b1"
desk beside1 "doze=Quarry;naps;doze=Thicket;naps;doze=Meadow;naps;doze=Gully;naps;doze=Marsh;naps;doze=Cliff;naps"; h pane list > "$out/panes.b2"; spaces > "$out/spaces.b2"; nap quarry > "$out/nap.quarry"
desk beside2 "doze=Delta;naps"; h pane list > "$out/panes.b3"; desk beside3 "doze=Brook;naps;rouse=Quarry"; spaces > "$out/spaces.b4"
stays() { check "$1" "$2" "\"pane_id\":\"$(pane "$3")\""; }; goes() { check "$1" "$2" '"pane_id"' "\"pane_id\":\"$(pane "$3")\""; }
stays "(the empty shell was there)" panes.b1 over; goes "an empty shell goes with the last one of its space" panes.b2 over; check "  and the space, too" spaces.b2 'home' ' quarry '; check "  without a word" beside1 '^NAPS .*TOLD Quarry sleeps$'
check "  its last lines are kept, how to take it up again among them" nap.quarry '"stood": \[.*"Take it up again with: demo --go-on 42"' && check "  but none that holds a key" nap.quarry '"stood"' 'hunter2'
stays "one in which something runs stays" panes.b2 front; goes "  and an empty one beside that goes all the same" panes.b2 empty; check "  the app says what runs there" beside1 'TOLD Thicket sleeps\. Beside it this still runs: sleep\.'
stays "one with something in the background stays" panes.b2 behind; check "  and is told of" beside1 'TOLD Meadow sleeps\. Beside it this still runs: sleep\.'; stays "  also when its shell has let go of it" panes.b2 orphan; check "  and that is told of" beside1 'TOLD Gully sleeps\. Beside it this still runs: sleep\.'
stays "one with words typed and not sent stays" panes.b2 typed; check "  and is told of" beside1 'TOLD Marsh sleeps\. A terminal beside it stays open\.'; stays "  also when they fill more than one row and end like a prompt" panes.b2 wide
stays "while another agent is in the space its empty shell stays" panes.b3 rest; stays "  and so does that agent" panes.b3 mate; goes "  (the one that sleeps went)" panes.b3 delta
check "and it goes with that one, and the space with it" spaces.b4 'home' ' delta '
check "awake again it has a space of its old name, with one pane" spaces.b4 '^[0-9]+ quarry 1 '

# ── the servers that one leaves behind ──
serving() { cat "$HOME/serves.$1" 2> /dev/null; }; port() { serving "$1" | cut -d' ' -f2; }; number() { serving "$1" | cut -d' ' -f1; }
up() { for _ in $(seq 60); do [ -s "$HOME/serves.$1" ] && return; sleep 0.1; done; echo "server $1 did not start" >&2; }
lives() { kill -0 "$(number "$1")" 2> /dev/null; }
is() { local w="$1"; shift; if "$@"; then echo "ok    $w"; else echo "FAIL  $w"; n=$((n + 1)); fi; }; gone() { ! lives "$1"; }
# of somebody whose pane had the number that the next one gets, and long gone
last="$(h workspace create --cwd "$r" --label guess --no-focus | field result.root_pane.pane_id)"; next="$(python3 -I -c 'import sys
d = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"; v = 0
for c in sys.argv[1][1:].split(":")[0]: v = v * 36 + d.index(c)
v += 1; o = ""
while v: o = d[v % 36] + o; v //= 36
print("w" + o + ":p1")' "$last")"
serve() { python3 "$HOME/server.py" "$@" > /dev/null 2>&1 < /dev/null & disown; }
HERDR_SESSION=fern HERDR_PANE_ID="$next" serve before; up before; sleep 1.2
new gale; new moss; say gale "SERVE plain"; say gale "SERVE good"; say gale "SERVE deaf deaf"; say gale "SERVE task inside"; say gale "SERVE tool tool"; say moss "SERVE theirs"; serve stranger; HERDR_SESSION=other HERDR_PANE_ID="$(pane gale)" serve elsewhere
for w in plain good deaf task tool theirs stranger elsewhere; do up $w; done; sleep 0.3
[ "$(pane gale)" = "$next" ] || echo "      (its pane is $(pane gale) and not $next: that a number may be given twice was not tried)"
desk serve0 "doubts=Gale;servers;tree=$out/serve0.tree;press=Cancel;wait=.3;naps"
is "after a no all of them run" lives good; is "  each" lives deaf
desk serve1 "doubts=Gale;servers=$(port good),$(port deaf);tree=$out/serve1.tree;wait=.4;press=Let it sleep;wait=.3;asleep;wait=.3;naps"
row="$(for w in plain good deaf task; do echo "$(number $w) $(port $w)"; done | sort -n | awk '{ printf "%s%s [A-Za-z0-9.]+", (NR > 1 ? ", " : ""), $2 }')"
is "(four servers of its own run)" [ "$(grep -o 'A-Za' <<< "$row" | wc -l | tr -d ' ')" = 4 ]
check "the question names the servers that it started, each with its port and its name, and none is ticked" serve0 "^SERVERS Gale $row\$"
check "in words that one can press" serve0.tree "Button \"End the server $(port good), [A-Za-z0-9.]+, too\"" && check "  under one line that says what they are" serve0.tree 'It still runs 4 servers' && check "one of somebody else, or of nobody, is not named" serve0.tree 'Gale' "$(port theirs)|$(port stranger)|$(port elsewhere)|$(port before)"
check "what Claude Code runs for itself is none" serve0.tree 'Gale' "$(port tool)" && check "and one that is still a task of it says that it may end by itself" serve0.tree "End the server $(port task), [A-Za-z0-9.]+, too, may end by itself"
check "nothing is told of how they were started" serve0.tree 'Gale' 'server\.py|SERVER_KEY|sk-ant' && check "  nor written down" serve0 'SERVERS' 'server\.py|SERVER_KEY|sk-ant'
check "it sleeps" serve1 '^NAPS .*Gale@'; is "the one that was ticked has ended" gone good; is "the one that was not runs on" lives plain
is "one that does not want to go is not made to" lives deaf; check "  and the person hears of it" serve1 "TOLD Gale sleeps\. A server did not end, it still runs: $(port deaf) "
for w in theirs stranger elsewhere before tool; do is "nobody touched the one called $w" lives $w; done
desk serve2 "doze=Moss;naps"; check "a yes without a tick ends nothing" serve2 '^DOZE Moss sleeps' && is "  it runs on" lives theirs
# what is sent to a computer to end one, by itself: a number that is another program by now is left alone
python3 -I - > "$out/ends.sh" <<'P'
import re
b = re.findall(r'#"""\n(.*?)\n *"""#', open("Sources/OracleCore/Reach/Servers.swift").read(), re.S)
print("exec perl -e '\n alarm 25; $| = 1;\n" + b[0] + "\n" + b[2].rsplit("'", 1)[0] + "' \"$@\"")
P
began="$(LC_ALL=C ps -o lstart= -p "$(number plain)" | awk '{ print $1 "_" $2 "_" $3 "_" $4 "_" $5 }')"; name="$(ps -o ucomm= -p "$(number plain)" | tr -d ' ')"; e() { bash "$out/ends.sh" "$(number plain)" "$@" >> "$out/ends"; }
e "Thu_Jan_1_00:00:01_2026" "$name" "$(port plain)"; e "$began" "other" "$(port plain)"; e "$began" "$name" 1; sleep 0.3
is "a number with another beginning, name or port is refused" [ "$(grep -c '^@@OTHER' "$out/ends")" = 3 ]; is "  and that program runs on" lives plain
e "$began" "$name" "$(port plain)"; is "the very same one ends" gone plain

# (the same question on made-up computers, in Thai)
OC_NEXT_DATA="$out/made" "$exe" --lang th --size 760x820 --limit 40 --do "settled;level=sessions;doubts=River;servers=4795;tree=$out/thai.tree;clings;wait=.4;press=ให้หลับ;wait=.3;asleep;wait=.3;naps" > "$out/thai" 2>&1
check "in Thai, too" thai.tree 'ยังเปิดเซิร์ฟเวอร์ค้างอยู่ ติ๊กตัวที่จะให้ปิดด้วย' && check "  and so it is told who did not end" thai 'TOLD River.* หลับแล้ว\. เซิร์ฟเวอร์ไม่ยอมปิด ยังเปิดอยู่: 4795 \(bun\)'

# ── the question about a channel of one's own (channel/DESIGN.md) ──
new harp --dangerously-load-development-channels plugin:gateway@oc-next; new flute --dangerously-load-development-channels plugin:other@oc-next; new viola --dangerously-load-development-channels plugin:gateway@oc-next
for w in harp flute viola; do say $w "Good evening $w"; done
# (viola was started with ours, and is asked about another one beside it)
echo plugin:gateway@oc-next > "$r/harp-oracle/.channel"; echo plugin:other@oc-next > "$r/flute-oracle/.channel"; echo plugin:gateway@oc-next, plugin:other@oc-next > "$r/viola-oracle/.channel"
desk channel "doze=Harp;doze=Harp;doze=Flute;doze=Flute;doze=Viola;doze=Viola;rouse=Harp;rouse=Flute;rouse=Viola;naps"; grep CHANNEL "$log" > "$out/pressed"
check "what Claude Code asks about our own channel is answered when one is woken" channel '^ROUSE Harp awake' && check "once, and with yes" pressed '^CHANNEL 0'
check "about any other channel only the person says" channel '^ROUSE Flute stands' && check "also when ours is only one of them" channel '^ROUSE Viola stands'
[ "$(wc -l < "$out/pressed")" -eq 1 ] && echo "ok    and nothing was pressed for those" || { echo "FAIL  and nothing was pressed for those"; n=$((n + 1)); }

# ── herdr away ──
desk last "doze=River;naps"; herdr session stop fern > /dev/null 2>&1; sleep 0.5; desk noteam "rouse=River;naps"
check "without its herdr session it says so" noteam '^ROUSE River trouble: The herdr of its team does not run' && check "and sleeps on" noteam '^NAPS .*River@'

# ── from a device, through the door of Oracle One (on made-up computers) ──
# Opens Oracle One with its door: door DATA PROGRAM STEPS. Each start has a port of its own, below those that the system gives to the connections of every program (from 49152 on a Mac, 32768 on
# Linux): one of these was somebody else's by the time Oracle One wanted it, and all that follows failed. It has to be this very program that listens there; else another port is tried
door() { local k who; for k in 1 2 3; do
    port="${PORT:-}"; PORT=; [ -n "$port" ] || port="$(python3 -I -c 'import random, socket
for _ in range(200):
    p, s = random.randrange(20000, 32000), socket.socket()
    try: s.bind(("", p)); print(p); break
    except OSError: pass
    finally: s.close()')"
    env ${1:+OC_NEXT_DATA="$1"} "$2" --lang en --size 1000x700 --limit 90 --door "$port" --do "$3" > "$out/mac" 2>&1 & app=$!
    for _ in $(seq 100); do curl -s -m 2 -o /dev/null "http://127.0.0.1:$port/one/door?n=1" && lsof -nP -a -p "$app" -iTCP:"$port" -sTCP:LISTEN > /dev/null 2>&1 && { sleep 2; return 0; }; sleep 0.1; done
    who="$(lsof -nP -iTCP:"$port" 2> /dev/null | awk 'NR == 2 { print $1, $2 }')"; echo "      (no door at port $port, which ${who:-nobody} has: another one)"; kill $app 2> /dev/null; wait $app 2> /dev/null
  done; echo "FAIL  Oracle One opens its door"; n=$((n + 1)); return 1; }
if [ -n "$one" ] && door "" "$one" "until=listed;wait=1;list;wait=60"; then
  OC_NEXT_DATA="$out/pad" "$exe" --lang en --size 760x820 --limit 80 --far "http://127.0.0.1:$port" --do "settled;wait=1.5;doze=River/studio;wait=1.5;naps;level=sessions;tree=$out/pad.tree;doze=Petkeeper;doze=Petkeeper;doze=Pigment;many=studio;wait=.5;ticks=Solis;rouse=River/Is it there now?;wait=1;naps;wait=.5;naps;wait=.5;naps;wait=.5;naps;wait=4.5;naps;talk;rouse=Petkeeper;wait=1.5;naps" > "$out/pad.txt" 2>&1
  kill $app 2> /dev/null; wait $app 2> /dev/null
  check "a device sees the servers, too" pad.txt '^SERVES River 4795 bun, 5173 node$'
  check "a device lets one sleep through the Mac" pad.txt '^DOZE River sleeps' && check "and sees it in the line of its team" pad.tree 'Button "1 asleep"'
  check "it is asked the same short question" pad.txt '^DOZE Petkeeper asks: It is at work' && check "also about a bot" pad.txt '^DOZE Pigment asks: Its bot goes offline'
  check "it sees who of a computer is free" pad.txt '^MANY .*Solis'
  # (what a device shows is a second or two behind the Mac: so it is looked at some times)
  check "a word from there wakes it" pad.txt '^NAPS .*River@studio/home waking' && check "goes in, and is answered" pad.txt 'I am at this computer, in home'
  check "and so does a press" pad.txt '^ROUSE Petkeeper awake'
  # the servers of one, over the door: seen, ticked, ended by the Mac; and what it did not name itself it does not end
  pad() { OC_NEXT_DATA="$out/$1" "$exe" --lang en --size 760x820 --limit 40 --far "http://127.0.0.1:$port" --do "settled;wait=1.5;$2" > "$out/$1.txt" 2>&1; }
  ask() { local word b="$(printf %s "$2" | shasum -a 256 | cut -d' ' -f1)"; word="$(curl -s "http://127.0.0.1:$port/one/door?n=1" | field word)"
    curl -s -m 20 -w ' %{http_code}\n' -H "X-Door-Body: $b" -H "Authorization: Door $word $(printf 'ask\n%s\nPOST\n%s\n%s' "$word" "$1" "$b" | openssl dgst -sha256 -hmac stage | sed 's/.* //')" --data-binary "$2" "http://127.0.0.1:$port$1"; }
  if door "$out/far" "$one" "until=listed;wait=50"; then
  pad pad2 "level=sessions;doubts=River;servers=4795;tree=$out/pad2.tree;wait=.4;press=Let it sleep;wait=.3;asleep;wait=2;naps;rouse=River;wait=2;doubts=River;servers"
  { ask /one/end '{"id":"00000000-0000-4000-8000-000000000005","servers":["4711@Thu_Dec_31_09:12:44_2026"]}'; ask /one/end '{"id":"nobody","servers":["1@x"]}'; } > "$out/refused"; kill $app 2> /dev/null; wait $app 2> /dev/null
  check "a device ticks one, and the Mac ends it" pad2.txt '^SERVERS River [+]4795 bun, 5173 node$' && check "  and it sleeps" pad2.txt '^NAPS .*River@.*TOLD River.* sleeps$' && check "  and wakes again" pad2.txt '^ROUSE River awake' && check "  the next question does not name it any more" pad2.txt '^SERVERS River 5173 node$'
  is "a Mac ends nothing that it has not named itself" [ "$(grep -c 'nobody was asked about that server.* 409$' "$out/refused")" = 2 ]
  fi
  if [ -x "$old" ] && rm -r "$out/far" && door "$out/far" "$old" "until=listed;wait=50"; then
    pad pad3 "doze=River/studio;wait=.5;naps"; kill $app 2> /dev/null; wait $app 2> /dev/null
    check "through an older Mac one sleeps as before, and no server is named" pad3.txt '^DOZE River sleeps' '^SERVES|trouble'
  fi
fi
grep -hE '^(DOZE|ROUSE) .* in ' "$out"/sleep1 "$out"/sleep2 "$out"/wake1 "$out"/wake3 | sed 's/asks: .* in/asks, in/' | sed 's/^/      /'
[ $n = 0 ] || { KEEP=1; tail -4 "$out/sleep1" "$out/wake1" | sed 's/^/      /'; }
echo "$n failed"
exit "$n"
