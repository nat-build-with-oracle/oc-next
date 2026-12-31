#!/bin/bash
# A device asks for a chat only when there is a reason to: the line that is open anyway tells when one has grown (Watch.isDue), and every question more keeps the radio of a phone's line awake for ten seconds.
# One made-up Mac (scripts/battery/world.py: 80 sessions, ten at work), and Oracle Desk five times beside each other as a device of it, each behind a proxy that counts (scripts/battery/line.py).
#   for p in OracleOne OracleDesk; do swift build -c release --scratch-path .build-release --product $p; done; scripts/quiet.sh
# Two minutes and a half. PORT and the next six are used. Ends with the number of failures
set -uo pipefail; cd "$(dirname "$0")/.."
one="${ONE:-.build-release/release/OracleOne}"; desk="${EXE:-.build-release/release/OracleDesk}"; port="${PORT:-4930}"; s="${SECONDS_EACH:-40}"; bad=0; all=()
[ -x "$one" ] && [ -x "$desk" ] || { sed -n 4p "$0"; exit 2; }
o="$(mktemp -d)"; home="$o/home"; bin="$home/.local/bin"; mkdir -p "$bin" "$o/mac"
quit() { kill "${all[@]}" 2> /dev/null; wait 2> /dev/null; }
trap quit EXIT; trap 'exit 130' INT TERM
check() { if [ "$2" = yes ]; then echo "ok    $1"; else echo "FAIL  $1"; bad=$((bad + 1)); fi; }
cat > "$bin/herdr" <<'H'
#!/bin/sh
case "$*" in "session list") printf 'home running\nstudio running\nriver running\n' ;; "machine list --json") echo '[]' ;; *"agent list") cat "$HOME/$2.json" ;; *read*) echo "the harbour lamps are counted" ;; *) exit 1 ;; esac
H
chmod +x "$bin/herdr"; echo '{"key":"stage","isOn":true}' > "$o/mac/door.json"
python3 -I scripts/battery/world.py "$home" 400 37,38,39,41 & all+=($!)
for _ in $(seq 100); do [ -f "$home/ready" ] && break; sleep 0.2; done
env HOME="$home" PATH="$bin:$PATH" OC_NEXT_DATA="$o/mac" OC_NEXT_CONTACTS="$o/none" "$one" --lang en --limit 300 --live --size 900x700 --door "$port" --do "until=listed;note=there;wait=290" > "$o/mac.log" 2>&1 & all+=($!)
for _ in $(seq 150); do grep -q '^NOTE there' "$o/mac.log" && break; sleep 0.2; done
: > "$home/go"; n=0
device() { # NAME, THRIFT, STEPS
  n=$((n + 1)); python3 -I scripts/battery/line.py $((port + n)) "$port" "$o/$1.line" & all+=($!)
  env HOME="$home" PATH="$bin:$PATH" OC_NEXT_DATA="$o/$1" OC_NEXT_CONTACTS="$o/none" OC_NEXT_THRIFT="$2" "$desk" --lang en --size 1300x900 --limit 240 --plugins none --far "http://127.0.0.1:$((port + n))" --do "wait=1;settled;$3;looked=on;note=there;wait=$((s + 80));tree=$o/$1.tree;note=end;wait=60" > "$o/$1.log" 2>&1 & all+=($!)
}
# (80 sessions have 44 names: only 37 to 44 are there once)
device rests off "watch=Lamp39"
device faces off "watch=Lamp37;stand=small;watch=Lamp38;stand=small;watch=Lamp39;stand=small"
device works on "watch=Lamp41"
device along off "watch=Lamp41"
device screen on "watch=Lamp39;screen"
for d in rests faces works along screen; do for _ in $(seq 150); do grep -q '^NOTE there' "$o/$d.log" && break; sleep 0.2; done; done
sleep 8; from=$(date +%s); sleep "$s"; to=$(date +%s)
asks() { awk -v a="$from" -v b="$to" -v w="$2" '$1 >= a && $1 < b && $4 == w { n += $5 } END { printf "%.1f", n * 60 / (b - a) }' "$o/$1.line"; }
few() { # WHAT, DEVICE, WHICH, at most a minute
  local n; n="$(asks "$2" "$3")"; check "$1: $n questions a minute, at most $4" "$(awk -v n="$n" -v m="$4" 'BEGIN { print (n <= m ? "yes" : "no") }')"; }
few "a chat at rest is open" rests /one/talk 6
few "three faces stand at the side" faces /one/talk 9
few "a chat at work is open, on a phone's line" works /one/talk 11
few "its terminal in the place of a chat at rest, on a phone's line" screen /one/screen 9
few "  and the chat behind it" screen /one/talk 6
m="$(asks along /one/talk)"; check "who reads along in Wi-Fi is asked for as before: $m a minute, at least 20" "$(awk -v n="$m" 'BEGIN { print (n >= 20 ? "yes" : "no") }')"
# and nothing is missed: a chat at rest gets three words, 12 seconds apart, and is asked for after each; the last one stands on its card
f="$(echo "$home"/.claude/projects/*/00000000-0000-4000-8000-000000000039.jsonl)"; times=()
for i in 1 2 3; do
  python3 -I - "$f" $i <<'P'
import json, sys, time
# (written as Claude Code does, without spaces: the reader looks for that)
t = time.strftime("%Y-%m-%dT%H:%M:%S.000Z", time.gmtime())
open(sys.argv[1], "a").write(json.dumps(dict(type="assistant", uuid="new-" + sys.argv[2], timestamp=t, message=dict(role="assistant", content=[dict(type="text", text="Ferry " + sys.argv[2] + " has come in.")])), separators=(",", ":")) + "\n")
P
  at="$(python3 -c 'import time; print(time.time())')"; sleep 12
  times+=("$(awk -v a="$at" '$1 > a && $1 < a + 12 && $4 == "/one/talk" && $5 > 0 { printf "%.1f", $1 - a; exit }' "$o/rests.line")")
done
check "a chat at rest that gets a word is asked for within 12 s, three of three (after ${times[0]:-?}, ${times[1]:-?} and ${times[2]:-?} s)" "$([ -n "${times[0]}" ] && [ -n "${times[1]}" ] && [ -n "${times[2]}" ] && echo yes)"
for _ in $(seq 250); do grep -q '^NOTE end' "$o/rests.log" && break; sleep 0.2; done
check "and the last word stands on its card" "$(grep -q 'Ferry 3 has come in' "$o/rests.tree" && echo yes || echo no)"
g="$(python3 -I - "$home" "$from" <<'P'
import datetime, glob, json, sys
at = [datetime.datetime.fromisoformat(json.loads(l)["timestamp"].replace("Z", "+00:00")).timestamp() for l in open(glob.glob(sys.argv[1] + "/.claude/projects/*/00000000-0000-4000-8000-000000000041.jsonl")[0])]
print(sum(t > float(sys.argv[2]) for t in set(at)))
P
)"; m="$(awk -v a="$from" '$1 >= a && $4 == "/one/talk" { n += $5 } END { print n + 0 }' "$o/works.line")"
check "the chat at work goes on being read there: it grew $g times and was asked for $m times" "$([ "$g" -gt 0 ] && [ "$m" -gt 0 ] && echo yes)"
for d in rests faces works along screen; do echo "      $d: the line wakes $(python3 -I scripts/battery/line.py sum "$o/$d.line" "$from" "$to" | cut -d' ' -f1) times a minute"; done
[ $bad = 0 ] && echo "all of it" || echo "$bad failed, $o"; exit $bad
