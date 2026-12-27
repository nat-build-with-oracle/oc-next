#!/bin/bash
# Proves that Oracle One understands the questions of the Claude Code installed here: the real one, in a herdr tab of its own, with a small
# stand-in for the model behind it (scripts/real/asks.py): no account, nothing leaves this computer. Worth a run after every update of Claude
# Code or herdr. In a herdr pane, after `swift build --scratch-path .build-one --product OracleOne`:   scripts/asks.sh
set -uo pipefail
cd "$(dirname "$0")/.."
[ "${HERDR_ENV:-}" = 1 ] || { echo "this needs herdr: run it in one of its panes" >&2; exit 2; }
exe="${EXE:-.build-one/debug/OracleOne}"; out="$(mktemp -d)"; n=0
# (always the same folder: Claude Code remembers every folder it was told to trust)
home="${TMPDIR:-/tmp/}"; home="${home%/}/oc-next-asks-oracle"; mkdir -p "$home" "$out/data"
port="$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')"
python3 -I scripts/real/asks.py "$port" "$out/heard" > "$out/model.log" 2>&1 & model=$!
tab="$(herdr tab create --workspace "$HERDR_WORKSPACE_ID" --cwd "$home" --no-focus)"
t="$(jq -r .result.tab.tab_id <<< "$tab")"; p="$(jq -r .result.root_pane.pane_id <<< "$tab")"
trap '{ kill $model; wait $model; } 2> /dev/null; herdr tab close "$t" > /dev/null 2>&1' EXIT
# (the shell has to be there first: what is typed before that is lost)
herdr pane wait-output "$p" --regex '[❯$%#] *$' --timeout 15000 > /dev/null 2>&1; sleep 1.5
herdr pane run "$p" "clear; env ANTHROPIC_BASE_URL=http://127.0.0.1:$port ANTHROPIC_AUTH_TOKEN=none CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1 claude --permission-mode default" > /dev/null
# what it asks at its start: whether it may trust this folder (yes: it is empty, and was made here), and news (away with them)
for _ in $(seq 60); do
  sleep 0.7; now="$(herdr pane read "$p" --source visible)"
  if grep -q '❯ Yes, I trust this folder' <<< "$now"; then herdr pane send-keys "$p" Enter > /dev/null; elif grep -q '❯ No, exit' <<< "$now"; then herdr pane send-keys "$p" Down > /dev/null
  elif grep -q 'esc to close' <<< "$now"; then herdr pane send-keys "$p" Escape > /dev/null
  elif grep -q 'Claude Code v' <<< "$now" && grep -q '^❯' <<< "$now"; then break; fi
done
# in every other mode it would run a command without a question
for _ in 1 2 3 4 5; do herdr pane read "$p" --source visible | grep -qE 'bypass permissions|accept edits|plan mode|auto mode' || break; herdr pane send-keys "$p" shift+tab > /dev/null; sleep 0.7; done
id() { herdr agent list | jq -r --arg p "$p" '.result.agents[] | select(.pane_id == $p) | .agent_session.value // empty'; }
for _ in $(seq 40); do [ -n "$(id)" ] && break; sleep 0.5; done
s="s:$(id)"; [ "$s" != s: ] || { echo "Claude Code did not start:" >&2; herdr pane read "$p" --source visible | grep -v '^ *$' | tail -15 >&2; exit 2; }
echo '{"accounts":[],"purrbots":[],"asksHerdr":false}' > "$out/data/places.json"
# only=…: real chats are in this list, too. The app ends rather than write into another one
say() { echo "only=$s;draft=$1;send;until=ask;only=$s;wait=0.5"; }
rm "$home/asked-first.txt" 2> /dev/null
steps="until=listed;open=$s;wait=1.5;$(say ASK-ONE);choose=Green;wait=5"
steps="$steps;$(say ASK-ONE);choose=Type something+Orange, at night;wait=5"
steps="$steps;$(say ASK-MANY);list;boxes=Apple,Durian+Rambutan;wait=5"
steps="$steps;$(say ASK-TWO);choose=Blue;wait=4;only=$s;choose=Mango;wait=4;only=$s;choose=Submit;wait=5"
steps="$steps;$(say ASK-MIX);boxes=Mango;wait=5;only=$s;choose=Red;wait=4;only=$s;choose=Submit;wait=5"
steps="$steps;$(say ASK-RUN);choose=Yes;wait=4;dump"
OC_NEXT_DATA="$out/data" "$exe" --live --lang en --size 900x760 --limit 120 --do "$steps" > "$out/app" 2>&1
check() { if grep -Eq -- "$3" "$2" 2> /dev/null; then echo "ok    $1"; else echo "FAIL  $1"; n=$((n + 1)); fi; }
echo "$(claude --version 2> /dev/null), $(herdr --version 2> /dev/null | head -1)"
check "one answer" "$out/heard" 'colour do you like\?"="Green"'
check "words of one's own" "$out/heard" '"="Orange, at night"'
check "a question with boxes is noticed, though herdr says done" "$out/app" "ROW $s .*needsYou .*asks=1"
check "several answers and words of one's own" "$out/heard" 'fruits do you like\?"="Apple, Durian, Rambutan"'
check "two questions, one after the other" "$out/heard" 'colour do you like\?"="Blue".*fruit do you like\?"="Mango"'
check "boxes, and then a second question" "$out/heard" 'fruits do you like\?"="Mango".*colour do you like\?"="Red"'
[ -f "$home/asked-first.txt" ] && echo made > "$out/made"
check "a command runs after a yes" "$out/made" made
echo "$n failed, $out"
exit "$n"
