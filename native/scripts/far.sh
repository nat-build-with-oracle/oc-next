#!/bin/bash
# Proves the way an iPad takes, without a real one and without a network: the Mac app on made-up computers opens its door, everything a device asks
# for is asked of it, and then the iPad app in a simulator goes in and talks to an oracle.
#   swift build --scratch-path .build-one --product OracleOne && scripts/ios.sh build one && scripts/far.sh [DEVICE [DEVICE]]
# Without a device only the door is asked (a quarter of a minute). Ends with the number of failures.
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-one/debug/OracleOne}"; port="${PORT:-4799}"; out="$(mktemp -d)"; url="http://127.0.0.1:$port"; n=0
s() { printf '00000000-0000-4000-8000-%012d' "$1"; }
mac() { "$exe" --lang en --size 1000x700 --limit "$1" --door "$port" --do "$2" > "$out/$3" 2>&1 & echo $! > "$out/mac.pid"; for _ in $(seq 60); do curl -s -o /dev/null "$url/one/hello" && return; sleep 0.1; done; }
key=(-H "Authorization: Bearer stage")
ask() { curl -s -m 20 "${key[@]}" "$@"; }
check() { if grep -Eq -- "$3" "$out/$2" 2>/dev/null && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1"; n=$((n + 1)); fi; }
code() { curl -s -m 5 -o /dev/null -w '%{http_code}' "$@"; }

devices=("$@")
mac 440 "wait=$([ ${#devices[@]} -gt 0 ] && echo 420 || echo 12);list" mac.txt
# ── the door ──
{ echo "none $(code "$url/one/hello")"; echo "wrong $(code -H 'Authorization: Bearer no' "$url/one/hello")"; echo "page $(code "${key[@]}" -H 'Origin: https://a.example' "$url/one/hello")"; echo "file $(code "${key[@]}" "$url/etc/passwd")"; echo "junk $(code "${key[@]}" -d nonsense "$url/one/say")"; echo "gone $(code "${key[@]}" -d '{"id":"nobody","text":"x"}' "$url/one/say")"; } > "$out/codes"
lsof -nP -iTCP:"$port" -sTCP:LISTEN 2>/dev/null > "$out/listen"
ask "$url/one/hello" > "$out/hello"
sleep 2
{ ask -N -m 6 -d '{"lasts":{}}' "$url/one/live" > "$out/live"; } &
{ sleep 2; ask -d "{\"id\":\"$(s 4)\",\"text\":\"Is it cold? \$(id)\"}" "$url/one/say" > "$out/say"; } & wait $!
ask "$url/one/talk?id=$(s 1)" > "$out/talk"
ask "$url/one/talk?id=$(s 1)&had=$(jq -r .etag "$out/talk")" > "$out/same"
ask "$url/one/talk?id=$(s 1)&after=1-5" > "$out/after"
ask "$url/one/screen?id=$(s 4)" > "$out/screen"; ask "$url/one/menu?id=$(s 6)" > "$out/menu"
curl -s --compressed -D "$out/head" -o "$out/zip" "${key[@]}" "$url/one/talk?id=$(s 1)"
sleep 2.5; ask "$url/one/talk?id=$(s 4)" > "$out/answer"
jq -r 'if .isAll then "all \(.bodies|length) bodies, \(.lasts|length) last lines, \([.accounts[]|.host]|join(" "))" else "then \(keys|join(" "))" end' "$out/live" > "$out/lines" 2>/dev/null
check "without the key nobody comes in" codes '^none 401'
check "nor with a wrong one" codes '^wrong 401'
check "nor a page in a browser that has it" codes '^page 401'
check "there are no files" codes '^file 404'
check "nonsense is refused" codes '^junk 400'
check "words for a chat that is gone are refused" codes '^gone 404'
check "it listens on this computer alone" listen "127\.0\.0\.1:$port" "\*:$port"
check "it says who it is and how the app stands" hello '"app":"one"' 
check "the first line tells everything" lines '^all 9 bodies, 9 last lines, .*attic.*garden'
check "and then only what has changed" lines '^then .*bodies' '^then .*(accounts|names|faces)'
check "a transcript comes whole" talk '"uuid":"1-0"'
check "the same again is one word" same '^\{"same":true\}$'
check "of a longer one only what is new" after '"uuid":"1-6"' '"uuid":"1-[0-5]"'
check "it is packed on its way" head '[Cc]ontent-[Ee]ncoding: gzip'
check "a terminal shows its screen" screen 'Water level'
check "a question on it is told as one" menu 'What goes up first'
check "words arrive as they were typed" answer 'Is it cold\? \$\(id\)'
check "and are answered" answer 'I am at kim@attic\.example, in river'

# ── the app ──
if [ ${#devices[@]} -gt 0 ]; then
  a="${devices[0]}"; b="${devices[1]:-$a}"
  go() { scripts/ios.sh shot one "$1" "$out/$2.png" "" --lang en --server "$url/?pair=stage" --do "until=listed;$3" > "$out/$2" 2>&1; }
  first() {
    go "$a" talk1 "list;open=s:$(s 5);wait=1.5;draft=Is the camera on?;send;until=answered;wait=1;dump;open=s:$(s 4);wait=1;dump"
    go "$a" ask1 "open=s:$(s 6);until=ask;choose=Everything;until=here=done as you chose;dump"
  }
  second() { go "$b" others "open=s:$(s 1);wait=2;dump;page=screen;wait=2.5;nav"; go "$b" lost "open=s:$(s 7);wait=2;note=before;list;until=offline;note=lost;list;wait=14;note=back;list"; }
  if [ "$a" = "$b" ]; then first; second & else first & second & fi
  # when both have what they need the Mac's app goes, and another one comes
  for _ in $(seq 600); do grep -q 'NOTE before' "$out/lost" 2>/dev/null && [ -f "$out/ask1.png" ] && break; sleep 0.5; done
  sleep 1; curl -s "${key[@]}" "$url/one/live" -N -m 2 -d '{"lasts":{}}' | head -1 | jq -c '.marks' > "$out/marks"; kill "$(cat "$out/mac.pid")"; sleep 5; mac 140 "wait=120" mac2.txt
  wait
  check "the list has every chat, and what it said last" talk1 "ROW s:$(s 1) .*last=(All 48|Done)"
  check "a message goes through the Mac into that chat, and its answer comes back" talk1 'oracle sent .*I am at this computer, in home'
  check "the same oracle in the other place heard nothing of it" talk1 'oracle sent .*Up 4 cm in one hour'
  check "a terminal's question becomes a card, and a choice answers it" ask1 'done as you chose'
  check "a transcript is read, with what other oracles wrote" others 'me sent .*I need yesterday'
  check "the terminal stands in the place of the messages" others 'page=screen'
  check "what was read on the device is read on the Mac" marks "$(s 5)"
  check "without the Mac it says so" lost 'CONNECTION offline'
  awk '/^NOTE back/{on=1} on' "$out/lost" > "$out/back"
  check "and comes back by itself" back 'CONNECTION online'
fi
kill "$(cat "$out/mac.pid")" 2>/dev/null
echo "$n failed, $out"
exit "$n"
