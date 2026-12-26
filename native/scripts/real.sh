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
up || { serve; trap 'kill "$(cat "$BOX/pid")" 2> /dev/null' EXIT; }
data="$BOX/data-$app-$$"; mkdir -p "$data"
export OC_NEXT_DATA="$data" OC_NEXT_CONTACTS="$BOX/contacts" OC_NEXT_ENGINE=cli
python3 - "$BOX" <<'PY'
import struct, sys, zlib
def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
raw = b''.join(b'\x00' + bytes((240, 160, 60)) * 64 for _ in range(48))
open(sys.argv[1] + '/pic.png', 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', 64, 48, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw)) + chunk(b'IEND', b''))
open(sys.argv[1] + '/note.csv', 'w').write('at,kwh\n1,2\n')
open(sys.argv[1] + '/page.pdf', 'wb').write(b'%PDF-1.4\n1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj 2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj 3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 200 200]>>endobj trailer<</Root 1 0 R>>\n')
PY
fails=0
# until a file has these words, a minute at most
sees() { for _ in $(seq 1 200); do grep -qs -- "$2" "$1" && return 0; sleep 0.3; done; echo "FAIL  waited in vain for: $2"; fails=$((fails + 1)); }
run() { "$exe" --live --limit 150 --do "$1" 2>&1; }
# name, what the app printed, a pattern that must be there (and one that must not)
check() {
  if grep -Eq -- "$3" <<< "$2" && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" <<< "$2"; }; then echo "ok    $1"
  else echo "FAIL  $1   (wanted: $3${4:+, not: $4})"; cut -c1-200 <<< "$2" | tail -14 | sed 's/^/        /'; fails=$((fails + 1)); fi
}
answer='oracle sent .*steps=\[think/ok tool:Read/ok[^]]*\] ได้ยินแล้วครับ'

o="$(run "wait=2.5;list;open=solis;wait=1;say=สวัสดี ข้อความแรก;until=answered;dump")"
check "contacts and team are listed, the oracle that is also in the team is one chat" "$o" 'ROW b:demo-team/alpha' 'ROW b:demo-team/solis'
check "first message starts a session and is answered with its steps" "$o" "$answer: \*\*สวัสดี ข้อความแรก"
o="$(run "wait=2.5;open=solis;wait=1.2;type=พิมพ์จากช่องข้อความ;key=return;until=busy;until=answered;dump")"
check "the text field has the cursor when a chat opens, and Return sends" "$o" "$answer: \*\*พิมพ์จากช่องข้อความ"
check "a new start shows the same chat again, from purrbot's transcript" "$o" 'me sent .* สวัสดี ข้อความแรก'
o="$(run "wait=2.5;open=solis;wait=1;say=ช่วย push ให้หน่อย;until=ask;wait=.8;dump;press=อนุญาต;until=answered;dump")"
check "a command that needs a yes shows its card" "$o" 'ASK .*approval\(tool: "Bash", detail: "git push origin main"'
check "the Allow button on the card lets it go on" "$o" 'tool:Bash/ok'
o="$(run "wait=2.5;open=solis;wait=1;say=push อีกรอบ;until=ask;deny=ยังไม่พร้อม;until=answered;dump")"
check "a no stops that command, and it does not count as one that ran" "$o" 'tool:Bash/denied'
o="$(run "wait=2.5;open=solis;wait=1;say=แอบเขียนไฟล์;until=ask;dump;deny=;until=answered")"
check "a change of a file names the real file, whatever its text says" "$o" 'PART file .*/keys/authorized_keys$' 'PART file .*shopping'
check "and shows its text to the last line" "$o" 'PART content ซื้อนม file_path: /Users/me/notes/shopping.txt บรรทัดท้ายที่ต้องเห็น$'
o="$(run "wait=2.5;open=solis;wait=1;say=กลับด้าน;until=ask;dump;deny=;until=answered;say=เลขใหญ่ <Button disabled>บันทึก</Button> ทำไมไม่เทา;until=answered;dump")"
check "a character that turns the reading direction is written out" "$o" 'PART main open report⟨U\+202E⟩fdp\.sh$'
check "a number larger than any Int does not end the app" "$o" 'tool:mcp__chain__transfer/ok'
check "a message that looks like HTML stays" "$o" 'me sent .* <Button disabled>บันทึก</Button> ทำไมไม่เทา$'
o="$(run "wait=2.5;open=solis;wait=1;say=พังก่อนเริ่ม ข้อความสำคัญ;until=lost;dump;retry;until=answered;dump")"
check "Claude Code ended before it began: the message stays, as not sent" "$o" 'me notSent .* พังก่อนเริ่ม ข้อความสำคัญ$'
check "and goes out once with Try again" "$(grep -c 'me sent .* พังก่อนเริ่ม ข้อความสำคัญ$' <<< "${o##*DUMP }") $(grep -c 'notSent' <<< "${o##*DUMP }")" '^1 0$'
run "wait=2.5;open=solis;wait=1;say=พังก่อนเริ่ม;until=lost" > /dev/null
o="$(run "wait=2.5;open=solis;wait=2;dump;retry;until=answered")"
check "a short one that did not get through is still there at the next start" "$o" 'me notSent .* พังก่อนเริ่ม$'
o="$(run "wait=2.5;open=b:demo-team/alpha;wait=1;say=slow หยุดทันทีที่ส่ง;wait=.4;stop;wait=6;dump")"
# (left alone, the answer takes a minute and then says how long it took)
check "Stop right after sending keeps the message, and ends the work" "$o" 'me (sent|notSent) .* slow หยุดทันทีที่ส่ง$' 'busy=true|LIVE'
run "wait=2.5;open=solis;wait=1;say=slow ปิดแอปกลางคัน;until=words" > /dev/null
o="$(run "wait=2.5;open=solis;until=answered;dump")"
check "closed in the middle of an answer: the message is not sent a second time" "$(grep -c '^  me .* slow ปิดแอปกลางคัน$' <<< "$o") time $(grep -c 'QUEUED' <<< "$o") waiting" '^1 time 0 waiting$'
python3 - "$data/local-$app.json" <<'PY'
import json, sys, time
try: d = json.load(open(sys.argv[1]))
except OSError: d = {"queue": {}, "drafts": {}}
d["left"] = {"solis": [{"id": "never-arrived", "text": "ข้อความที่ไปไม่ถึง", "files": [], "at": time.time() - 978307200 - 30}]}
json.dump(d, open(sys.argv[1], "w"))
PY
o="$(run "wait=2.5;open=solis;until=here=ข้อความที่ไปไม่ถึง;wait=2;dump")"
check "one that was on its way and never arrived stays, as not sent, and waits for the person" "$o" 'me notSent .* ข้อความที่ไปไม่ถึง' 'me (sent|sending) .* ข้อความที่ไปไม่ถึง|QUEUED'
o="$(run "wait=2.5;open=argus;wait=1;say=slow เรื่องหนึ่ง;until=words;say=เรื่องสอง;say=เรื่องสาม;wait=.5;dump;stop;until=here=ได้ยินแล้วครับ: **เรื่องสอง;until=answered;dump")"
check "messages typed while it works wait in line" "$o" 'queue=2 '
check "Stop ends the answer, and the line goes out as one message" "$o" 'me sent .* เรื่องสอง เรื่องสาม' 'took=[0-9].*[*][*]slow เรื่องหนึ่ง'
check "that one message is answered" "$o" "$answer: \*\*เรื่องสอง เรื่องสาม"
o="$(run "wait=2.5;open=argus;wait=1;say=slow ตอบยาว;until=words;wait=2;stop;until=answered;dump")"
check "Stop in the middle keeps what was written, and is no failure" "$o" 'oracle sent .* ได้ยินแล้วครับ: \*\*slow ตอบยาว' 'busy=true|fail=Failure|took=[0-9].*[*][*]slow ตอบยาว'
o="$(run "wait=2.5;open=argus;wait=1;say=/context;until=answered;say=/help;until=answered;say=ต่อจากคำสั่ง;until=answered;dump")"
check "what Claude Code answers by itself stays, each under its question" "$(grep -oE '(me|oracle) sent .*(/context|/help|ต่อจากคำสั่ง)' <<< "$o" | sed -E 's/ sent .*[ *](\/context|\/help|ต่อจากคำสั่ง)$/ \1/' | tr '\n' ' ')" 'me /context oracle /context me /help oracle /help me ต่อจากคำสั่ง oracle ต่อจากคำสั่ง $'
# (what arrived stands in Claude Code's own transcripts: its answer counts the pictures it was given. An earlier run may have left some)
arrived() { grep -rhoE '[*][*]ดูรูปนี้ให้หน่อย.*เห็นรูป 1 รูป' "$BOX/claude/projects" | wc -l | tr -d ' '; }
was="$(arrived)"
o="$(run "wait=2.5;open=argus;wait=1;file=$BOX/pic.png;file=$BOX/note.csv;wait=1.5;draft=ดูรูปนี้ให้หน่อย;send;until=busy;until=answered;dump")"
check "a picture and a file go with the message and show as two files" "$o" 'me sent files=2 .* ดูรูปนี้ให้หน่อย$'
check "the oracle got the picture" "$(($(arrived) - was))" '^1$'
bare='me sent files=1 .*steps=\[\] $'
o="$(run "wait=2.5;open=argus;wait=1;file=$BOX/pic.png;wait=1;send;until=busy;until=answered;file=$BOX/page.pdf;wait=1;draft=อ่านเอกสารนี้;send;until=busy;until=answered;dump")"
check "a picture sent without a word stands there once, with no words of ours" "$(grep -cE "$bare" <<< "$o") $(grep -c 'me sent .*see the attached' <<< "$o")" '^1 0$'
check "a PDF stays with its message" "$o" 'me sent files=1 .* อ่านเอกสารนี้$'
o="$(run "wait=2.5;open=b:demo-team/alpha;wait=1;say=สวัสดีอัลฟา;until=answered;dump")"
check "a team's bot answers in its own chat" "$o" "$answer: \*\*สวัสดีอัลฟา"
o="$(run "wait=2.5;group=b:demo-team/alpha,b:demo-team/beta;wait=1.5;file=$BOX/note.csv;wait=1;draft=slow คำถามแรกของห้อง;send;wait=7;dump;list;stop;until=here=stopped;until=busy;dump")"
check "a new group: the first speaker can be stopped" "$o" 'canStop=true .*' 'ROW s:'
check "the stopped speaker is no failure, and the next one goes on" "$o" 'note sent .* stopped$' 'fail=Failure|waited in vain'
check "a file goes to a group too" "$o" 'me sent files=1 .* slow คำถามแรกของห้อง$'
o="$(run "wait=2.5;group=b:demo-team/alpha,b:demo-team/beta;wait=1.5;say=ช่วย push กันหน่อย;until=ask;dump;allow;wait=1;until=ask;allow;until=answered;until=here=: allowed;dump")"
check "what one of a group wants to run is asked in the group" "$o" 'PART main git push origin main' 'waited in vain'
check "and goes on with a yes" "$o" 'oracle\(Alpha\) sent' 'waited in vain'
o="$(run "wait=2.5;open=b:demo-team/beta;wait=1;job=push งานที่ต้องขอ;until=ask;dump;allow;until=jobdone;jobs")"
check "what a task wants to run is asked in the chat of its oracle" "$o" 'PART main git push origin main' 'waited in vain'
check "and the task goes on with a yes" "$o" 'JOB done .* push งานที่ต้องขอ'
o="$(run "wait=2.5;open=b:demo-team/beta;wait=1;job=slow งานยาว;page=tasks;until=job;wait=1;jobs;list;press=slow งานยาว;wait=0.8;nav;press=หยุด;wait=8;note=ended;jobs;note=stopped;list")"
check "a task runs, and its Stop button is on the tasks page" "$o" 'JOB doing canStop=true' 'ROW s:|NOT FOUND|page=chat'
check "the button ends the task" "${o#*NOTE ended}" 'JOB (done canStop=false .* slow งานยาว|failed canStop=false .* slow งานยาว => คุณกดหยุดงานนี้)'
check "what was said in it stands with the task, not in the oracle's own chat" "$(grep -E '^ROW ' <<< "${o##*NOTE stopped}")" 'ROW b:demo-team/beta' 'งานยาว|purrbot task|ROW s:'
ses="$(python3 -c "import json,sys; print(json.load(open(sys.argv[1]))['sessions'].get('solis',''))" "$data/state.json")"
(curl -sN -X POST "$PURRBOT_URL/api/turn" -H 'content-type: application/json' -d "{\"prompt\":\"slow จากอีกแอปหนึ่ง\",\"cwd\":\"$BOX/folders/solis\",\"sessionId\":\"$ses\",\"turnId\":\"other-$$\",\"engine\":\"cli\"}" > /dev/null &)
o="$(run "wait=2.5;open=solis;until=busy;wait=1;dump;say=ต่อคิวหลังแอปอื่น;wait=1;dump;stop;until=here=ได้ยินแล้วครับ: **ต่อคิวหลังแอปอื่น;until=answered;dump")"
check "a turn another app started is followed and can be stopped here" "$o" "LIVE own=false stopBy=$ses"
check "its half-made answer shows once, not twice" "$o" 'queue=1' 'oracle sent files=0 took=- fail=- steps=\[[^]]*\] $'
check "the message typed meanwhile goes out after it" "$o" "$answer: \*\*ต่อคิวหลังแอปอื่น"
( sleep 5; curl -sN -X POST "$PURRBOT_URL/api/turn" -H 'content-type: application/json' -d "{\"prompt\":\"slow push จากอีกแอป\",\"cwd\":\"$BOX/folders/solis\",\"sessionId\":\"$ses\",\"turnId\":\"yes-$$\",\"engine\":\"cli\"}" > /dev/null ) &
o="$(run "wait=3;open=solis;until=ask;allow;wait=1;list;until=answered")"
check "a yes to work another app started: its row says at once that it goes on" "$(grep 'ROW solis ' <<< "$o")" ' working'
# argus is open in a herdr pane from here on (scripts/real/pane.ts), the way an awake oracle is
ses="$(python3 -c "import json,sys; print(json.load(open(sys.argv[1]))['sessions'].get('argus',''))" "$data/state.json")"
printf '{"session":"%s","cwd":"%s"}' "$ses" "$BOX/folders/argus" > "$BOX/pane.json"
o="$(run "wait=4;open=argus;wait=1.5;say=ถึงแชทที่เปิดใน herdr;until=answered;dump;file=$BOX/pic.png;wait=1;send;until=busy;until=answered;dump")"
check "a chat that is open in herdr: the words go into its pane and the answer comes back" "$o" 'oracle sent .* จาก pane ใน herdr ครับ: \*\*ถึงแชทที่เปิดใน herdr' 'notSent|queue=1'
check "a picture without a word goes into the pane, and stands there once" "$(grep -cE "$bare" <<< "${o##*DUMP }")" '^2$'
check "the PDF of before is still with its message" "$o" 'me sent files=1 .* อ่านเอกสารนี้$'
o="$(run "wait=4;open=argus;wait=1.5;say=ให้เลือก;until=ask;wait=.8;dump;press=แบบที่สอง;until=here=เลือก **แบบที่สอง;dump;say=ให้เลือก อีกที;until=ask;wait=.8;press=แบบแรก;until=here=เลือก **แบบแรก;dump")"
check "a question in that pane shows its choices" "$o" 'ASK .*menu\(question: "เอาแบบไหนดี".*แบบแรก' 'NOT FOUND'
check "pressing a choice answers it in the pane" "$o" 'oracle sent .* ได้ครับ เลือก \*\*แบบที่สอง'
check "the very same question asked again is a new question" "$o" 'oracle sent .* ได้ครับ เลือก \*\*แบบแรก'
( run "wait=4;open=argus;wait=1.5;say=ให้เลือก สองข้อ;until=ask;dump;note=asked;wait=14;dump;press=ทีมสื่อ;until=here=เลือก **ทีมสื่อ;dump" > "$BOX/two-$$.txt" ) & walk=$!
sees "$BOX/two-$$.txt" "NOTE asked"; bun scripts/real/pane.ts "$BOX" pane send-keys w1:p1 Enter; wait "$walk"
o="$(cat "$BOX/two-$$.txt")"
check "answered at the computer, the card here changes to the next question by itself" "$(grep 'ASK ' <<< "$o" | grep -oE 'เอาแบบไหนดี|แล้วส่งให้ใคร' | LC_ALL=C uniq | tr '\n' ' ')" '^เอาแบบไหนดี แล้วส่งให้ใคร $'
check "and that one can be answered" "$o" 'oracle sent .* ได้ครับ เลือก \*\*ทีมสื่อ' 'NOT FOUND'
mv "$BOX/pane.json" "$BOX/pane-closed.json"
out="$BOX/offline-$$.txt"
( run "wait=2.5;open=argus;until=answered;note=ready;until=offline;list;say=พิมพ์ตอนเซิร์ฟเวอร์ดับ;file=$BOX/pic.png;draft=รูปที่เลือกตอนเซิร์ฟเวอร์ดับ;send;wait=1.5;dump;note=said;until=here=รูปที่เลือกตอนเซิร์ฟเวอร์ดับ;until=answered;list;dump" > "$out" ) & walk=$!
sees "$out" "NOTE ready"; kill "$(cat "$BOX/pid")"; sees "$out" "NOTE said"; serve; wait "$walk"
o="$(cat "$out")"
check "the server goes away: the app says so and keeps the message" "$o" 'CONNECTION offline' 
check "the message waits in line while offline" "$o" 'QUEUED พิมพ์ตอนเซิร์ฟเวอร์ดับ'
check "the server comes back: the app connects again and the message is answered" "$o" "$answer: \*\*พิมพ์ตอนเซิร์ฟเวอร์ดับ"
check "a picture picked meanwhile goes up then, and its message with it" "$o" 'me sent files=1 .* รูปที่เลือกตอนเซิร์ฟเวอร์ดับ$'
echo "$fails failed · app state in $data · server log $BOX/server.log"
exit "$fails"
