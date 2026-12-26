#!/bin/bash
# What scripts/real.sh does for the Mac apps, for an app on a simulator: it talks to a separate purrbot (own port, own
# data, a fake engine; never the live one) through what people do on a phone: pairing, a first message, allowing and
# denying, a queue, Stop, files, a team, a group, a task, an answer that ends while iOS has put the app to sleep, the app
# closed in the middle of an answer, the server going away and coming back, and a computer that wants to be paired again.
#   scripts/real-ios.sh maus|grok|open DEVICE   (build the app first; ends with the fail count; about six minutes)
set -uo pipefail
cd "$(dirname "$0")/.."
look="${1:?maus|grok|open}"; device="${2:?a simulator}"
case "$look" in maus | grok | open) ;; *) echo "maus, grok or open" >&2; exit 2 ;; esac
id="$(xcrun simctl list devices available -j | python3 -c 'import json,sys; l = sorted((d["state"] != "Booted", d["udid"]) for l in json.load(sys.stdin)["devices"].values() for d in l if sys.argv[1] in (d["udid"], d["name"])); print(l[0][1] if l else "")' "$device")"
[ -n "$id" ] || { echo "no simulator called $device" >&2; exit 2; }
# Every run starts from nothing: a box and an address of its own (the app keeps what it knows per address). A phone lists
# the folders one worked in, but not throw-away ones: so the box is not under /tmp. It stays, for its logs.
export BOX="$HOME/.cache/oc-next-real/$look-$(date +%m%d-%H%M%S)-$$" PORT
# (from the system: two runs begun in the same second got the same number from $RANDOM)
free() { python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])'; }
PORT="$(free)"; door="$(free)"
# the fake engine answers once and ends: no process to keep warm (simctl hands this on to the app as OC_NEXT_ENGINE)
export SIMCTL_CHILD_OC_NEXT_ENGINE=cli
url="http://127.0.0.1:$PORT"; app="com.buildwithoracle.ocnext.$look"
# it answers, and it is the one of this run
up() { curl -s -o /dev/null --max-time 2 "$url/api/workspaces" && lsof -nP -a -p "$(cat "$BOX/pid" 2> /dev/null || echo 0)" -iTCP:"$PORT" -sTCP:LISTEN > /dev/null 2>&1; }
serve() { HERDR=stub nohup bun scripts/real/run.ts > "$BOX/run.log" 2>&1 & server=$!; for _ in $(seq 1 120); do up && return 0; kill -0 $server 2> /dev/null || break; sleep 0.5; done; echo "the test purrbot did not start:"; tail -3 "$BOX/run.log"; exit 2; }
trap 'kill ${server:-} ${front:-} $(cat "$BOX/pid" 2> /dev/null) 2> /dev/null' EXIT
mkdir -p "$BOX"; serve
nohup bun scripts/real/front.ts "$door" "$PORT" > "$BOX/door.log" 2>&1 & front=$!
python3 - "$BOX" <<'PY'
import struct, sys, zlib
def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
raw = b''.join(b'\x00' + bytes((240, 160, 60)) * 64 for _ in range(48))
open(sys.argv[1] + '/pic.png', 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', 64, 48, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw)) + chunk(b'IEND', b''))
open(sys.argv[1] + '/note.csv', 'w').write('at,kwh\n1,2\n')
PY
# work done on the computer earlier, in a folder no team has: the phone must find it by itself
curl -sN -X POST "$url/api/turn" -H 'content-type: application/json' -d "{\"prompt\":\"งานที่ทำบนคอมเมื่อวาน\",\"cwd\":\"$BOX/folders/argus\",\"turnId\":\"real-$RANDOM$RANDOM\",\"engine\":\"cli\"}" > /dev/null
# The simulator is ours from before the app is put on it until the end (one place for all checkouts of this computer: another one
# would put its own app there in between)
# (asked once a second: lockf's own waiting takes a third of a core)
mkdir -p "$HOME/.cache/oc-next-ios"; exec 9> "$HOME/.cache/oc-next-ios/$id.lock"; asked=0; until lockf -s -t 0 9; do [ $((asked += 1)) -lt 1200 ] || { echo "$device is busy for 20 minutes" >&2; exit 2; }; sleep 1; done
OC_NEXT_HELD="$id" scripts/ios.sh run "$look" "$id" --do "wait=0" > /dev/null || exit 2
data="$(xcrun simctl get_app_container "$id" "$app" data)/Library/Application Support/oc-next/127.0.0.1-$PORT"
fails=0; s=solis
# opens the app, does the steps, and ends at the app's own word that they are done, or when it says nothing any more
begin() { # steps, address
  xcrun simctl launch --console-pty --terminate-running-process "$id" "$app" --server "${2:-$url}" --do "$1" 2>&1 | {
    t=60; while IFS= read -r -t $t l; do l="${l%$'\r'}"; echo "$l"; case "$l" in *"STAGE begins"*) t=240 ;; "STAGE done") break ;; esac; done
    [ "${l:-}" = "STAGE done" ] || echo "STAGE never said that it is done"
    xcrun simctl terminate "$id" "$app" > /dev/null 2>&1
  }
}
run() { begin "until=listed;$1" "${2:-}"; }
# until a file has these words, two minutes at most
sees() { for _ in $(seq 1 400); do grep -qrs -- "$2" "$1" && return 0; sleep 0.3; done; echo "FAIL  waited in vain for: $2"; fails=$((fails + 1)); }
check() {
  if grep -Eq -- "$3" <<< "$2" && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" <<< "$2"; }; then echo "ok    $1"
  else
    echo "FAIL  $1   (wanted: $3${4:+, not: $4})"; fails=$((fails + 1))
    { grep -aE -m1 -B2 -A12 'STAGE crashed' <<< "$2" || tail -14 <<< "$2"; } | cut -c1-200 | sed 's/^/        /'
  fi
}
answer='oracle sent .*steps=\[think/ok tool:Read/ok[^]]*\] ได้ยินแล้วครับ'

