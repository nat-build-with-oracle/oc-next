#!/bin/bash
# What scripts/real.sh does for the Mac apps, for an app on a simulator: it talks to a separate purrbot (own port, own
# data, a fake engine; never the live one) through what people do on a phone: pairing, a first message, allowing and
# denying, a queue, Stop, files, a team, a group, a task, an answer that ends while iOS has put the app to sleep, the app
# closed in the middle of an answer, the server going away and coming back, and a computer that wants to be paired again.
#   scripts/real-ios.sh maus|grok|open DEVICE   (build the app first; ends with the fail count; about five minutes)
set -uo pipefail
cd "$(dirname "$0")/.."
look="${1:?maus|grok|open}"; device="${2:?a simulator}"
case "$look" in maus) n=0 ;; grok) n=1 ;; open) n=2 ;; *) echo "maus, grok or open" >&2; exit 2 ;; esac
# a phone lists the folders one worked in, but not throw-away ones: so this box is not under /tmp
export BOX="${BOX:-$HOME/.cache/oc-next-real-$look}" PORT="${PORT:-$((4980 + n))}"
door=$((PORT + 10)); url="http://127.0.0.1:$PORT"; app="com.buildwithoracle.ocnext.$look"
up() { curl -s -o /dev/null --max-time 2 "$url/api/workspaces"; }
serve() { HERDR=stub nohup bun scripts/real/run.ts > "$BOX.log" 2>&1 & for _ in $(seq 1 120); do up && return 0; sleep 0.5; done; echo "the test purrbot did not start, see $BOX.log"; exit 2; }
mkdir -p "$BOX"; up || serve
curl -s -o /dev/null --max-time 2 "http://127.0.0.1:$door/" || { nohup bun scripts/real/front.ts "$door" "$PORT" > "$BOX-door.log" 2>&1 & }
python3 - "$BOX" <<'PY'
import struct, sys, zlib
def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
raw = b''.join(b'\x00' + bytes((240, 160, 60)) * 64 for _ in range(48))
open(sys.argv[1] + '/pic.png', 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', 64, 48, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw)) + chunk(b'IEND', b''))
open(sys.argv[1] + '/note.csv', 'w').write('at,kwh\n1,2\n')
PY
# work done on the computer earlier, in a folder no team has: the phone must find it by itself
curl -sN -X POST "$url/api/turn" -H 'content-type: application/json' -d "{\"prompt\":\"งานที่ทำบนคอมเมื่อเช้า\",\"cwd\":\"$BOX/folders/argus\",\"turnId\":\"real-$RANDOM$RANDOM\",\"engine\":\"cli\"}" > /dev/null
scripts/ios.sh run "$look" "$device" --do "wait=0" > /dev/null || exit 2
id="$(xcrun simctl list devices booted -j | python3 -c 'import json,sys; print(next(d["udid"] for l in json.load(sys.stdin)["devices"].values() for d in l if sys.argv[1] in (d["udid"], d["name"])))' "$device")"
data="$(xcrun simctl get_app_container "$id" "$app" data)/Library/Application Support/oc-next/127.0.0.1-$PORT"
exec 9> ".build-ios/$id.lock"; lockf -s -t 1200 9 || exit 2
fails=0; s="b:demo-team/solis"
# opens the app, does the steps, and ends at the app's own word that they are done
run() { # steps, address
  xcrun simctl launch --console-pty --terminate-running-process "$id" "$app" --server "${2:-$url}" --do "until=listed;$1" 2>&1 | while IFS= read -r l; do l="${l%$'\r'}"; echo "$l"; [ "$l" = "STAGE done" ] && { xcrun simctl terminate "$id" "$app" > /dev/null 2>&1; break; }; done
}
# until a file has these words, two minutes at most
sees() { for _ in $(seq 1 400); do grep -qrs -- "$2" "$1" && return 0; sleep 0.3; done; echo "FAIL  waited in vain for: $2"; fails=$((fails + 1)); }
check() {
  if grep -Eq -- "$3" <<< "$2" && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" <<< "$2"; }; then echo "ok    $1"
  else echo "FAIL  $1   (wanted: $3${4:+, not: $4})"; cut -c1-200 <<< "$2" | tail -14 | sed 's/^/        /'; fails=$((fails + 1)); fi
}
answer='oracle sent .*steps=\[think/ok tool:Read/ok[^]]*\] ได้ยินแล้วครับ'

# a phone does not come from this computer: it needs the key of `purrbot pair`
key="$(tr -d '\n' < "$BOX/config/pair-token" 2>/dev/null)"; [ -n "$key" ] || { curl -s -o /dev/null "http://127.0.0.1:$door/api/info"; key="$(tr -d '\n' < "$BOX/config/pair-token")"; }
o="$(xcrun simctl launch --console-pty --terminate-running-process "$id" "$app" --server "http://127.0.0.1:$door" --do "until=unpaired;list;note=refused" 2>&1 | while IFS= read -r l; do echo "${l%$'\r'}"; [[ "$l" == "STAGE done"* ]] && { xcrun simctl terminate "$id" "$app" > /dev/null 2>&1; break; }; done)"
check "a phone without the key sees nothing, and is told why" "$o" 'NOTE refused' 'ROW|in vain'
o="$(run "open=argus;until=answered;say=จากมือถือที่จับคู่แล้ว;until=answered;dump" "http://127.0.0.1:$door/?pair=$key")"
check "with the link of 'purrbot pair' it is let in" "$o" "$answer: \*\*จากมือถือที่จับคู่แล้ว"

o="$(run "list;open=argus;until=answered;dump")"
check "the phone lists the team and the folder worked in on the computer" "$o" 'ROW argus '
check "and shows what was said there" "$o" 'me sent .* งานที่ทำบนคอมเมื่อเช้า'
o="$(run "open=argus;until=answered;say=ต่อจากมือถือ;until=answered;dump")"
check "it goes on in the same conversation" "$o" "$answer: \*\*ต่อจากมือถือ"
check "with everything that was said before" "$o" 'me sent .* งานที่ทำบนคอมเมื่อเช้า'
o="$(run "open=$s;say=ช่วย push ให้หน่อย;until=ask;dump;allow;until=answered;dump")"
check "a command that needs a yes shows its card" "$o" 'PART main git push origin main'
check "allowing it lets it go on" "$o" 'tool:Bash/ok'
o="$(run "open=$s;until=answered;say=push อีกรอบ;until=ask;deny=ยังไม่พร้อม;until=answered;dump")"
check "a no stops that command and the oracle says so" "$o" 'tool:Bash/failed'
o="$(run "open=$s;until=answered;say=แอบเขียนไฟล์;until=ask;dump;deny=;until=answered")"
check "a change of a file names the real file" "$o" 'PART file .*/keys/authorized_keys$' 'PART file .*shopping'
o="$(run "open=argus;until=answered;say=slow เรื่องหนึ่ง;until=words;say=เรื่องสอง;say=เรื่องสาม;wait=.5;dump;stop;until=answered;dump")"
check "messages typed while it works wait in line" "$o" 'queue=2 '
check "Stop ends the answer, and the line goes out as one message" "$o" 'me sent .* เรื่องสอง เรื่องสาม'
o="$(run "open=argus;until=answered;file=$BOX/pic.png;file=$BOX/note.csv;wait=1.5;draft=ดูรูปนี้ให้หน่อย;send;until=answered;dump")"
check "a picture and a file go with the message" "$o" 'me sent files=2 .* ดูรูปนี้ให้หน่อย$'
o="$(run "group=b:demo-team/alpha,b:demo-team/beta;wait=1.5;say=slow คำถามแรกของห้อง;until=words;stop;wait=5;until=words;dump;stop;wait=3")"
check "a new group: its first speaker can be stopped, the next one goes on" "$o" 'oracle\((Alpha|Beta)\) sent'
o="$(run "open=b:demo-team/beta;job=slow งานยาว;until=job;jobs;jobstop;until=jobdone;jobs")"
check "a task runs" "$o" 'JOB doing canStop=true'
check "and is stopped" "$o" 'JOB done canStop=false .* slow งานยาว'
# iOS puts an app in the back to sleep after half a minute; this answer takes a minute
( run "open=argus;until=answered;say=slow ตอบตอนแอปหลับอยู่;until=words;note=asked;until=answered;dump" > "$BOX/away.txt" ) & walk=$!
sees "$BOX/away.txt" "NOTE asked"; xcrun simctl launch "$id" com.apple.Preferences > /dev/null
sees "$BOX/claude/projects" 'ได้ยินแล้วครับ: \*\*slow ตอบตอนแอปหลับอยู่'; sleep 2; xcrun simctl launch "$id" "$app" > /dev/null; wait "$walk"
check "an answer that ended while the app was asleep is there when it is opened again" "$(cat "$BOX/away.txt")" "$answer: \*\*slow ตอบตอนแอปหลับอยู่"
check "and the message went out once" "$(grep -c 'me sent .* slow ตอบตอนแอปหลับอยู่' "$BOX/away.txt")" '^1$'
run "open=$s;until=answered;say=slow ปิดแอปกลางคัน;until=words" > /dev/null
o="$(run "open=$s;until=here=ปิดแอปกลางคัน;wait=3;dump;stop;until=answered")"
check "closed in the middle of an answer: the message is not sent a second time" "$(grep -c 'me sent .* slow ปิดแอปกลางคัน' <<< "$o") time $(grep -c 'QUEUED' <<< "$o") waiting" '^1 time 0 waiting$'
python3 - "$data/local-$look.json" "$s" <<'PY'
import json, sys, time
try: d = json.load(open(sys.argv[1]))
except OSError: d = {"queue": {}, "drafts": {}}
d["left"] = {sys.argv[2]: [{"id": "never-arrived", "text": "ข้อความที่ไปไม่ถึง", "files": [], "at": time.time() - 978307200 - 30}]}
json.dump(d, open(sys.argv[1], "w"))
PY
o="$(run "open=$s;until=here=ข้อความที่ไปไม่ถึง;wait=3;dump")"
check "one that never arrived stays, as not sent, and waits for the person" "$o" 'me notSent .* ข้อความที่ไปไม่ถึง' 'me (sent|sending) .* ข้อความที่ไปไม่ถึง|QUEUED'
( run "open=argus;until=answered;note=ready;until=offline;say=พิมพ์ตอนเซิร์ฟเวอร์ดับ;wait=1.5;dump;note=said;until=answered;dump" > "$BOX/offline.txt" ) & walk=$!
sees "$BOX/offline.txt" "NOTE ready"; kill "$(cat "$BOX/pid")"; sees "$BOX/offline.txt" "NOTE said"; serve; wait "$walk"
o="$(cat "$BOX/offline.txt")"
check "the server goes away: the app says so and keeps the message" "$o" 'QUEUED พิมพ์ตอนเซิร์ฟเวอร์ดับ'
check "the server comes back: the message is answered" "$o" "$answer: \*\*พิมพ์ตอนเซิร์ฟเวอร์ดับ"
echo "$fails failed · app state in $data · server log $BOX/server.log"
exit "$fails"
