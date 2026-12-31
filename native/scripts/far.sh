#!/bin/bash
# Proves the way an iPad takes, without a real one and without a network: the Mac app on made-up computers opens its door, everything a device asks
# for is asked of it, and then the iPad app in a simulator goes in and talks to an oracle.
#   swift build --scratch-path .build-one --product OracleOne && scripts/ios.sh build one && scripts/far.sh [DEVICE [DEVICE]]
# Without a device only the door is asked, and once by this app itself in the place of one (`--far`): three quarters of a minute. Ends with the number of failures.
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-one/debug/OracleOne}"; port="${PORT:-4799}"; out="$(mktemp -d)"; url="http://127.0.0.1:$port"; n=0
s() { printf '00000000-0000-4000-8000-%012d' "$1"; }
mac() { "$exe" --lang en --size 1000x700 --limit "$1" --door "$port" --do "$2" > "$out/$3" 2>&1 & echo $! > "$out/mac.pid"; for _ in $(seq 60); do curl -s -o /dev/null "$url/one/hello" && return; sleep 0.1; done; }
sum() { printf %s "$1" | shasum -a 256 | cut -d' ' -f1; }
hmac() { printf %s "$1" | openssl dgst -sha256 -hmac "${KEY:-stage}" | sed 's/.* //'; }
# as DoorSeal.swift does it: the key itself is never sent
ask() { # path [body] [more for curl]
  local path="$1" body="${2-}" how=GET b; shift; [ $# = 0 ] || shift; [ -z "$body" ] || how=POST; b="$(sum "$body")"
  curl -s -m 20 -H "X-Door-Body: $b" -H "Authorization: Door $word $(hmac "$(printf 'ask\n%s\n%s\n%s\n%s' "$word" "$how" "${SEALED:-$path}" "$b")")" ${body:+-d "${SENT:-$body}"} "$@" "$url$path"
}
code() { "$@" -o /dev/null -w '%{http_code}'; }
check() { if grep -Eq -- "$3" "$out/$2" 2>/dev/null && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1"; n=$((n + 1)); fi; }

devices=("$@")
# (it is ended at the end of this script: on a busy Mac all of it takes two minutes)
mac 440 "wait=420;list" mac.txt
word="$(curl -s "$url/one/door?n=1" | jq -r .word)"
# ── the door ──
yes='{"id":"'$(s 4)'","text":"yes"}'; no='{"id":"'$(s 5)'","text":"no"}'; old='{"id":"'$(s 6)'","menu":{"question":["Another one"],"options":[{"n":1,"label":"Yes"},{"n":2,"label":"No"}]},"option":1,"cancel":false}'
say() { echo "$1 $2" >> "$out/codes"; }
say none "$(code curl -s "$url/one/hello")"; say key "$(code curl -s -H 'Authorization: Bearer stage' "$url/one/hello")"; say wrong "$(KEY=other code ask /one/hello "")"
say other "$(SEALED=/one/hello code ask "/one/screen?id=$(s 4)" "")"; say changed "$(SENT="$no" code ask /one/say "$yes")"; say page "$(code ask /one/hello "" -H 'Origin: https://a.example')"
say file "$(code ask /etc/passwd "")"; say junk "$(code ask /one/say nonsense)"; say gone "$(code ask /one/say '{"id":"nobody","text":"x"}')"; say late "$(code ask /one/choose "$old")"
[ "$(curl -s "$url/one/door?n=abc" | jq -r .proof)" = "$(hmac "$(printf 'door\n%s\nabc' "$word")")" ] && say proof yes
lsof -nP -iTCP:"$port" -sTCP:LISTEN 2>/dev/null > "$out/listen"
ask /one/hello > "$out/hello"
sleep 2
{ ask /one/live '{"lasts":{}}' -N -m 8 > "$out/live"; } &
# a device on a phone's line wants its news in bundles
{ ask /one/live '{"lasts":{},"every":4}' -N -m 9 | while read -r l; do echo "$(date +%s) ${#l}"; done > "$out/bundles"; } &
{ sleep 2; ask /one/say "{\"id\":\"$(s 4)\",\"text\":\"Is it cold? \$(id)\"}" > "$out/say"; } & wait $!
ask "/one/talk?id=$(s 1)" > "$out/talk"
ask "/one/talk?id=$(s 1)&had=$(jq -r .etag "$out/talk")" > "$out/same"
# who worked how much today; a span that is no day is refused
day="$(date -v0H -v0M -v0S +%s)"; ask /one/turns '{"ids":["'$(s 1)'","'$(s 2)'","nobody"],"from":'$day',"to":'$((day + 86400))'}' | jq -r '(.of | to_entries[] | "\(.key) \(.value.turns) \(.value.say != null)"), "silent \(.silent | length)"' > "$out/turns"
say turns "$(code ask /one/turns '{"ids":[],"from":1000,"to":999999999}')"
ask /one/done '{"pins":{"a":true,"b":true},"marks":{"s:x":"1"}}' > /dev/null; ask /one/done '{"pins":{"a":false}}' > /dev/null
ask /one/live '{"lasts":{}}' -N -m 1 | head -1 | jq -c .pins > "$out/pins"
# another order of the pins; and one that the device does not know of stays, behind them
ask /one/done '{"pins":{"p1":true,"p2":true,"p3":true}}' > /dev/null; ask /one/done '{"order":["p3","p1","gone"]}' > /dev/null
ask /one/live '{"lasts":{}}' -N -m 1 | head -1 | jq -c '[.pins[] | select(test("^p[0-9]$"))]' > "$out/order"; ask /one/done '{"pins":{"p1":false,"p2":false,"p3":false}}' > /dev/null
ask /one/done '{"titles":{"harbour-works":"The harbour","quay":"Quay"}}' > /dev/null; ask /one/done '{"titles":{"quay":""}}' > /dev/null
ask /one/done '{"written":{"tide":5,"old":1}}' > /dev/null; ask /one/done '{"written":{"tide":3}}' > /dev/null
ask /one/live '{"lasts":{}}' -N -m 2 | head -1 > "$out/told"; jq -cS .titles "$out/told" > "$out/titles"; jq -c '.written | .tide, .old' "$out/told" | xargs > "$out/written"
jq -r '.missions | to_entries[] | "\(.key) \(.value.title) \(.value.milestones | length) \(.value.ask.choices | length)"' "$out/told" > "$out/missions"
# notes: a device writes and answers them, the reader (here a line of jq in the Mac's own file) says what became of them, and only the Mac says which issues there are
data="${TMPDIR:-/tmp/}"; data="${data%/}/oc-next-places-$(cat "$out/mac.pid")"
book() { lockf -k "$1/state.lock" sh -c 'jq -c "$2" "$1" > "$1.new" && mv "$1.new" "$1"' - "$1/notes.json" "$2"; } # FOLDER FILTER
noted() { ask /one/live '{"lasts":{}}' -N -m 2 | head -1 | jq -cS "$1"; }
note() { ask /one/done "{\"notes\":[{\"id\":\"$1\",\"by\":\"\",\"at\":5,\"reads\":true,$2}]}"; }
note n1 '"text":"A longer cable","changed":5,"state":"proposed","by":"demo-co/tide-oracle","title":"Mine","issue":"demo-co/tide-oracle#1","wish":"undo"' > /dev/null; noted '.notes.n1' > "$out/note1"
note n1 '"text":"A longer cable","changed":9,"state":"open"' > /dev/null; note n1 '"text":"A longer cable","changed":7,"state":"dropped"' > /dev/null; noted '.notes.n1.state' > "$out/note2"
{ ask /one/live '{"lasts":{}}' -N -m 5 | tail -n +2 | jq -cS 'select(.notes or .issues) | [(.notes // {} | keys), (.issues.issues // [] | map(.id))]' > "$out/note3"; } & hears=$!; sleep 1.5
note n2 '"text":"The gate squeaks","changed":6,"state":"waiting"' > /dev/null
book "$data" '.notes.n1 += {issue: "demo-co/solis-oracle#7", title: "A longer cable for the camera", state: "asking", question: "How long?", choices: ["2 m", "5 m"], changed: 20}'
echo '{"issues":[{"id":"demo-co/solis-oracle#7","title":"Cable","url":"https://github.com/demo-co/solis-oracle/issues/7","at":1}],"at":2}' > "$data/issues.json"; wait $hears
note n1 '"text":"Other words","changed":9000000000000000,"state":"waiting","answer":"5 m","title":"Other","issue":"demo-co/tide-oracle#1","question":"Mine?"' > /dev/null
noted "[.notes.n1 | .text, .title, .issue, .question, .answer, .state, .changed <= $(date +%s)999]" > "$out/note4"
note 'x; id' '"text":"x","changed":5,"state":"waiting"' > /dev/null; odd='{"notes":[{"id":"n3","text":"x","by":"","at":5,"changed":5,"reads":true,"state":"nonsense"}]}'; say nonote "$(code ask /one/done "$odd")"
ask /one/done '{"issues":{"issues":[],"at":9},"reader":"demo-co/solis-oracle"}' > /dev/null; noted '[(.notes | keys), .reader, (.issues.issues | length)]' > "$out/note5"
# this app as a device: it writes one without a line and is ended. The next time the Mac is there, and what a clock that is far ahead has kept there gives way
# (the Desk in the place of a device, when it was built beside Oracle One)
desk="$(dirname "$exe")/OracleDesk"; [ ! -x "$desk" ] || OC_NEXT_DATA="$out/deskpad" "$desk" --lang en --size 1000x1100 --limit 30 --far "$url" --do "watch=Solis;wait=3;mission;wait=1;tree=$out/mission.tree" > "$out/mission.txt" 2>&1
check "a device hears who had how many turns today, with their last words, and nobody it did not ask for" turns '^00000000-0000-4000-8000-000000000001 [1-9][0-9]* true$' nobody && check "  and which computers were silent" turns '^silent 0$' && check "  but not of any span it likes" codes '^turns 400$'
check "pins put in another order on a device stand so on the Mac" order '^\["p3","p1","p2"\]$'
ask /one/recall "{\"id\":\"$(s 4)\",\"words\":\"camera\"}" | jq -c '[(.talks > 0), (.found | type)]' > "$out/recall"
check "a device looks for words in what was said" recall '^\[true,"array"\]$'
ask /one/think "{\"id\":\"$(s 4)\",\"model\":\"Fable\",\"effort\":\"low\"}" | jq -c '[.name, .effort, (.at > 0)]' > "$out/mind"; say mindless "$(code ask /one/think "{\"id\":\"$(s 4)\",\"model\":\"x; id\"}")"
check "a device gives somebody another model" mind '^\["Fable 5.2","low",true\]$' && check "  one of those there are, and nothing else" codes '^mindless 400'
ask /one/tokens "{\"id\":\"$(s 4)\"}" | jq -c '[.current, (.all | length), (.all[] | select(.name == "blue") | .week)]' > "$out/tokens"
check "which token somebody has, and what is left of the others, goes to a device" tokens '^\["red",4,1\]$'
check "what an oracle is after goes to a device" missions '^[^ ]*solis-oracle Run the house on the sun 4 2$'
[ ! -x "$desk" ] || check "  and stands on its card there" mission.tree 'Hold it against the clouds, at it'
pad() { OC_NEXT_DATA="$out/pad" "$exe" --lang en --size 700x500 --limit 30 --far "$@" > "$out/pad.txt" 2>&1; }
pad http://127.0.0.1:9 --note "Written on the ferry" --do "wait=1.5"; jq -c '.notes | length' "$out/pad/unsent.json" > "$out/pad1"
book "$out/pad" '.notes.n1 = (.notes[] | .id = "n1" | .text = "A longer cable" | .state = "waiting" | .changed = 9000000000000000)'
pad "$url" --do "until=listed;wait=2.5"; noted '[.notes[] | .text] | sort' > "$out/note6"
jq -cS '[(.notes.n1 | .issue, .answer), (.notes | length), .reader]' "$out/pad/notes.json" > "$out/pad2"; jq -c '[(.notes | length), .reader]' "$out/pad/unsent.json" >> "$out/pad2"; jq -r '.issues[].id' "$out/pad/issues.json" >> "$out/pad2"
ask "/one/talk?id=$(s 1)&after=1-5" > "$out/after"
ask "/one/screen?id=$(s 4)" > "$out/screen"; ask "/one/menu?id=$(s 6)" > "$out/menu"
ask "/one/talk?id=$(s 1)" "" --compressed -D "$out/head" -o "$out/zip"
sleep 2.5; ask "/one/talk?id=$(s 4)" > "$out/answer"
# a question with boxes: herdr calls the pane done, and words sent there would go into it
ask /one/say "{\"id\":\"$(s 5)\",\"text\":\"Ask me several things\"}" > /dev/null
for _ in $(seq 30); do ask "/one/menu?id=$(s 5)" > "$out/boxes"; grep -q Umbrella "$out/boxes" && break; sleep 0.5; done
torch='{"id":"'$(s 5)'","text":"And a torch"}'; say meanwhile "$(code ask /one/say "$torch")"
ask /one/choose "{\"id\":\"$(s 5)\",\"menu\":$(jq -c .ask "$out/boxes"),\"several\":[1,4],\"text\":\"a good\\nbook\",\"cancel\":false}" > "$out/chose"
sleep 3; ask "/one/talk?id=$(s 5)" > "$out/packed"
# a question that counts down: some seconds later it is still the same one
ask /one/say "{\"id\":\"$(s 5)\",\"text\":\"Pack the old records\"}" > /dev/null
for _ in $(seq 30); do ask "/one/menu?id=$(s 5)" > "$out/clock"; grep -q proceed "$out/clock" && break; sleep 0.5; done
run='{"id":"'$(s 5)'","menu":'"$(jq -c .ask "$out/clock")"',"option":1,"cancel":false}'; sleep 2.2; say counts "$(code ask /one/choose "$run")"; sleep 2.5
# a picture: its bytes come first, then the words that take it along; and it is looked at where it stands in the transcript
sips -s format png -Z 300 ../docs/pictures/one.jpg --out "$out/look.png" > /dev/null; cp "$out/look.png" "$out/Grüße & more (1).png"
file() { # NAME FILE: as `ask` does, with bytes for a body
  local b; b="$(shasum -a 256 "$2" | cut -d' ' -f1)"
  curl -s -m 20 -H "X-Door-Body: $b" -H "Authorization: Door $word $(hmac "$(printf 'ask\n%s\nPOST\n%s\n%s' "$word" "/one/file?name=$1" "$b")")" --data-binary "@${SENT:-$2}" "$url/one/file?name=$1"
}
file 'Gr%C3%BC%C3%9Fe%20%26%20more%20(1).png' "$out/Grüße & more (1).png" > "$out/file"; SENT="$out/hello" file x.png "$out/look.png" > "$out/file2"
mine="$(jq -r .path "$out/file")"; look='{"id":"'$(s 4)'","text":"Is this high?","files":["'$mine'"]}'; other='{"id":"'$(s 4)'","text":"x","files":["../../door.json"]}'
say path "$(code ask /one/say "$other")"; ask /one/say "$look" > /dev/null; sleep 2.6; ask "/one/talk?id=$(s 4)" > "$out/looked"
at="$(jq -r '[.messages[].blocks[] | select(.type == "image")][-1].src' "$out/looked" | sed 's/.*\///; s/\..*//')"
ask "/one/shot?id=$(s 4)&at=$at" > "$out/shot.png"; cmp "$out/shot.png" "$out/look.png" > /dev/null 2>&1 && echo same > "$out/shot"
say shot "$(code ask "/one/shot?id=$(s 4)&at=100-20" "")"
# a picture an oracle looked at, by where it stands; and one on the disk of its computer, which has to be a picture
ask "/one/talk?id=$(s 7)" > "$out/steps"; at="$(jq -r '[.messages[].blocks[] | select(.images) | .images[0].src][0]' "$out/steps" | sed 's/.*\///; s/\..*//')"
ask "/one/shot?id=$(s 7)&at=$at" | /usr/bin/file - > "$out/seen"; ask "/one/disk?id=$(s 7)&path=%2Fhome%2Fkim%2Fposters%2Ftwo.png" | /usr/bin/file - > "$out/made"
say disk1 "$(code ask "/one/disk?id=$(s 7)&path=%2Fhome%2Fkim%2Fposters%2Fgone.png" "")"; say disk2 "$(code ask "/one/disk?id=$(s 7)&path=%2Fetc%2Fpasswd" "")"
say disk3 "$(code ask "/one/disk?id=$(s 7)&path=%2Fhome%2Fkim%2Fposters%2Fprivate.png" "")"; say disk4 "$(code ask "/one/disk?id=$(s 4)&path=%2Fhome%2Fkim%2Fposters%2Ftwo.png" "")"
# a new session: only in a folder that was told, in a herdr session that runs there; and only a terminal that was opened here is answered or closed
at='"account":"kim@attic.example","session":"river"'; dir=/home/kim/Code/github.com/demo-co
ask "/one/folders?account=kim%40attic.example" > "$out/folders"; say who "$(code ask "/one/folders?account=root%40attic.example" "")"
ask "/one/skills?account=kim%40attic.example" > "$out/skills"; say whose "$(code ask "/one/skills?account=root%40attic.example" "")"
etc="{$at,\"folder\":\"/etc\"}"; say where "$(code ask /one/open "$etc")"
none="{\"account\":\"kim@attic.example\",\"session\":\"nobody\",\"folder\":\"$dir/night-watch-oracle\"}"; say team "$(code ask /one/open "$none")"
ask /one/open "{$at,\"folder\":\"$dir/night-watch-oracle\"}" > "$out/pane"; ask /one/settle "$(cat "$out/pane")" > "$out/settled"
# a worktree: the device names a chat and a word, and nothing else
nobody='{"id":"nobody","text":"x"}'; say branches "$(code ask /one/branch "$nobody")"; ask /one/branch "{\"id\":\"$(s 1)\",\"text\":\"../../etc; rm x\"}" > "$out/branch"; ask /one/settle "$(cat "$out/branch")" > "$out/branched"
job="$(jq -r .ready._0.id "$out/branched")"; ask "/one/unsaved?id=$(s 3)" > "$out/unsaved"; say own "$(code ask /one/close "{\"id\":\"$(s 1)\"}")"; say job "$(code ask /one/close "{\"id\":\"$job\"}")"; say again "$(code ask /one/close "{\"id\":\"$job\"}")"
say strange "$(code ask /one/discard "$(jq -c '.pane = "w1:p1" | .workspace = "w1"' "$out/pane")")"
ask /one/trust "$(cat "$out/pane")" > /dev/null; ask /one/settle "$(cat "$out/pane")" > "$out/ready"
ask /one/say "{\"id\":\"$(jq -r .ready._0.id "$out/ready")\",\"text\":\"Good evening\"}" > /dev/null
# one at rest sleeps, and a word wakes it; one at work only when the person knows
rest="{\"id\":\"$(s 8)\"}"; say stirs "$(code ask /one/sleep "$rest")"; ask /one/sleep "$rest" > "$out/stirs"; ask /one/stirs "{\"ids\":[\"$(s 1)\",\"$(s 8)\",\"nobody\"]}" > "$out/many"
rest="{\"id\":\"$(s 8)\",\"anyway\":true}"; say sleeps "$(code ask /one/sleep "$rest")"; sleep 1.2; ask /one/live '{"lasts":{}}' -N -m 2 | head -1 | jq -c --arg s "$(s 8)" '.bodies[] | select(.id == $s) | [.status, .pane, .slept > 0]' > "$out/asleep"
ask "/one/talk?id=$(s 8)" > "$out/read"; ask /one/say "{\"id\":\"$(s 8)\",\"text\":\"Good morning\"}" > /dev/null; sleep 2.5; ask "/one/talk?id=$(s 8)" > "$out/woke"
# more callers than it has places for, who say nothing
if [ ${#devices[@]} = 0 ]; then for _ in $(seq 70); do (sleep 16 | nc 127.0.0.1 "$port" > /dev/null 2>&1) & done; sleep 1; echo "full $(code ask /one/hello "" -m 2)" > "$out/places"; sleep 11; echo "then $(code ask /one/hello "" -m 4)" >> "$out/places"; else echo "then 200" > "$out/places"; fi
jq -r 'if .isAll then "all \(.bodies|length) bodies, \(.lasts|length) last lines, \([.accounts[]|.host]|join(" "))" else "then \(keys|join(" "))" end' "$out/live" > "$out/lines" 2>/dev/null
awk 'NR == 1 { a = $1 } NR == 2 { print ($1 - a >= 3 ? "apart" : "at once") }' "$out/bundles" > "$out/apart"; check "a device that saves gets its news in bundles" apart '^apart'
check "without the key nobody comes in" codes '^none 401'
check "nor by saying the key: only a seal made with it counts" codes '^key 401'
check "nor with another key" codes '^wrong 401'
check "a seal is good for what it was made for alone" codes '^other 401'
check "and for the very words" codes '^changed 400'
check "the Mac proves that it has the key, too" codes '^proof yes'
check "nor a page in a browser that has it" codes '^page 401'
check "there are no files" codes '^file 404'
check "nonsense is refused" codes '^junk 400'
check "words for a chat that is gone are refused" codes '^gone 404'
check "an answer to a question that is not asked any more is refused" codes '^late 409'
check "a question with several answers comes with its boxes" boxes '"on":false.*Umbrella|Umbrella.*"on":false'
check "words for a chat that asks are refused" codes '^meanwhile 409'
check "boxes and words of one's own answer it" packed 'packed: Umbrella, a good book\.'
check "a file gets a name of plain letters" file '"path":"[0-9]{14}-[a-z0-9]{5}-Grusse-more-1\.png"'
check "bytes that are not the sealed ones are refused" file2 'not understood'
check "a question that counts down tells its time apart" clock '"left":1[0-2][0-9]' 'automatically'
check "and takes an answer that was seconds on its way" codes '^counts 200'
check "a picture goes along with words, and the oracle sees it" looked 'I see 1 picture'
check "only what came in here can be taken along, no path" codes '^path 504'
check "it can be looked at where it stands in the transcript, every byte" shot '^same$'
check "a picture an oracle looked at comes, too" seen 'PNG image data, 960 x 600' && check "and one that it made" made 'PNG image data, 960 x 600'
check "but no file that is none" codes '^disk1 404' && check "whatever it is" codes '^disk2 404'
check "nor a picture that the chat does not name" codes '^disk3 404' && check "or that another chat does" codes '^disk4 404'
check "and nothing else can be read that way" codes '^shot 404'
check "a name for a work comes, and one goes" titles '^\{"harbour-works":"The harbour","quay":""\}$'
check "whom one wrote to from there is known here, by the later time" written '^5 1$'
check "a note that is written there is here, as its own words and nothing else" note1 '"by":"".*"state":"waiting","text":"A longer cable"' 'issue|title|wish'
check "of two versions the later one counts, whichever comes last" note2 '^"open"$'
check "a device hears of what is new, note by note, and of the issues" note3 '^\[\["n2"\],|^\[\["n1"\],|^\[\["n1","n2"\],' && check "which only the Mac tells" note3 'demo-co/solis-oracle#7'
check "it can answer, but not name an issue, a title or a question; and no clock is ahead of this one" note4 '^\["A longer cable","A longer cable for the camera","demo-co/solis-oracle#7","How long\?","5 m","waiting",true\]$'
check "a note without a proper name is left out, and a device's word on issues; the reader comes along" note5 '^\[\["n1","n2"\],"demo-co/solis-oracle",1\]$' && check "and nonsense is refused" codes '^nonote 400'
check "what is written without a line is kept as not sent" pad1 '^1$' && check "and arrives when there is one, also after the app was ended" note6 'Written on the ferry'
check "the Mac's word counts there, though the clock of that device is far ahead" pad2 '^\["demo-co/solis-oracle#7","5 m",3,"demo-co/solis-oracle"\]$' && check "nothing is left to send" pad2 '^\[0,false\]$' && check "and it has the issues" pad2 '^demo-co/solis-oracle#7$'
check "a pin comes, and another one goes, without touching the rest" pins '^\["b"\]$'
check "who only holds a place loses it" places '^then 200'
check "it listens on this computer alone" listen "127\.0\.0\.1:$port" "\*:$port"
check "it says who it is and how the app stands" hello '"app":"one"' 
check "the first line tells everything" lines '^all 9 bodies, 9 last lines, .*attic.*garden'
check "and then only what has changed" lines '^then .*bodies' '^then .*(names|faces)'
check "a transcript comes whole" talk '"uuid":"1-0"'
check "the same again is one word" same '^\{"same":true\}$'
check "of a longer one only what is new" after '"uuid":"1-6"' '"uuid":"1-[0-5]"'
check "it is packed on its way" head '[Cc]ontent-[Ee]ncoding: gzip'
check "a terminal shows its screen" screen 'Water level'
check "a question on it is told as one" menu 'What goes up first'
check "it tells what Claude Code can be told to do there" skills '"name":"recap"'; check "but not of an account nobody looks at" codes '^whose 404'
check "it tells the folders an oracle can be opened in" folders 'solis-oracle.*Solis|Solis.*solis-oracle'
check "but not of an account it does not look at" codes '^who 404'
check "nothing is opened in any other folder" codes '^where 404'
check "nor in a herdr session that does not run" codes '^team 404'
check "a folder Claude Code was never in is asked about" settled '^\{"trust"'
check "a terminal that was not opened here is left alone" codes '^strange 404'
check "a worktree is made for a chat that is there, and no other" codes '^branches 404' && check "its name keeps only what a branch can be called" branch '"made": ?"etc-rm-x-solis-[0-9]{1,2}[a-z]{3}-[a-z]{3}[0-9]{4}"' && check "and Claude Code is there" branched '"ready"'
check "what is not saved in one is told" unsaved '"files": ?2' && check "it is closed" codes '^job 200' && check "and only once" codes '^again 404' && check "an oracle's own chat is not" codes '^own 403'
check "after a yes the session is there" ready '"ready".*night-watch-oracle'
check "one at work does not sleep before the person knows" codes '^stirs 409' && check "and it says why" stirs 'it stirs: works' && check "of many at once, too" many "\"$(s 8)\":\[\"works\"\]" nobody
check "then it does" codes '^sleeps 200' && check "stands in the list asleep" asleep '^\["asleep","",true\]$' && check "is read as before" read 'Check the collar' && check "and wakes at a word" woke 'Good morning.*I am at this computer'
check "words arrive as they were typed" answer 'Is it cold\? \$\(id\)'
check "and are answered" answer 'I am at kim@attic\.example, in river'

# ── the app ──
if [ ${#devices[@]} -gt 0 ]; then
  a="${devices[0]}"; b="${devices[1]:-$a}"
  # the devices come through a stand-in for Tailscale: it answers 502 while the Mac's app is away
  far="http://127.0.0.1:$((port + 1))"; bun scripts/real/front.ts "$((port + 1))" "$port" > /dev/null 2>&1 & front=$!
  go() { scripts/ios.sh shot one "$1" "$out/$2.png" "" --lang en --server "$far/?pair=stage" --do "until=listed;$3" > "$out/$2" 2>&1; }
  first() {
    go "$a" talk1 "list;open=s:$(s 5);wait=1.5;draft=Is the camera on?;send;until=answered;wait=1;dump;open=s:$(s 4);wait=1;dump"
    go "$a" ask1 "open=s:$(s 6);until=ask;choose=Everything;until=here=as you chose. (Everything);dump"
    go "$a" clock1 "open=s:$(s 4);wait=1.5;draft=Pack the old records;send;until=ask;wait=3;shot=$out/clock-card.png;choose=Yes;until=here=done as you chose;dump"
    go "$a" look1 "open=s:$(s 5);wait=1.5;file=$out/look.png;wait=1.5;draft=Look at this;send;until=here=I see 1;wait=1;dump;pictures"
    go "$a" look2 "open=s:$(s 5);wait=2;dump;pictures"
    go "$a" boxes1 "open=s:$(s 4);wait=1.5;draft=Ask me several things;send;until=ask;wait=.6;boxes=Umbrella,Map+a good book;until=here=packed;dump"
  }
  second() { go "$b" others "open=s:$(s 1);wait=2;dump;page=screen;wait=2.5;nav"; go "$b" lost "open=s:$(s 7);wait=2;note=before;list;until=offline;note=lost;wait=2.5;list;wait=12;note=back;list"; }
  if [ "$a" = "$b" ]; then { first; second; } & runs=$!; else first & runs=$!; second & runs="$runs $!"; fi
  # when both have what they need the Mac's app goes, and another one comes
  for _ in $(seq 600); do grep -q 'NOTE before' "$out/lost" 2>/dev/null && [ -f "$out/ask1.png" ] && break; sleep 0.5; done
  sleep 1; ask /one/live '{"lasts":{}}' -N -m 2 | head -1 > "$out/told"; jq -c .marks "$out/told" > "$out/marks"; jq -c .written "$out/told" > "$out/wrote"; { kill "$(cat "$out/mac.pid")"; wait "$(cat "$out/mac.pid")"; } 2>/dev/null; sleep 5; mac 200 "wait=190" mac2.txt
  wait $runs
  check "the list has every chat, and what it said last" talk1 "ROW s:$(s 1) .*last=(All 48|Done)"
  check "a message goes through the Mac into that chat, and its answer comes back" talk1 'oracle sent .*I am at this computer, in home'
  check "the same oracle in the other place heard nothing of it" talk1 'oracle sent .*Up 4 cm in one hour'
  check "a terminal's question becomes a card, and that choice answers it" ask1 'done as you chose' 'waited in vain'
  check "one that counts down takes its answer, too" clock1 'done as you chose[.] [(]Yes[)]'
  check "a question with several answers becomes boxes, and they answer it" boxes1 'packed: Umbrella, Map, a good book\.'
  check "a picture goes from the device through the Mac into that chat" look1 'I see 1 picture\. I am at this computer'
  check "the next time the device has it out of the transcript" look2 'PICTURE image 300 x [0-9]+ from=the transcript'
  check "a transcript is read, with what other oracles wrote" others 'me sent .*I need yesterday'
  check "the terminal stands in the place of the messages" others 'page=screen'
  check "what was read on the device is read on the Mac" marks "$(s 5)"
  check "and whom one wrote to there is known here" wrote '"[^"]*@studio[^"]*/home":[0-9]{13}'
  check "without the Mac it says so" lost 'CONNECTION offline'
  check "and why: the app is not open there" lost 'CONNECTION .*not open'
  awk '/^NOTE back/{on=1} on' "$out/lost" > "$out/back"
  check "and comes back by itself" back 'CONNECTION online'
  # as a person has it, without steps: put away it hangs up, and the Mac looks around for nobody
  id="$(xcrun simctl list devices -j | jq -r --arg n "$a" '[.devices[][] | select(.state == "Booted" and (.name == $n or .udid == $n))][0].udid')"
  # (its own end of them: the stand-in keeps an idle one to the Mac for a while, as Tailscale does)
  lines() { lsof -nP -a -c OracleOne -iTCP:"$((port + 1))" -sTCP:ESTABLISHED 2>/dev/null | grep -c ESTABLISHED; }
  SIMCTL_CHILD_OC_NEXT_PAIR="$far/?pair=stage" xcrun simctl launch --terminate-running-process "$id" com.buildwithoracle.ocnext.one > /dev/null
  for _ in $(seq 60); do [ "$(lines)" -gt 0 ] && break; sleep 0.5; done; sleep 3; echo "open $(lines)" > "$out/away"
  xcrun simctl launch "$id" com.apple.Preferences > /dev/null; for _ in $(seq 90); do [ "$(lines)" = 0 ] && break; sleep 0.5; done; echo "away $(lines)" >> "$out/away"
  xcrun simctl launch "$id" com.buildwithoracle.ocnext.one > /dev/null; for _ in $(seq 20); do [ "$(lines)" -gt 0 ] && break; sleep 0.5; done; echo "again $(lines)" >> "$out/away"
  check "in front it has a line" away '^open [1-9]'
  check "put away it hangs up" away '^away 0'
  check "and has one again when somebody comes back" away '^again [1-9]'
fi
kill "$(cat "$out/mac.pid")" ${front:-} 2>/dev/null
echo "$n failed, $out"
exit "$n"
