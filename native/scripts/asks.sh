#!/bin/bash
# Proves that Oracle One understands the Claude Code installed here: its questions, and pictures on their way to it. The real one, in herdr tabs
# of its own, with a small stand-in for the model behind it (scripts/real/asks.py): no account, nothing leaves this computer. Worth a run after
# every update of Claude Code or herdr. In a herdr pane, after `swift build --scratch-path .build-one --product OracleOne`:   scripts/asks.sh
# Six parts at the same time, about a minute; or one of them: scripts/asks.sh one|two|odd|clock|no|pictures (the checks of the others fail then).
set -uo pipefail
cd "$(dirname "$0")/.."
[ "${HERDR_ENV:-}" = 1 ] || { echo "this needs herdr: run it in one of its panes" >&2; exit 2; }
exe="${EXE:-.build-one/debug/OracleOne}"; out="$(mktemp -d)"; n=0
# (always the same folder: Claude Code remembers every folder it was told to trust)
home="${TMPDIR:-/tmp/}"; home="${home%/}/oc-next-asks-oracle"; mkdir -p "$home"; rm "$home/asked-first.txt" 2> /dev/null
port="$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')"
python3 -I scripts/real/asks.py "$port" "$out/heard" > "$out/model.log" 2>&1 & model=$!
trap '{ kill $model; wait $model; } 2> /dev/null; for t in $(cat "$out"/*.tab 2> /dev/null); do herdr tab close "$t" > /dev/null 2>&1; done' EXIT

# a Claude Code in a tab of its own; prints its session
start() { # NAME [MODE]
  local tab p now s
  tab="$(herdr tab create --workspace "$HERDR_WORKSPACE_ID" --cwd "$home" --no-focus)"
  jq -r .result.tab.tab_id <<< "$tab" > "$out/$1.tab"; p="$(jq -r .result.root_pane.pane_id <<< "$tab")"
  # (the shell has to be there first: what is typed before that is lost)
  herdr pane wait-output "$p" --regex '[❯$%#] *$' --timeout 15000 > /dev/null 2>&1; sleep 1.5
  herdr pane run "$p" "clear; env ANTHROPIC_BASE_URL=http://127.0.0.1:$port ANTHROPIC_AUTH_TOKEN=none CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1 claude --permission-mode ${2:-default}" > /dev/null
  # what it asks at its start: whether it may trust this folder (yes: it is empty, and was made here), and news (away with them)
  for _ in $(seq 60); do
    sleep 0.7; now="$(herdr pane read "$p" --source visible)"
    if grep -q '❯ Yes, I trust this folder' <<< "$now"; then herdr pane send-keys "$p" Enter > /dev/null; elif grep -q '❯ .*Yes, I accept' <<< "$now"; then herdr pane send-keys "$p" Enter > /dev/null
    elif grep -q '❯ .*No, exit' <<< "$now"; then herdr pane send-keys "$p" Down > /dev/null
    elif grep -q 'esc to close' <<< "$now"; then herdr pane send-keys "$p" Escape > /dev/null
    elif grep -q 'Claude Code v' <<< "$now" && grep -q '^❯' <<< "$now"; then break; fi
  done
  # in every other mode it would run a command without a question
  [ -n "${2:-}" ] || for _ in 1 2 3 4 5; do herdr pane read "$p" --source visible | grep -qE 'bypass permissions|accept edits|plan mode|auto mode' || break; herdr pane send-keys "$p" shift+tab > /dev/null; sleep 0.7; done
  for _ in $(seq 40); do s="$(herdr agent list | jq -r --arg p "$p" '.result.agents[] | select(.pane_id == $p) | .agent_session.value // empty')"; [ -n "$s" ] && break; sleep 0.5; done
  [ -n "$s" ] || { echo "Claude Code did not start:" >&2; herdr pane read "$p" --source visible | grep -v '^ *$' | tail -15 >&2; return 1; }
  echo "s:$s"
}
# only=…: real chats are in this list, too. The app ends rather than write into another one
say() { echo "only=$s;draft=$1;send;until=ask;only=$s;wait=0.5"; }
app() { mkdir -p "$out/$1.data"; echo '{"accounts":[],"purrbots":[],"asksHerdr":false}' > "$out/$1.data/places.json"; OC_NEXT_DATA="$out/$1.data" "$exe" --live --lang en --size 900x760 --limit 80 --do "until=listed;open=$s;wait=1.5;$2" > "$out/$1" 2>&1; }

