#!/bin/bash
# What scripts/real.sh does for the Mac apps, for an app on a simulator: it talks to a separate purrbot (own port, own
# data, a fake engine; never the live one) through what people do on a phone: connect, a first message, allowing and
# denying, a queue, Stop, files, a team, a group, a task, an answer that goes on while the app is away, the app closed
# in the middle of an answer, and the server going away and coming back.
#   scripts/real-ios.sh maus|grok|open DEVICE   (build the app first; ends with the fail count)
set -uo pipefail
cd "$(dirname "$0")/.."
look="${1:?maus|grok|open}"; device="${2:?a simulator}"
# a phone lists the folders one worked in, but not throw-away ones: so this box is not under /tmp
export BOX="${BOX:-$HOME/.cache/oc-next-real-$look}" PORT="${PORT:-4980}"
url="http://127.0.0.1:$PORT"; app="com.buildwithoracle.ocnext.$look"
up() { curl -s -o /dev/null --max-time 2 "$url/api/workspaces"; }
serve() { HERDR=stub nohup bun scripts/real/run.ts > "$BOX.log" 2>&1 & for _ in $(seq 1 60); do up && return 0; sleep 0.5; done; echo "the test purrbot did not start, see $BOX.log"; exit 2; }
mkdir -p "$BOX"; up || serve
python3 - "$BOX" <<'PY'
import struct, sys, zlib
def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
raw = b''.join(b'\x00' + bytes((240, 160, 60)) * 64 for _ in range(48))
open(sys.argv[1] + '/pic.png', 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', 64, 48, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw)) + chunk(b'IEND', b''))
open(sys.argv[1] + '/note.csv', 'w').write('at,kwh\n1,2\n')
PY
# work done on the computer earlier, in a folder no team has: the phone must find it by itself
turn() { curl -sN -X POST "$url/api/turn" -H 'content-type: application/json' -d "{\"prompt\":\"$1\",\"cwd\":\"$BOX/folders/$2\",\"turnId\":\"real-$RANDOM\",\"engine\":\"cli\"${3:+,\"sessionId\":\"$3\"}}" > /dev/null; }
turn "งานที่ทำบนคอมเมื่อเช้า" argus
scripts/ios.sh run "$look" "$device" --do "wait=0" > /dev/null || exit 2
id="$(xcrun simctl list devices booted -j | python3 -c 'import json,sys; print(next(d["udid"] for l in json.load(sys.stdin)["devices"].values() for d in l if sys.argv[1] in (d["udid"], d["name"])))' "$device")"
data="$(xcrun simctl get_app_container "$id" "$app" data)/Library/Application Support/oc-next/127.0.0.1-$PORT"
exec 9> ".build-ios/$id.lock"; lockf -s -t 1200 9 || exit 2
fails=0; s="b:demo-team/solis"
# ends at the app's own word that the steps are done
run() {
  xcrun simctl launch --console-pty --terminate-running-process "$id" "$app" --server "$url" --do "$1" 2>&1 | while IFS= read -r l; do l="${l%$'\r'}"; echo "$l"; [ "$l" = "STAGE done" ] && { [ -n "${2:-}" ] || xcrun simctl terminate "$id" "$app" > /dev/null 2>&1; break; }; done
}
check() {
  if grep -Eq -- "$3" <<< "$2" && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" <<< "$2"; }; then echo "ok    $1"
  else echo "FAIL  $1   (wanted: $3${4:+, not: $4})"; cut -c1-200 <<< "$2" | tail -14 | sed 's/^/        /'; fails=$((fails + 1)); fi
}
answer='oracle sent .*steps=\[think/ok tool:Read/ok[^]]*\] ได้ยินแล้วครับ'

o="$(run "wait=2.5;list;open=argus;wait=2;dump")"
check "the phone lists the team and the folder worked in on the computer" "$o" 'ROW argus ' 'NOBODY'
check "and shows that conversation" "$o" "$answer: \*\*งานที่ทำบนคอมเมื่อเช้า"
o="$(run "wait=2;open=argus;wait=1.5;say=ต่อจากมือถือ;wait=6;dump")"
check "it goes on in the same conversation" "$o" "$answer: \*\*ต่อจากมือถือ"
check "with everything that was said before" "$o" 'me sent .* งานที่ทำบนคอมเมื่อเช้า'
o="$(run "wait=2;open=$s;wait=1;say=ช่วย push ให้หน่อย;wait=3.5;dump;allow;wait=4.5;dump")"
check "a command that needs a yes shows its card" "$o" 'PART main git push origin main'
check "allowing it lets it go on" "$o" 'tool:Bash/ok'
o="$(run "wait=2;open=$s;wait=1;say=push อีกรอบ;wait=3.5;deny=ยังไม่พร้อม;wait=4.5;dump")"
check "a no stops that command and the oracle says so" "$o" 'tool:Bash/failed'
o="$(run "wait=2;open=$s;wait=1;say=แอบเขียนไฟล์;wait=3.5;dump;deny=;wait=3")"
check "a change of a file names the real file" "$o" 'PART file .*/keys/authorized_keys$' 'PART file .*shopping'
o="$(run "wait=2;open=argus;wait=1;say=slow เรื่องหนึ่ง;wait=1.5;say=เรื่องสอง;say=เรื่องสาม;wait=0.5;dump;stop;wait=9;dump")"
check "messages typed while it works wait in line" "$o" 'queue=2 '
check "Stop ends the answer, and the line goes out as one message" "$o" 'me sent .* เรื่องสอง เรื่องสาม'
o="$(run "wait=2;open=argus;wait=1;file=$BOX/pic.png;file=$BOX/note.csv;wait=1.5;draft=ดูรูปนี้ให้หน่อย;send;wait=6;dump")"
check "a picture and a file go with the message" "$o" 'me sent files=2 .* ดูรูปนี้ให้หน่อย$'
o="$(run "wait=2;group=b:demo-team/alpha,b:demo-team/beta;wait=1.5;say=slow คำถามแรกของห้อง;wait=7;dump;stop;wait=3.5;dump")"
check "a new group: its first speaker can be stopped, the next one goes on" "$o" 'oracle\((Alpha|Beta)\) sent'
o="$(run "wait=2;open=b:demo-team/beta;wait=1;job=slow งานยาว;wait=5;jobs;jobstop;wait=3.5;jobs")"
check "a task runs" "$o" 'JOB doing canStop=true'
check "and is stopped" "$o" 'JOB done canStop=false .* slow งานยาว'
# away: the app goes to the back in the middle of an answer, is asleep while it ends, and comes to the front again
( run "wait=2;open=argus;wait=1;say=slow ตอบตอนแอปอยู่ข้างหลัง;wait=26;dump" > "$BOX/away.txt" ) & walk=$!
sleep 6; xcrun simctl launch "$id" com.apple.Preferences > /dev/null; sleep 14; xcrun simctl launch "$id" "$app" > /dev/null; wait "$walk"
check "an answer that ended while the app was away is there when it is opened again" "$(cat "$BOX/away.txt")" "$answer: \*\*slow ตอบตอนแอปอยู่ข้างหลัง"
run "wait=2;open=$s;wait=1;say=slow ปิดแอปกลางคัน;wait=2.5" > /dev/null
o="$(run "wait=16;open=$s;wait=2;dump")"
check "closed in the middle of an answer: the message is not sent a second time" "$(grep -c 'me sent .* slow ปิดแอปกลางคัน' <<< "$o") time $(grep -c 'QUEUED' <<< "$o") waiting" '^1 time 0 waiting$'
python3 - "$data/local-$look.json" "$s" <<'PY'
import json, sys, time
try: d = json.load(open(sys.argv[1]))
except OSError: d = {"queue": {}, "drafts": {}}
d["left"] = {sys.argv[2]: [{"id": "never-arrived", "text": "ข้อความที่ไปไม่ถึง", "files": [], "at": time.time() - 978307200 - 30}]}
json.dump(d, open(sys.argv[1], "w"))
PY
o="$(run "wait=4;open=$s;wait=3;dump")"
check "one that never arrived stays, as not sent, and waits for the person" "$o" 'me notSent .* ข้อความที่ไปไม่ถึง' 'me (sent|sending) .* ข้อความที่ไปไม่ถึง|QUEUED'
( run "wait=3;open=argus;wait=6;list;say=พิมพ์ตอนเซิร์ฟเวอร์ดับ;wait=1.5;dump;wait=17;list;dump" > "$BOX/offline.txt" ) & walk=$!
sleep 6; kill "$(cat "$BOX/pid")"; sleep 9; serve; wait "$walk"
o="$(cat "$BOX/offline.txt")"
check "the server goes away: the app says so and keeps the message" "$o" 'QUEUED พิมพ์ตอนเซิร์ฟเวอร์ดับ'
check "the server comes back: the message is answered" "$o" "$answer: \*\*พิมพ์ตอนเซิร์ฟเวอร์ดับ"
echo "$fails failed · app state in $data · server log $BOX/server.log"
exit "$fails"
