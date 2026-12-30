#!/bin/bash
# What Oracle One and Oracle Desk take while nobody touches them and everybody works: the optimised apps, their real scripts, and an account made up for
# this (scripts/battery/world.py: 80 sessions, ten of them writing all the time). Nothing is seen of it, and nothing real is read. Three minutes and a half.
#   for p in OracleOne OracleDesk; do swift build -c release --scratch-path .build-release --product $p; done; scripts/battery.sh [DEVICE]
# With a simulator's name also the iPad's Oracle Desk (scripts/ios.sh build desk): what it takes, and what the system draws for it. PORT and the one above it are used,
# and CHAT=1 opens a chat at work in the place of one at rest (then One may take more).
# (The iPad opens on its first page: it remembers the last one, and on the page of apps no ring turns.)
# It counts processor time, instructions, wake-ups and energy, never the clock: the Mac may be busy with other things. Then macOS puts an app on a slow core, and the
# same work takes twice or three times the processor time: so % and mW are only held against an app that also carries out more instructions than it may (.steps).
# Ends with the number of budgets that were passed.
set -uo pipefail
cd "$(dirname "$0")/.."

# ── the budget: name, at most, and what of ──
budget='
one.steps      180   million instructions a second, Oracle One: a chat, the tree and the details open
one.cpu        3     % of a core
one.wakes      10    times a second it wakes the processor
one.mw         110   mW
one.runs       60    scripts a minute: looks, and readings of transcripts
one.read       3     MB a minute that they hand to it
one.kids       9     % of a core, these scripts
desk.steps     60    million instructions a second, Oracle Desk: its first page
desk.cpu       3     % of a core
desk.wakes     5     times a second
desk.mw        110   mW
desk.runs      20    scripts a minute
desk.kids      7     % of a core, these scripts
door.steps     250   million instructions a second, Oracle One while a device on a phone line reads a chat at work
door.cpu       3     % of a core
door.wakes     12    times a minute the line to that device wakes
door.asks      18    requests a minute from it
pad.app        60    million instructions a second, Oracle Desk on the iPad
pad.draws      140   million instructions a second, the system that draws its first page, with the rings of those at work
'
one="${ONE:-.build-release/release/OracleOne}"; desk="${DESK:-.build-release/release/OracleDesk}"; port="${PORT:-4880}"; s="${SECONDS_AT_REST:-60}"
[ -x "$one" ] && [ -x "$desk" ] || { sed -n 4p "$0"; exit 2; }
out="$(mktemp -d)" || exit 2; home="$out/home"; bin="$home/.local/bin"; mkdir -p "$bin" "$out/data" "$out/pad"; all=()
quit() { kill "${all[@]}" 2> /dev/null; wait 2> /dev/null; [ -n "${KEEP:-}" ] && echo "kept: $out" || rm -r "$out"; }
trap quit EXIT; trap 'exit 130' INT TERM
cc -O2 -o "$bin/energy" scripts/battery/energy.c || exit 2
# (the apps look for herdr and perl here first. That perl counts what it hands over)
cp "$bin/energy" "$bin/perl"; energy="$bin/energy"
cat > "$bin/herdr" <<'H'
#!/bin/sh
case "$*" in "session list") printf 'home running\nstudio running\nriver running\n' ;; "machine list --json") echo '[]' ;; *"agent list") cat "$HOME/$2.json" ;; *) exit 1 ;; esac
H
chmod +x "$bin/herdr"
echo '{"key":"stage","isOn":true}' > "$out/data/door.json"
python3 -I scripts/battery/world.py "$home" $((s * 3 + 300)) & all+=($!)
for _ in $(seq 300); do [ -f "$home/ready" ] && break; sleep 0.2; done
chat() { printf 's:00000000-0000-4000-8000-%012d' "$1"; }
# name, program, steps, more: an app in that home, for as long as this runs
begin() {
  local name="$1" exe="$2" steps="$3"; shift 3
  env HOME="$home" PATH="$bin:$PATH" COUNTS="$out/$name.runs" OC_NEXT_DATA="${data:-$out/data}" OC_NEXT_CONTACTS="$out/none" "$exe" --lang en --limit $((s * 3 + 240)) "$@" --do "$steps;note=there;wait=900" > "$out/$name.log" 2>&1 & last=$!; all+=($!)
}
there() { for _ in $(seq 300); do grep -q '^NOTE there' "$out/$1.log" && return; kill -0 "$2" 2> /dev/null || break; sleep 0.2; done; echo "FAIL  $1 did not begin:"; tail -5 "$out/$1.log"; exit 1; }
# name PID, from a line of `energy`; and what its scripts did meanwhile
took() { awk -v n="$1" '{ print n ".cpu", $2; print n ".steps", $3; print n ".wakes", $4; print n ".mw", $5; print n ".mb", $6; print n ".kids", $7 }' <<< "$2" >> "$out/took"
  [ ! -f "$out/$1.runs" ] || awk -v n="$1" -v s="$s" '{ r++; b += $3 } END { printf "%s.runs %.1f\n%s.read %.2f\n", n, r / s * 60, n, b / s * 60 / 1e6 }' "$out/$1.runs" >> "$out/took"; }

