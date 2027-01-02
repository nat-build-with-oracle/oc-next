#!/bin/bash
# Proves a chat that is shared with a friend, from the link to the last word: the checks of the ground, then two processes of the apps' own code over the real server
# (../signal, in Bun, on this computer) and the real WebRTC of WebKit. No window, no network, nobody's chat.
#   swift build --product ShareTry && scripts/share.sh [NAME…]      without names all of it, five minutes; "real" is one more. Ends with the number of failures
set -uo pipefail
cd "$(dirname "$0")/.."
exe="$(cd "$(dirname "${TRY:-${BIN:-.build/debug}/ShareTry}")" && pwd)/ShareTry"; signal="$(cd ../signal && pwd)/signal.ts"; bun="$(command -v bun || ls ~/.bun/bin/bun /opt/homebrew/bin/bun 2>/dev/null | head -1)"
out="$(mktemp -d)"; export OC_NEXT_STUN="${OC_NEXT_STUN-}"
free() { "$bun" -e 'const s = Bun.serve({ port: 0, hostname: "127.0.0.1", fetch: () => new Response() }); console.log(s.port); s.stop(true)'; }
# ── one share: a folder of its own ($d), a server ($port), and who takes part, each with a pipe to speak into ──
serves() { KNOCKS=9000 "$bun" "$signal" "$port" > "$d/server" 2>&1 & echo $! > "$d/server.pid"; for _ in $(seq 100); do curl -s -o /dev/null "http://127.0.0.1:$port/health" && return; sleep 0.05; done; }
starts() { # NAME arguments…
  local n="$1"; shift; mkfifo "$d/$n.in"; "$exe" "$@" < "$d/$n.in" > "$d/$n" 2> "$d/$n.at" & echo $! > "$d/$n.pid"; sleep 300 > "$d/$n.in" & echo $! >> "$d/holds"; }
says() { printf '%s\n' "$2" > "$d/$1.in"; }
sees() { # NAME PATTERN [seconds] [how many]: waits until it has printed that
  for _ in $(seq $((${3:-20} * 20))); do [ "$(grep -cE -- "$2" "$d/$1" 2>/dev/null)" -ge "${4:-1}" ] && return 0; sleep 0.05; done; echo "$1 never said $2 (${4:-1})" >> "$d/vain"; return 1; }