one() {
  s="$(start one)" || return; echo "$s" > "$out/one.id"
  # (the very same question right after its answer would count as the old one for some seconds)
  app one "$(say ASK-ONE);choose=Green;wait=3.5;$(say ASK-MANY);list;boxes=Apple,Durian+Rambutan;wait=4;dump;$(say ASK-ONE);choose=Type something+Orange, at night;wait=4;$(say ASK-RUN);choose=Yes;until=here=Bash completed"
}
two() {
  s="$(start two)" || return
  # (what is answered goes at once, and the next question comes as soon as it is read)
  next="wait=0.5;until=ask;wait=0.4;only=$s"
  app two "$(say ASK-TWO);choose=Blue;$next;choose=Mango;$next;choose=Submit;wait=5;$(say ASK-MIX);boxes=Mango;$next;choose=Red;$next;choose=Submit;until=here=\"Red\";dump"
}
# a question that counts down to a no, second by second: the answer is for the same question all the same
clock() {
  s="$(start clock bypassPermissions)" || return
  app clock "$(say ASK-CLOCK);wait=3;dump;choose=Yes;wait=6;dump"
}
# the same, and a no: the cursor has to go there first, and a Return right behind an arrow is not heard while it counts
no() {
  s="$(start no bypassPermissions)" || return
  app no "$(say ASK-CLOCK);choose=No;wait=4;list;dump"
  echo "$s" > "$out/no.id"
}
# descriptions that begin with a number, or with the words of the keys: what is chosen is what is sent
odd() {
  s="$(start odd)" || return
  app odd "$(say ASK-NUMBERS);dump;choose=2. long;wait=4;$(say ASK-NUMBOX);dump;boxes=2. many,Neither;wait=4;dump"
}
# a photo, a screenshot so heavy that a Return right after it is lost, and one more while the answer to another message is on its way
pictures() {
  s="$(start pictures)" || return
  python3 -I - "$out" << 'P'
import random, struct, sys, zlib
random.seed(4)
def png(name, w, h, wild):
    rows = b"".join(b"\0" + (random.randbytes(w * 3) if wild else bytes(3 * w)) for _ in range(h))
    part = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    open(f"{sys.argv[1]}/{name}.png", "wb").write(b"\x89PNG\r\n\x1a\n" + part(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + part(b"IDAT", zlib.compress(rows, 1)) + part(b"IEND", b""))
png("asks-small", 640, 400, False); png("asks-heavy", 1900, 1300, True)
P
  sips -s format jpeg "$out/asks-small.png" --out "$out/asks-photo.jpg" > /dev/null
  app pictures "only=$s;file=$out/asks-photo.jpg;wait=0.8;draft=Look at this;send;until=here=I see 1;only=$s;file=$out/asks-heavy.png;file=$out/asks-small.png;wait=2;draft=Heavy ones;send;until=here=I see 2;only=$s;draft=SLOW, please;send;wait=1.5;only=$s;file=$out/asks-photo.jpg;wait=0.8;draft=Meanwhile;send;wait=12;dump"
  # from the transcript alone, as another device sees it
  app again "wait=1;dump;pictures"
  # what the app kept of them
  mv "$HOME"/.cache/oc-next/sent/*-asks-* "$out/" 2> /dev/null
}
runs=""; for part in ${*:-one two odd clock no pictures}; do $part & runs="$runs $!"; done; wait $runs

check() { if grep -Eq -- "$3" "$2" 2> /dev/null; then echo "ok    $1"; else echo "FAIL  $1"; n=$((n + 1)); fi; }
echo "$(claude --version 2> /dev/null), $(herdr --version 2> /dev/null | head -1)"
check "one answer" "$out/heard" 'colour do you like\?"="Green"'
check "words of one's own" "$out/heard" '"="Orange, at night"'
check "a question with boxes is noticed, though herdr says done" "$out/one" "ROW $(cat "$out/one.id" 2> /dev/null || echo none) .*needsYou .*asks=1"
check "several answers and words of one's own" "$out/heard" 'fruits do you like\?"="Apple, Durian, Rambutan"'
check "two questions, one after the other" "$out/heard" 'colour do you like\?"="Blue".*fruit do you like\?"="Mango"'
check "boxes, and then a second question" "$out/heard" 'fruits do you like\?"="Mango".*colour do you like\?"="Red"'
[ -f "$home/asked-first.txt" ] && echo made > "$out/made"
check "a command runs after a yes" "$out/made" made
check "a question that counts down takes its answer" "$out/heard" 'HEARD === counted'
check "and its no: nothing ran, and it does not ask any more" "$out/no" "ROW $(cat "$out/no.id" 2> /dev/null || echo none) .*asks=0"
check "a description that looks like a choice is none: the one that was chosen is sent" "$out/heard" 'want to confirm\?"="2\. long"'
check "also with boxes" "$out/heard" 'long one"="2\. many, Neither"'
check "a picture arrives as a picture, with its words" "$out/heard" '^SAW 1 image/jpeg .*Look at this'
check "heavy ones, too: a Return that came too early is pressed again" "$out/heard" '^SAW 2 .*Heavy ones'
check "and one that is sent while it works waits in line" "$out/heard" '^SAW 1 image/jpeg .*Meanwhile'
check "the chat has them, without Claude Code's own marks" "$out/again" 'me sent files=2 .*\] Heavy ones'
check "and shows them out of the transcript" "$out/again" 'PICTURE image 640 x 400 from=the transcript'
echo "$n failed, $out"
exit "$n"