begin one "$one" "until=listed;press=Tree;wait=.6;open=$(chat "${CHAT:-2}");panel=details;wait=3" --live --size 1240x900 --door "$port"; o=$last
begin desk "$desk" "settled;wait=3" --live --size 1000x900; d=$last
there one $o; there desk $d; : > "$home/go"
# (at the start everything is read once; then it comes to rest)
sleep 40; : > "$out/one.runs"; : > "$out/desk.runs"
e="$("$energy" "$s" $o $d)"; took one "$(sed -n 1p <<< "$e")"; took desk "$(sed -n 2p <<< "$e")"
kill $d

[ "$(lsof -nP -t -iTCP:"$port" -sTCP:LISTEN)" = "$o" ] || { echo "FAIL  the door is not open at $port"; exit 1; }
python3 -I scripts/battery/line.py $((port + 1)) "$port" "$out/line" & all+=($!)
sleep 1
data="$out/pad" OC_NEXT_THRIFT=on begin device "$one" "until=listed;open=$(chat 1);wait=3" --size 700x900 --far "http://127.0.0.1:$((port + 1))"; p=$last
there device $p; sleep 15; : > "$out/one.runs"
from=$(date +%s); e="$("$energy" "$s" $o $p)"; took door "$(sed -n 1p <<< "$e")"; took device "$(sed -n 2p <<< "$e")" 2> /dev/null
read -r w a k <<< "$(python3 -I scripts/battery/line.py sum "$out/line" "$from" $((from + s)))"
sed -i '' '/^door\.wakes/d' "$out/took"; printf 'door.wakes %s\ndoor.asks %s\ndoor.kb %s\n' "$w" "$a" "$k" >> "$out/took"
kill $p

if [ $# -gt 0 ]; then
  ENERGY="$energy" scripts/ios.sh idle desk "$1" --lang en --server "http://127.0.0.1:$port/?pair=stage" --do "settled;level=teams;wait=900" | tee "$out/pad.log"
  awk '/^energy / { print ($2 == "app" ? "pad.app" : "pad.draws"), $5 }' "$out/pad.log" >> "$out/took"
  grep -q '^pad.draws' "$out/took" || echo "pad.draws 999999" >> "$out/took"
fi

awk '
  NR == FNR { got[$1] = $2; next }
  NF > 2 { n = $1; most = $2; if (n == "one.runs" && got[n] + 0 < 30 || n == "desk.runs" && got[n] + 0 < 8 || n ~ /^(one|desk|door)\.steps$/ && got[n] + 0 < 5) { print "FAIL  " n, got[n] + 0, "  that is an app which does nothing, or is gone"; fails++ } $1 = $2 = ""; if (!(n in got)) next; split(n, p, "."); bad = got[n] + 0 > most + 0
    if (p[2] == "steps") many[p[1]] = bad; slow = bad && p[2] ~ /^(cpu|mw)$/ && !many[p[1]]
    fails += bad && !slow; printf "%s  %-11s %8s   at most %-5s%s%s\n", slow ? "slow" : bad ? "FAIL" : "ok  ", n, got[n], most, $0, slow ? " (a busy Mac: no more work than it may)" : "" }
  END {
    printf "      memory One %s MB, Desk %s MB · over the door %s kB a minute\n", got["one.mb"], got["desk.mb"], got["door.kb"]
    print fails + 0 " over the budget"; exit fails > 99 ? 99 : fails }' "$out/took" - <<< "$budget"