# a phone does not come from this computer: it needs the key of `purrbot pair`
curl -s -o /dev/null "http://127.0.0.1:$door/api/info"; sees "$BOX/config/pair-token" .; key="$(tr -d '\n' < "$BOX/config/pair-token")"
o="$(begin "until=unpaired;list;note=refused" "http://127.0.0.1:$door")"
grep -q 'STAGE begins' <<< "$o" || { echo "the app does not begin its steps. On an iPad an earlier run may have left a chat's own window open, and only that one came: xcrun simctl uninstall $id $app"; exit 2; }
check "a phone without the key sees nothing, and is told why" "$o" 'NOTE refused' 'ROW|in vain'
o="$(run "open=argus;until=answered;say=จากมือถือที่จับคู่แล้ว;until=answered;dump" "http://127.0.0.1:$door/?pair=$key")"
check "with the link of 'purrbot pair' it is let in" "$o" "$answer: \*\*จากมือถือที่จับคู่แล้ว"

o="$(run "list;open=argus;until=answered;dump")"
check "the phone lists the folder worked in on the computer" "$o" 'ROW argus\.[a-z0-9]+ \[oracle\]'
check "and the team, each of its bots once" "$(grep -c 'ROW .* \[bot\]' <<< "$o")" '^3$'
check "and shows what was said there" "$o" 'me sent .* งานที่ทำบนคอมเมื่อวาน'
o="$(run "open=argus;until=answered;say=ต่อจากมือถือ;until=answered;dump")"
check "it goes on in the same conversation" "$o" "$answer: \*\*ต่อจากมือถือ"
check "with everything that was said before" "$o" 'me sent .* งานที่ทำบนคอมเมื่อวาน'
# purrbot marks a bot's new session as the bot's only when its first turn has ended; the chat must not change meanwhile
o="$(run "open=$s;say=ช่วย push ให้หน่อย;until=ask;wait=2;list;dump;allow;until=answered;dump")"
check "a team's bot stays the same chat during its first answer" "$(grep -E '^(ROW|DUMP) solis' <<< "$o" | awk '{ print $2 }' | sort -u | grep -c .) $(grep -c 'ROW solis.* \[bot\]' <<< "$o")" '^1 1$'
check "a command that needs a yes is told in full" "$o" 'PART main git push origin main'
check "allowing it lets it go on" "$o" 'tool:Bash/ok'
sid="$(grep -oE 'DUMP solis\.[a-z0-9]+' <<< "$o" | head -1 | cut -c6-)"
o="$(run "open=$s;until=answered;say=push อีกรอบ;until=ask;deny=ยังไม่พร้อม;until=answered;dump")"
check "a no stops that command, and it does not count as one that ran" "$o" 'tool:Bash/denied' 'NO ASK|waited in vain'
check "and the oracle hears why" "$(grep -rhoE 'denied: The human said no: ยังไม่พร้อม' "$BOX/claude/projects" | head -1)" ': ยังไม่พร้อม$'
o="$(run "open=$s;until=answered;say=แอบเขียนไฟล์;until=ask;dump;deny=;until=answered")"
check "a change of a file names the real file" "$o" 'PART file .*/keys/authorized_keys$' 'PART file .*shopping'
o="$(run "open=argus;until=answered;say=กลับด้าน;until=ask;dump;deny=;until=answered;say=เลขใหญ่ <Button disabled>บันทึก</Button> ทำไมไม่เทา;until=answered;dump")"
check "a character that turns the reading direction is written out" "$o" 'PART main open report⟨U\+202E⟩fdp\.sh$'
check "a number larger than any Int does not end the app, and a message that looks like HTML stays" "$o" 'me sent .* <Button disabled>บันทึก</Button> ทำไมไม่เทา$'
o="$(run "open=argus;until=answered;topic;say=เรื่องใหม่จากมือถือ;until=answered;dump;open=argus;until=answered;dump")"
check "a new topic is answered" "$o" "$answer: \*\*เรื่องใหม่จากมือถือ"
check "and the oracle's own chat stays what it was" "${o##*DUMP }" 'me sent .* งานที่ทำบนคอมเมื่อวาน' 'เรื่องใหม่จากมือถือ'
o="$(run "open=argus;until=answered;say=พังก่อนเริ่ม ข้อความสำคัญ;until=lost;dump;retry;until=answered;dump")"
check "Claude Code ended before it began: the message stays, as not sent" "$o" 'me notSent .* พังก่อนเริ่ม ข้อความสำคัญ$'
check "and goes out once with Try again" "$(grep -c 'me sent .* พังก่อนเริ่ม ข้อความสำคัญ$' <<< "${o##*DUMP }") $(grep -c 'notSent' <<< "${o##*DUMP }")" '^1 0$'
run "open=argus;until=answered;say=พังก่อนเริ่ม;until=lost" > /dev/null
o="$(run "open=argus;wait=3;dump;retry;until=answered")"
check "a short one that did not get through is still there at the next start" "$o" 'me notSent .* พังก่อนเริ่ม$'
# (the front door drops this line once, while purrbot goes on with the work)
o="$(begin "until=listed;open=argus;until=answered;topic;say=ตัดสาย งานของหัวข้อใหม่;until=here=ได้ยินแล้วครับ: **ตัดสาย;wait=1;dump" "http://127.0.0.1:$door/?pair=$key")"
check "the line breaks before the first word in a new topic: its answer is found all the same" "$o" "$answer: \*\*ตัดสาย งานของหัวข้อใหม่" 'waited in vain'
check "and the work was done once" "$(grep -c '^  me .* ตัดสาย งานของหัวข้อใหม่$' <<< "$o") $(grep -rl 'ตัดสาย งานของหัวข้อใหม่' "$BOX/claude/projects" | wc -l | tr -d ' ')" '^1 1$'
# work begun on the computer asks for a yes, and the phone gives it
own="$(run "open=argus;until=answered;dump" | grep -oE 'session=[0-9a-f-]{36}' | head -1 | cut -c9-)"
( sleep 5; curl -sN -X POST "$url/api/turn" -H 'content-type: application/json' -d "{\"prompt\":\"slow push จากคอม\",\"cwd\":\"$BOX/folders/argus\",\"sessionId\":\"$own\",\"turnId\":\"other-$$\",\"engine\":\"cli\"}" > /dev/null ) &
o="$(run "open=argus;until=answered;until=ask;wait=.5;dump;note=asked;allow;wait=1;list;until=answered;dump")"
check "and what waits for a yes has no tick yet" "${o%%NOTE asked*}" 'me sent .* slow push จากคอม' 'tool:Bash/ok'
check "a yes to work begun on the computer: its row says at once that it goes on" "$(grep 'ROW argus' <<< "$o")" '\[oracle\] working'
o="$(run "open=b:demo-team/alpha;say=slow หยุดทันทีที่ส่ง;wait=.4;stop;wait=7;dump")"
# (left alone, the answer takes a minute and then says how long it took)
check "Stop right after sending keeps the message, and ends the work" "$o" 'me (sent|notSent) .* slow หยุดทันทีที่ส่ง$' 'busy=true|LIVE'
o="$(run "open=argus;until=answered;say=slow เรื่องหนึ่ง;until=words;say=เรื่องสอง;say=เรื่องสาม;wait=.5;dump;stop;until=answered;dump")"
check "messages typed while it works wait in line" "$o" 'queue=2 '
check "Stop ends the answer, and the line goes out as one message" "$o" 'me sent .* เรื่องสอง เรื่องสาม' 'took=[0-9].*[*][*]slow เรื่องหนึ่ง'
o="$(run "open=argus;until=answered;say=slow หยุดกลางคำตอบ;until=words;wait=1;stop;until=answered;wait=1;dump;say=/help;until=answered;dump")"
check "Stop in the middle keeps what was written, and is no failure" "$o" 'oracle sent .* ได้ยินแล้วครับ: \*\*slow หยุดกลางคำตอบ' 'fail=Failure|took=[0-9].*[*][*]slow หยุดกลางคำตอบ'
check "what Claude Code answers by itself stays, with its question" "$(grep -cE '(me|oracle) sent .*/help$' <<< "$o")" '^2$'
o="$(run "open=argus;until=answered;file=$BOX/pic.png;file=$BOX/note.csv;wait=1.5;draft=ดูรูปนี้ให้หน่อย;send;until=answered;file=$BOX/pic.png;wait=1;send;until=answered;dump")"
# (what arrived stands in Claude Code's own transcripts: its answer counts the pictures it was given, and a file is named with the question)
check "a picture and a file go with the message, and arrive" "$(grep -c 'me sent files=2 .* ดูรูปนี้ให้หน่อย$' <<< "$o") $(grep -rhoE '[*][*]ดูรูปนี้ให้หน่อย.*เห็นรูป 1 รูป' "$BOX/claude/projects" | wc -l | tr -d ' ') $(grep -rhoE 'ดูรูปนี้ให้หน่อย[^"]*Attached files: [^"]*note[.]csv' "$BOX/claude/projects" | wc -l | tr -d ' ')" '^1 1 [1-9]$'
check "a picture sent without a word stands there once, with no words of ours" "$(grep -cE 'me sent files=1 .*steps=\[\] $' <<< "$o") $(grep -c 'me sent .*see the attached' <<< "$o")" '^1 0$'
o="$(run "group=b:demo-team/alpha,b:demo-team/beta;wait=1.5;say=slow คำถามแรกของห้อง;until=busy;stop;until=here=stopped;until=busy;dump;stop;wait=3")"
check "a new group: its first speaker can be stopped at once, that is no failure, and the next one goes on" "$o" 'busy=true canStop=true' 'fail=Failure|waited in vain'
o="$(run "group=b:demo-team/alpha,b:demo-team/beta;wait=1.5;say=ช่วย push กันหน่อย;until=ask;dump;allow;wait=1;until=ask;allow;until=answered;until=here=: allowed;dump")"
check "what one of a group wants to run is asked in the group, and goes on with a yes" "$o" 'oracle\(Alpha\) sent' 'waited in vain'
o="$(run "open=b:demo-team/beta;job=push งานที่ต้องขอ;until=ask;dump;allow;until=jobdone;jobs")"
check "what a task wants to run is asked in the chat of its oracle, and it goes on with a yes" "$o" 'JOB done .* push งานที่ต้องขอ' 'waited in vain'
o="$(run "open=b:demo-team/beta;job=slow งานยาว;until=job;jobs;jobstop;wait=8;note=stopped;jobs;list")"
check "a task runs" "$o" 'JOB doing canStop=true'
# (purrbot calls it done with the words written so far, and failed when there were none yet)
check "and is stopped" "${o#*NOTE stopped}" 'JOB (done canStop=false .* slow งานยาว|failed canStop=false .* slow งานยาว => คุณกดหยุดงานนี้)'
check "what was said in it stands with the task, not in the oracle's own chat" "$(grep -E '^ROW ' <<< "$o")" 'ROW beta' 'งานยาว|purrbot task|ROW s:'
# iOS puts an app in the back to sleep after half a minute; this answer takes a minute
( run "open=argus;until=answered;say=slow ตอบตอนแอปหลับอยู่;until=words;note=asked;until=answered;dump" > "$BOX/away.txt" ) & walk=$!
sees "$BOX/away.txt" "NOTE asked"; xcrun simctl launch "$id" com.apple.Preferences > /dev/null
sees "$BOX/claude/projects" 'ได้ยินแล้วครับ: \*\*slow ตอบตอนแอปหลับอยู่'; sleep 2; xcrun simctl launch "$id" "$app" > /dev/null; wait "$walk"
check "an answer that ended while the app was asleep is there when it is opened again" "$(cat "$BOX/away.txt")" "$answer: \*\*slow ตอบตอนแอปหลับอยู่"
check "and the message went out once" "$(grep -c '^  me .* slow ตอบตอนแอปหลับอยู่$' "$BOX/away.txt")" '^1$'
run "open=$s;until=answered;say=slow ปิดแอปกลางคัน;until=words" > /dev/null
o="$(run "open=$s;until=here=ปิดแอปกลางคัน;wait=3;dump;stop;until=answered")"
check "closed in the middle of an answer: the message is not sent a second time" "$(grep -c '^  me .* slow ปิดแอปกลางคัน$' <<< "$o") time $(grep -c 'QUEUED' <<< "$o") waiting" '^1 time 0 waiting$'
python3 - "$data/local-$look.json" "$sid" <<'PY'
import json, sys, time
try: d = json.load(open(sys.argv[1]))
except OSError: d = {"queue": {}, "drafts": {}}
d["left"] = {sys.argv[2]: [{"id": "never-arrived", "text": "ข้อความที่ไปไม่ถึง", "files": [], "at": time.time() - 978307200 - 30}]}
json.dump(d, open(sys.argv[1], "w"))
PY
o="$(run "open=$s;until=here=ข้อความที่ไปไม่ถึง;wait=3;dump")"
check "one that never arrived stays, as not sent, and waits for the person" "$o" 'me notSent .* ข้อความที่ไปไม่ถึง' 'me (sent|sending) .* ข้อความที่ไปไม่ถึง|QUEUED'
( run "open=argus;until=answered;note=ready;until=offline;say=พิมพ์ตอนเซิร์ฟเวอร์ดับ;file=$BOX/pic.png;draft=รูปที่เลือกตอนเซิร์ฟเวอร์ดับ;send;wait=1.5;dump;note=said;until=here=รูปที่เลือกตอนเซิร์ฟเวอร์ดับ;until=answered;dump" > "$BOX/offline.txt" ) & walk=$!
sees "$BOX/offline.txt" "NOTE ready"; kill "$(cat "$BOX/pid")"; sees "$BOX/offline.txt" "NOTE said"; serve; wait "$walk"
o="$(cat "$BOX/offline.txt")"
check "the server goes away: the app says so and keeps the message" "$o" 'QUEUED พิมพ์ตอนเซิร์ฟเวอร์ดับ' 'waited in vain'
check "the server comes back: the message is answered" "$o" "$answer: \*\*พิมพ์ตอนเซิร์ฟเวอร์ดับ"
check "a picture picked meanwhile goes up then, and its message with it" "$(grep -c 'me sent files=1 .* รูปที่เลือกตอนเซิร์ฟเวอร์ดับ$' <<< "$o") $(grep -rhoE '[*][*][^*"]*รูปที่เลือกตอนเซิร์ฟเวอร์ดับ[*][*].*เห็นรูป 1 รูป' "$BOX/claude/projects" | wc -l | tr -d ' ')" '^1 1$'
# Somebody works in that folder on the computer, in a new talk, and it asks for something, while the oracle's own chat is open here: that
# has a row of its own. Whoever opens it keeps it as long as they stay, and what they typed goes along into the oracle's chat afterwards
ses="$(uuidgen | tr '[:upper:]' '[:lower:]')"
there() { curl -sN -X POST "$url/api/turn" -H 'content-type: application/json' -d "{\"prompt\":\"$1\",\"cwd\":\"$BOX/folders/$2\",\"turnId\":\"real-$RANDOM$RANDOM\",\"engine\":\"cli\"${3:+,\"sessionId\":\"$3\"}}" > /dev/null; }
( run "open=argus;until=answered;note=ready;open=s:$ses;until=ask;draft=ยังไม่ได้ส่ง;note=open;wait=8;note=still;dump;allow;until=answered;open=$s;wait=2;open=argus;until=answered;note=moved;field;dump" > "$BOX/row.txt" ) & walk=$!
sees "$BOX/row.txt" "NOTE ready"; there "push จากคอม" argus "$ses" &
# (a talk in another folder makes the app read purrbot's list again)
sees "$BOX/row.txt" "NOTE open"; there "งานอื่นจากคอม" beta; wait "$walk"; o="$(cat "$BOX/row.txt")"
check "a running talk that is open stays, with its request" "$(sed '1,/NOTE still/d; /NOTE moved/,$d' <<< "$o" | tr '\n' ' ')" "^DUMP s:$ses .*PART main git push origin main" 'NO ASK|waited in vain'
check "and moves over whole into the oracle's chat: its answer, and the words not sent yet" "$(sed '1,/NOTE moved/d' <<< "$o" | tr '\n' ' ')" "^FIELD .* draft \"ยังไม่ได้ส่ง\".*DUMP argus\\.[a-z0-9]+ .*session=$ses .*tool:Bash/ok\\] ได้ยินแล้วครับ: \\*\\*push จากคอม" 'waited in vain'
# everything above asks the app what it knows. Here a finger looks for the button
there "push ด้วยนิ้ว" argus "$ses" &
for _ in $(seq 1 100); do curl -s "$url/api/approvals" | grep -q '"session"' && break; sleep 0.3; done
o="$(OC_NEXT_HELD="$id" scripts/ios.sh tap "$look" "$id" "wait=3;tap=allow;wait=2" --server "$url" --do "until=listed;open=argus" 2>&1)"
check "the card of a command that needs a yes is on the screen, and a finger on Allow lets it go on" "$o"$'\n'"left: $(curl -s "$url/api/approvals")" '^left: \[\]$' 'NOT FOUND|COVERED'
check "it rests when nobody does anything, in the list and in a chat" "$(for w in list chat; do OC_NEXT_HELD="$id" scripts/ios.sh idle "$look" "$id" --server "$url" --do "until=listed;open=argus;until=answered;column=$w"; done | sed -E 's/^(0\.[0-9]|1\.0) .*/quiet/' | sort | uniq -c | xargs)" '^2 quiet$'
kill "$(cat "$BOX/pid")"; o="$(begin "until=offline;list")"
check "opened while the computer is away: the list is there as it was" "$(grep -cE '^ROW (argus|solis|alpha|beta)\.[a-z0-9]+ \[(oracle|bot)\]' <<< "$o") $(grep -c 'waited in vain' <<< "$o")" '^4 0$'
echo "$fails failed · app state in $data · server log $BOX/server.log"
exit "$fails"