hosts() { OC_NEXT_SHARE="http://127.0.0.1:$port" starts "${1:-host}" --host "${@:2}"; sees "${1:-host}" '^LINK '; }
# (the friend's side is told of no server, but of a wrong one: it goes by the link)
visits() { OC_NEXT_SHARE="http://127.0.0.1:9" starts "${1:-kim}" --friend "$(sed -n 's/^LINK //p' "$d/${2:-host}")" "${@:3}"; }
code() { sees "$1" '^CODE ' && sed -n 's/^CODE //p' "$d/$1" | tail -1; }
together() { hosts host "$@"; visits kim host "$@"; says host "code $(code kim)"; sees kim '^HERE'; }
direct() { sees kim '^HERE direct' && sees host '^HERE direct'; }
# seconds between two lines (each the last one that fits)
apart() { awk -v a="$2" -v b="$4" 'FNR == NR { if ($0 ~ a) x = $1; next } $0 ~ b && $1 >= x && !y { y = $1 } END { printf "%.2f", y - x }' "$d/$1.at" "$d/$3.at"; }
kills() { kill "-${2:-TERM}" "$(cat "$d/$1.pid")" 2>/dev/null; }
ends() { for f in "$d"/*.pid; do kill -CONT "$(cat "$f")" 2>/dev/null; kill "$(cat "$f")" 2>/dev/null; done; [ -f "$d/holds" ] && kill $(cat "$d/holds") 2>/dev/null; wait 2>/dev/null; }
check() { # what, file, pattern[, what must not be there]
  if grep -Eq -- "$3" "$d/$2" 2>/dev/null && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" "$d/$2"; }; then echo "ok    $1"; else echo "FAIL  $1   (wanted $3${4:+, not $4})"; tail -8 "$d/$2" | cut -c1-150 | sed 's/^/        /'; fi; }
rows() { # every message once, and in their order: NAME "number" LAST
  grep -oE "^ROW (host|oracle): $2 [0-9]+" "$d/$1" | awk '{ print $NF }' > "$d/$1.rows"; seq "$3" | cmp -s - "$d/$1.rows" && echo whole > "$d/$1.whole" || echo "not whole: $(wc -l < "$d/$1.rows") rows" > "$d/$1.whole"; }

way() {
  hosts; OC_NEXT_SHARE= visits stranger; sees host '^KNOCKS 1'; visits kim; sees host '^KNOCKS 2'
  says host "code $(code kim)"; says host "say Hello Kim"; direct; says host "answer The sun is out"; sees kim '^ROW oracle: The sun'
  says kim 'Mind the clouds!\n/clear'; sees host '^SUGGESTS'; says host "send last"; sees kim '^FATE .*: sent'
  says kim "And no"; sees host '^SUGGESTS .* And no'; says host "drop last"; sees kim '^FATE And no: no'
  says host pause; sees kim '^RESTS'; says host "say SECRET"; sleep 0.7; says host goon; says host "say On we go"; sees kim '^ROW host: On we go'
  says host stop; sees kim '^OVER'
  check "the friend who came second is found by the figures" host '^HERE server'; check "  the first words come over the server, then the two have a line of their own" kim '^HERE direct'
  check "  and the stranger stays outside, and hears nothing" stranger '^CODE' '^(HERE|ROW)'; grep -qE '^(HERE|ROW)' "$d/stranger" && echo "FAIL  the stranger heard something"
  check "words arrive" kim '^ROW oracle: The sun is out' 'PRIVATE'; check "a suggestion waits, is sent by the person, and stands there as the friend's" kim '^ROW guest: Mind the clouds!\\n/clear'; check "  or it is not" kim '^FATE And no: no' '^ROW guest: And no'
  check "what is said in a pause stays at home, and a line says that something is missing" kim '^ROW gap' SECRET; check "Stop ends it there, too" kim '^OVER stopped'
  echo "NOTE  from the figures to the first words $(apart host 'KNOCKS 2' kim 'HERE server') s, to the direct line $(apart host 'KNOCKS 2' kim 'HERE direct') s; the last word after Stop $(apart host 'OVER' kim 'OVER') s"
}
behind() {
  hosts; visits; c="$(code kim)"; says kim /behind; sleep 0.6; says host "code $c"; sleep 0.8; says host "say While you were away"; check "the friend is away while the figures are typed" host '^KNOCKS 1' '^HERE'
  says kim /back; sees kim '^ROW host: While'; check "  back again they are in, with the same figures" kim '^ROW host: While you'; [ "$(grep -c '^CODE' "$d/kim")" = 1 ] && echo "ok      which were never others" || echo "FAIL    the figures changed"
  direct; says kim /behind; sees host '^AWAY' 8; check "put away again: the person reads that they are away" host '^AWAY'; says host "say Later"; sleep 0.5; says kim /back; sees kim '^ROW host: Later'; check "  and gets what was said meanwhile" kim '^ROW host: Later'
}
# the server goes, its rooms with it, and comes back: over it alone, and with a line of their own
server() {
  export OC_NEXT_NODIRECT="${1:-}"; [ -n "$1" ] || unset OC_NEXT_NODIRECT; local how="${1:+over the server alone}"; how="${how:-with a line of their own}"
  together; [ -n "$1" ] || direct; says host "say before"; sees kim '^ROW host: before'; kills server; [ -z "$1" ] || sees host '^CUTOFF' 5; sleep 0.5; says host "say in between"; says kim "I am here"; sleep 1.2
  if [ -n "$1" ]; then check "the server is gone, $how: both say so" kim '^QUIET net' && check "  the Mac, too" host '^CUTOFF'; else check "the server is gone, $how: they go on" kim '^ROW host: in between' '^(AWAY|QUIET (net|away))'; fi
  serves; [ -z "$1" ] || sees host '^REACHES' 40; sees kim '^ROW host: in between' 40; says host "say after"; sees kim '^ROW host: after' 40; [ -n "$1" ] && { says kim "back"; sees host '^SUGGESTS .* back' 30; }
  check "  it is back, without its rooms: nothing is lost" kim '^ROW host: after' '^OVER'; [ "$(grep -c '^ROW host: in between' "$d/kim")" = 1 ] && echo "ok      and nothing came twice" || echo "FAIL    in between $(grep -c '^ROW host: in between' "$d/kim") times"
  [ -z "$1" ] || echo "NOTE  healed $(apart host CUTOFF host REACHES) s after it went away"
}
server_alone() { server 1; }
server_direct() { server ""; }
# the friend's device is gone without a word, while the server alone stood between them
went() {
  export OC_NEXT_NODIRECT=1; together; says host "say hello"; sees kim '^ROW'; kills kim KILL; sees host '^AWAY' 10
  check "a friend's app is killed, over the server alone: the person reads that they are away" host '^AWAY'; echo "NOTE  $(apart kim 'ROW host: hello' host AWAY) s after its last word"
}
killed() {
  together; direct; says host "say hello"; sees kim '^ROW'; date +%s.%N | sed 's/$/ KILLED/' > "$d/k.at"; kills kim KILL; sees host '^AWAY' 60; check "a friend's app is killed, with a line of their own" host '^AWAY'; echo "NOTE  the person reads it $(apart k KILLED host AWAY) s after"
}
vanished() {
  together; direct; says host "say hello"; sees kim '^ROW'; date +%s.%N | sed 's/$/ KILLED/' > "$d/k.at"; says host vanish; sees kim '^QUIET away' 60; check "the Mac's app is killed: the friend reads that nobody is there, and not that it is over" kim '^QUIET away' '^OVER'; echo "NOTE  after $(apart k KILLED kim 'QUIET away') s"
}
# the Mac's app was killed, or that Mac was put away for good: a hundred times as fast
lost() {
  together --pace 0.01; says host "say hello"; sees kim '^ROW'; date +%s.%N | sed 's/$/ KILLED/' > "$d/k.at"; says host vanish; sees kim '^QUIET away' 60; sleep 20; check "the Mac does not come back: for more than half an hour the friend waits, and reads since when" kim '^QUIET away' '^OVER'; sees kim '^OVER' 90
  check "  after two hours it is over, and says why" kim '^OVER stopped lost'; echo "NOTE  after $(apart k KILLED kim OVER) s, a hundred times as fast"
}
# a Mac that sleeps, or hangs: its process stands still, and its lines stay open. Then the friend's
sleeps() {
  export OC_NEXT_NODIRECT="${1:-}"; [ -n "$1" ] || unset OC_NEXT_NODIRECT; local how="${1:+the server alone between them}"; how="${how:-a line of their own}"
  together; [ -n "$1" ] || direct; says host "say hello"; sees kim '^ROW'; date +%s.%N | sed 's/$/ ASLEEP/' > "$d/k.at"; kills host STOP; sees kim '^QUIET away' 90; check "the Mac sleeps, $how: the friend reads that nobody is there" kim '^QUIET away' '^OVER'; echo "NOTE  after $(apart k ASLEEP kim 'QUIET away') s"
  kills host CONT; says host "say good morning"; sees kim '^ROW host: good morning' 60; check "  it wakes: they go on" kim '^ROW host: good morning'
  sleep 1.5; local n; n="$(grep -c '^AWAY' "$d/host")"; date +%s.%N | sed 's/$/ ASLEEP/' > "$d/k.at"; kills kim STOP; sees host '^AWAY' 120 $((n + 1)) && echo now > "$d/again"; check "the friend's device sleeps: the person reads that they are away" again now; echo "NOTE  after $(apart k ASLEEP host AWAY) s"
  kills kim CONT; says host "say and to you"; sees kim '^ROW host: and to you' 60; check "  it wakes: they go on" kim '^ROW host: and to you'
}
sleeps_alone() { sleeps 1; }
sleeps_direct() { sleeps ""; }
# nothing lost, nothing twice: 300 messages, and lines that break in the middle of much
much() {
  together; direct; says host "many 300"; sees kim '^ROW oracle: number 300' 30; rows kim number 300; check "300 messages: each once, in their order" kim.whole '^whole'; echo "NOTE  after $(apart kim 'HERE direct' kim 'number 300') s"
  says host "say and now a long one"; says host "long 200"; says host "say after the long one"; sees kim '^ROW host: after the long' 20; check "an answer of 200 kB comes shortened, and the line holds" kim '^ROW oracle: long' '^AWAY'
}
torn() {
  together; direct; for i in 1 2 3 4 5; do says host "many 40"; done; kill -STOP "$(cat "$d/kim.pid")"; for i in 1 2 3; do says host "long 38"; done; says host "say the end of it"; sleep 1; says kim /behind; says kim /back; kill -CONT "$(cat "$d/kim.pid")"
  sees kim '^ROW host: the end of it' 60; says kim /count; sees kim '^COUNT'; check "the direct line dies in the middle of a long answer: everything is there once" kim '^COUNT 201 1\.\.201 '; check "  and they are together again" kim '^ROW host: the end of it' '^OVER'
}
halts() {
  together; direct; for i in 1 2 3 4 5 6; do says host "many 300"; sleep 0.35; done; says host stop; says host "say SECRET"; sees kim '^OVER' 20; check "Stop while much is on its way: it is over, and nothing comes after it" kim '^OVER stopped' SECRET; echo "NOTE  the friend had $(grep -c '^ROW' "$d/kim") of 1800 messages, and read of the end $(apart host OVER kim OVER) s later"
}
leaves() { together; direct; says kim /leave; sees host '^OVER' 8; check "the friend goes: the person reads that they left" host '^OVER left'; }
# the person's /clear, or twelve hours: nobody has pressed Stop, and the friend reads what it was
cleared() {
  together; direct; says host "say one"; sees kim '^ROW host: one'; says host "stop moved"; sees kim '^OVER' 10; check "a new session there, with a line of their own: the friend reads that it began anew" kim '^OVER moved'
  hosts host2; visits eve host2; says host2 "code $(code eve)"; sees eve '^HERE direct'; says host2 "stop time"; sees eve '^OVER' 10; check "  and so with the longest time" eve '^OVER time'
}
# two friends in one chat, each with a link of their own
twins() {
  hosts host; hosts host2 --name Ann; visits kim host; visits ann host2; says host "code $(code kim)"; says host2 "code $(code ann)"; sees kim '^HERE direct'; sees ann '^HERE direct'; says host "say to Kim"; says host2 "say to Ann"; sees kim '^ROW'; sees ann '^ROW'; says host stop; sees kim '^OVER'; says host2 "say still here"; sees ann '^ROW host: still'
  check "two shares at the same time: each has its own" kim '^ROW host: to Kim' Ann; check "  and the end of one is not the end of the other" ann '^ROW host: still here' '^OVER'
}
# forty others knock with the same link, and go: whoever stood there is found, and who comes now stays outside
crowd() {
  hosts; visits; c="$(code kim)"; "$exe" --crowd "$(sed -n 's/^LINK //p' "$d/host")" > "$d/others" 2> /dev/null; visits late; sees host '^FULL' 5; sleep 2; says host "code $c"; sees kim '^HERE'; sees late '^OVER'
  check "a crowd with the same link: the Mac says that it takes nobody else" host '^FULL'; check "  who comes now gets no number" late '^OVER used' '^(CODE|HERE)'; check "  and who stood there before comes in" kim '^HERE'
}
# a Mac that is none, and tries number after number
liar() {
  OC_NEXT_SHARE="http://127.0.0.1:$port" starts host --liar; sees host '^LINK '; visits; sees kim '^OVER' 20
  check "somebody in between who tries number after number: after two it is over, and the friend's app says so" kim '^OVER swapped' '^HERE'; [ "$(grep -c '^ROUND' "$d/host")" = 2 ] && echo "ok      two rounds, and no more" || echo "FAIL    $(grep -c '^ROUND' "$d/host") rounds"
}
# an hour in which nobody says a word, twenty times as fast: the pings, the late answers and the ends all go by that clock
silent() {
  export OC_NEXT_NODIRECT="${1:-}"; [ -n "$1" ] || unset OC_NEXT_NODIRECT; together --pace 0.05; [ -n "$1" ] || direct; says host "say one"; sees kim '^ROW host: one'; sleep 180; says host "say two"; sees kim '^ROW host: two'
  check "an hour of silence, $([ -n "$1" ] && echo over the server alone || echo with a line of their own): it is as it was" kim '^ROW host: two' '^(AWAY|QUIET (net|away)|OVER)'
}
silent_alone() { silent 1; }
silent_direct() { silent ""; }

# an oracle that writes on and on, for four minutes, ten times as fast: the friend has nothing to say, and is there all the same
steady() {
  export OC_NEXT_NODIRECT=1; together --pace 0.1; says host "say work for long"; for i in $(seq 60); do says host "answer step $i"; says host "say go on $i"; sleep 0.4; done
  check "an oracle that writes without a pause: the friend is there all the time" host '^HERE' '^AWAY'; sees kim 'step 60' 10; check "  and has all of it" kim '^ROW oracle: step 60'
}
# what a second reader found: the keeper with computers that fail, a hidden web view that stays, words of one friend in another one's page
review() { OC_NEXT_SHARE="http://127.0.0.1:$port" "$exe" --review 2>/dev/null | grep -E '^(ok|FAIL)'; }
# the keeper of the Mac with made-up computers behind it: what a real transcript holds, and what of it a friend gets
keeper() { OC_NEXT_SHARE="http://127.0.0.1:$port" "$exe" --keeper 2>/dev/null | grep -E '^(ok|FAIL)'; }

# not among "all": the real Claude Code and the real herdr in a home of their own, with a stand-in for the model (real/asks.py). No account, nothing leaves this computer. A minute
real() { local box; box="$(mktemp -d /tmp/oc-share.XXXXXX)"; echo "NOTE  $box"; CLAUDE="$(type -P claude)" TRY="$exe" "$bun" scripts/real/shares.ts "$box" | grep -vE '^[0-9]+ failed$'; }

echo "── the ground"; "$exe" > "$out/ground"; grep -E '^FAIL' "$out/ground"; tail -1 "$out/ground"; n="$(grep -c '^FAIL' "$out/ground")"
all=(silent_alone silent_direct keeper review steady way behind lost server_alone server_direct went killed vanished sleeps_alone sleeps_direct much torn halts leaves cleared twins crowd liar); [ $# = 0 ] || all=("$@")
# (some at a time, each with a server of its own: they hardly need the computer, they wait)
for s in "${all[@]}"; do while [ "$(jobs -rp | wc -l)" -ge "${AT_ONCE:-4}" ]; do sleep 0.3; done; ( d="$out/$s"; mkdir "$d"; port="$(free)"; serves; $s > "$d/said" 2> "$d/err"; ends 2>/dev/null ) & done; wait
for s in "${all[@]}"; do echo; echo "── $s"; grep -qE '^ok|^FAIL' "$out/$s/said" || { echo "FAIL  it ended before it began"; head -5 "$out/$s/err"; n=$((n + 1)); }; cat "$out/$s/said"; [ ! -f "$out/$s/vain" ] || sed 's/^/      in vain: /' "$out/$s/vain"; n=$((n + $(grep -c '^FAIL' "$out/$s/said"))); done
echo; echo "$n failed, $out"; exit "$n"
