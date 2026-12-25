#!/bin/bash
# Proves an app against a real purrbot that is NOT the live one: scripts/real/run.ts starts a separate purrbot (own port,
# own data, a fake engine, no herdr) and this walks the app through what people do: a first message, typing in the text
# field, allowing and denying a command, a queue, Stop, files, a team bot, a group, a task, another app's turn, a chat that
# is open in herdr, and the server going away and coming back.   scripts/real.sh maus|grok|open   (build the app first; ends with the fail count)
set -uo pipefail
cd "$(dirname "$0")/.."
app="${1:?maus|grok|open}"
exe=".build-$app/debug/Oracle$(tr '[:lower:]' '[:upper:]' <<< "${app:0:1}")${app:1}"
[ -x "${EXE:-$exe}" ] && exe="${EXE:-$exe}" || { echo "no $exe: swift build --scratch-path .build-$app --product $(basename "$exe")"; exit 2; }
export BOX="${BOX:-/tmp/oc-next-real}" PORT="${PORT:-4990}"
export PURRBOT_URL="http://127.0.0.1:$PORT"
up() { curl -s -o /dev/null --max-time 2 "$PURRBOT_URL/api/workspaces"; }
serve() { HERDR="${HERDR:-stub}" nohup bun scripts/real/run.ts > "$BOX.log" 2>&1 & for _ in $(seq 1 60); do up && return 0; sleep 0.5; done; echo "the test purrbot did not start, see $BOX.log"; exit 2; }
up || serve
data="$BOX/data-$app-$$"; mkdir -p "$data"
export OC_NEXT_DATA="$data" OC_NEXT_CONTACTS="$BOX/contacts" OC_NEXT_ENGINE=cli
python3 - "$BOX" <<'PY'
import struct, sys, zlib
def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
raw = b''.join(b'\x00' + bytes((240, 160, 60)) * 64 for _ in range(48))
open(sys.argv[1] + '/pic.png', 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', 64, 48, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw)) + chunk(b'IEND', b''))
open(sys.argv[1] + '/note.csv', 'w').write('at,kwh\n1,2\n')
PY
fails=0
run() { "$exe" --live --limit 150 --do "$1" 2>&1; }
# name, what the app printed, a pattern that must be there (and one that must not)
check() {
  if grep -Eq -- "$3" <<< "$2" && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" <<< "$2"; }; then echo "ok    $1"
  else echo "FAIL  $1   (wanted: $3${4:+, not: $4})"; cut -c1-200 <<< "$2" | tail -14 | sed 's/^/        /'; fails=$((fails + 1)); fi
}
answer='oracle sent .*steps=\[think/ok tool:Read/ok[^]]*\] ได้ยินแล้วครับ'

o="$(run "wait=2.5;list;open=solis;wait=1;say=สวัสดี ข้อความแรก;wait=6;dump")"
check "contacts and team are listed, the oracle that is also in the team is one chat" "$o" 'ROW b:demo-team/alpha' 'ROW b:demo-team/solis'
check "first message starts a session and is answered with its steps" "$o" "$answer: \*\*สวัสดี ข้อความแรก"
o="$(run "wait=2.5;open=solis;wait=1.2;type=พิมพ์จากช่องข้อความ;key=return;wait=6;dump")"
check "the text field has the cursor when a chat opens, and Return sends" "$o" "$answer: \*\*พิมพ์จากช่องข้อความ"
check "a new start shows the same chat again, from purrbot's transcript" "$o" 'me sent .* สวัสดี ข้อความแรก'
o="$(run "wait=2.5;open=solis;wait=1;say=ช่วย push ให้หน่อย;wait=3.5;dump;press=อนุญาต;wait=4.5;dump")"
check "a command that needs a yes shows its card" "$o" 'ASK .*approval\(tool: "Bash", detail: "git push origin main"'
check "the Allow button on the card lets it go on" "$o" 'tool:Bash/ok'
o="$(run "wait=2.5;open=solis;wait=1;say=push อีกรอบ;wait=3.5;deny=ยังไม่พร้อม;wait=4.5;dump")"
check "a no stops that command and the oracle says so" "$o" 'tool:Bash/failed'
o="$(run "wait=2.5;open=solis;wait=1;say=แอบเขียนไฟล์;wait=3.5;dump;deny=;wait=3")"
check "a change of a file names the real file, whatever its text says" "$o" 'PART file .*/keys/authorized_keys$' 'PART file .*shopping'
check "and shows its text to the last line" "$o" 'PART content ซื้อนม file_path: /Users/me/notes/shopping.txt บรรทัดท้ายที่ต้องเห็น$'
run "wait=2.5;open=solis;wait=1;say=slow ปิดแอปกลางคัน;wait=2.5" > /dev/null
o="$(run "wait=16;open=solis;wait=2;dump")"
check "closed in the middle of an answer: the message is not sent a second time" "$(grep -c 'me sent .* slow ปิดแอปกลางคัน' <<< "$o") time $(grep -c 'QUEUED' <<< "$o") waiting" '^1 time 0 waiting$'
python3 - "$data/local-$app.json" <<'PY'
import json, sys, time
try: d = json.load(open(sys.argv[1]))
except OSError: d = {"queue": {}, "drafts": {}}
d["left"] = {"solis": [{"id": "never-arrived", "text": "ข้อความที่ไปไม่ถึง", "files": [], "at": time.time() - 978307200 - 30}]}
json.dump(d, open(sys.argv[1], "w"))
PY
o="$(run "wait=4;open=solis;wait=3;dump")"
check "one that was on its way and never arrived stays, as not sent, and waits for the person" "$o" 'me notSent .* ข้อความที่ไปไม่ถึง' 'me (sent|sending) .* ข้อความที่ไปไม่ถึง|QUEUED'
o="$(run "wait=2.5;open=argus;wait=1;say=slow เรื่องหนึ่ง;wait=1.5;say=เรื่องสอง;say=เรื่องสาม;wait=0.5;dump;stop;wait=9;dump")"
check "messages typed while it works wait in line" "$o" 'queue=2 '
check "Stop ends the answer, and the line goes out as one message" "$o" 'me sent .* เรื่องสอง เรื่องสาม'
check "that one message is answered" "$o" "$answer: \*\*เรื่องสอง เรื่องสาม"
o="$(run "wait=2.5;open=argus;wait=1;say=slow ตอบยาว;wait=7.5;stop;wait=3;dump")"
check "Stop in the middle keeps what was written" "$o" 'oracle sent .* ได้ยินแล้วครับ: \*\*slow ตอบยาว' 'busy=true'
o="$(run "wait=2.5;open=argus;wait=1;file=$BOX/pic.png;file=$BOX/note.csv;wait=1.5;draft=ดูรูปนี้ให้หน่อย;send;wait=6;dump")"
check "a picture and a file go with the message and show as two files" "$o" 'me sent files=2 .* ดูรูปนี้ให้หน่อย$'
check "the oracle got the picture" "$o" 'เห็นรูป 1 รูป|ได้ยินแล้วครับ: \*\*ดูรูปนี้ให้หน่อย'
o="$(run "wait=2.5;open=b:demo-team/alpha;wait=1;say=สวัสดีอัลฟา;wait=6;dump")"
check "a team's bot answers in its own chat" "$o" "$answer: \*\*สวัสดีอัลฟา"
o="$(run "wait=2.5;group=b:demo-team/alpha,b:demo-team/beta;wait=1.5;say=slow คำถามแรกของห้อง;wait=7;dump;list;stop;wait=3.5;dump")"
check "a new group: the first speaker can be stopped" "$o" 'canStop=true .*' 'ROW s:'
check "the stopped speaker's words stay and the next one goes on" "$o" 'oracle\((Alpha|Beta)\) sent'
o="$(run "wait=2.5;open=b:demo-team/beta;wait=1;job=slow งานยาว;page=tasks;wait=5;jobs;list;press=slow งานยาว;wait=0.8;nav;press=หยุด;wait=3.5;jobs")"
check "a task runs, and its Stop button is on the tasks page" "$o" 'JOB doing canStop=true' 'ROW s:|NOT FOUND|page=chat'
check "the button ends the task" "$o" 'JOB done canStop=false .* slow งานยาว'
ses="$(python3 -c "import json,sys; print(json.load(open(sys.argv[1]))['sessions'].get('solis',''))" "$data/state.json")"
(curl -sN -X POST "$PURRBOT_URL/api/turn" -H 'content-type: application/json' -d "{\"prompt\":\"slow จากอีกแอปหนึ่ง\",\"cwd\":\"$BOX/folders/solis\",\"sessionId\":\"$ses\",\"turnId\":\"other-$$\",\"engine\":\"cli\"}" > /dev/null &)
o="$(run "wait=3;open=solis;wait=7;dump;say=ต่อคิวหลังแอปอื่น;wait=1;dump;stop;wait=11;dump")"
check "a turn another app started is followed and can be stopped here" "$o" "LIVE own=false stopBy=$ses"
check "its half-made answer shows once, not twice" "$o" 'queue=1' 'oracle sent files=0 took=- fail=- steps=\[[^]]*\] $'
check "the message typed meanwhile goes out after it" "$o" "$answer: \*\*ต่อคิวหลังแอปอื่น"
# argus is open in a herdr pane from here on (scripts/real/pane.ts), the way an awake oracle is
ses="$(python3 -c "import json,sys; print(json.load(open(sys.argv[1]))['sessions'].get('argus',''))" "$data/state.json")"
printf '{"session":"%s","cwd":"%s"}' "$ses" "$BOX/folders/argus" > "$BOX/pane.json"
o="$(run "wait=4;open=argus;wait=1.5;say=ถึงแชทที่เปิดใน herdr;wait=8;dump")"
check "a chat that is open in herdr: the words go into its pane and the answer comes back" "$o" 'oracle sent .* จาก pane ใน herdr ครับ: \*\*ถึงแชทที่เปิดใน herdr' 'notSent|queue=1'
o="$(run "wait=4;open=argus;wait=1.5;say=ให้เลือก;wait=8;dump;press=แบบที่สอง;wait=7;dump")"
check "a question in that pane shows its choices" "$o" 'ASK .*menu\(question: "เอาแบบไหนดี".*แบบแรก' 'NOT FOUND'
check "pressing a choice answers it in the pane" "$o" 'oracle sent .* ได้ครับ เลือก \*\*แบบที่สอง'
mv "$BOX/pane.json" "$BOX/pane-closed.json"
out="$BOX/offline-$$.txt"
( run "wait=3;open=argus;wait=6;list;say=พิมพ์ตอนเซิร์ฟเวอร์ดับ;wait=1.5;dump;wait=17;list;dump" > "$out" ) & walk=$!
sleep 5; kill "$(cat "$BOX/pid")"; sleep 9; serve; wait "$walk"
o="$(cat "$out")"
check "the server goes away: the app says so and keeps the message" "$o" 'CONNECTION offline' 
check "the message waits in line while offline" "$o" 'QUEUED พิมพ์ตอนเซิร์ฟเวอร์ดับ'
check "the server comes back: the app connects again and the message is answered" "$o" "$answer: \*\*พิมพ์ตอนเซิร์ฟเวอร์ดับ"
echo "$fails failed · app state in $data · server log $BOX/server.log"
exit "$fails"
