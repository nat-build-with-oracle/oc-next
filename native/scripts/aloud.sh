#!/bin/bash
# aloud.sh: the answers of an oracle are read aloud (Sources/OracleKit/Mouth.swift, OracleDesk/Aloud.swift). On made-up computers and without a sound: what would be said is written down, and that is what is
# looked at here. Who has a better voice is a small stand-in of ours, asked by the app of a Mac and, through its door, by a device.
#   EXE=…/OracleDesk ONE=…/OracleOne scripts/aloud.sh      about 15 seconds; ends with the number of failures
set -u; cd "$(dirname "$0")/.."; exe="${EXE:-$PWD/.build-release/release/OracleDesk}"; case "$exe" in /*) ;; *) exe="$PWD/$exe";; esac; out="$(mktemp -d)"; n=0; one="${ONE:-$(dirname "$exe")/OracleOne}"; case "$one" in /*) ;; *) one="$PWD/$one";; esac
port="${PORT:-4851}"; while lsof -nP -iTCP:"$port" -sTCP:LISTEN > /dev/null 2>&1 || lsof -nP -iTCP:$((port + 1)) -sTCP:LISTEN > /dev/null 2>&1; do port=$((port + 7)); done
mine=""; trap 'for p in $mine; do kill "$p" 2> /dev/null; done' EXIT
check() { if /usr/bin/grep -qE -- "$3" "$out/$2" 2>/dev/null && { [ -z "${4:-}" ] || ! /usr/bin/grep -qE -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1   ($2)"; /usr/bin/grep -E '^(ALOUD|SAID|SAYS|STAGE)' "$out/$2" 2>/dev/null | cut -c1-220 | head -5; n=$((n + 1)); fi; }
run() { local name="$1" steps="$2" lang="${3:-th}"; OC_NEXT_DATA="$out/$name.data" perl -e 'alarm 50; exec @ARGV' "$exe" --lang "$lang" --look dark --size 1000x900 --limit 40 ${MORE:-} --do "settled;$steps;wait=.1" > "$out/$name" 2>&1; }
cat > "$out/mouth.py" <<'P'
import http.server, io, json, math, struct, sys, wave
class Mouth(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        q = json.loads(self.rfile.read(int(self.headers['Content-Length']))); print('ASKED', q['voice'], q['input'].replace('\n', ' / '), flush=True)
        b = io.BytesIO(); w = wave.open(b, 'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(16000); w.writeframes(b''.join(struct.pack('<h', int(3000 * math.sin(t * .1))) for t in range(24000))); w.close(); d = b.getvalue()
        self.send_response(200); self.send_header('Content-Length', str(len(d))); self.end_headers(); self.wfile.write(d)
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(('127.0.0.1', int(sys.argv[1])), Mouth).serve_forever()
P
python3 -I "$out/mouth.py" $((port + 1)) > "$out/asked" 2>&1 & mine="$!"
place() { mkdir -p "$out/$1.data"; printf '{"speaks":{"url":"http://127.0.0.1:%s/v1/audio/speech","voice":"one"}}\n' "$2" > "$out/$1.data/voice.json"; }
mixed=$'## ผลวันนี้\n\n**รวม PR** แล้ว 3 อัน และ deploy ขึ้น TestFlight เรียบร้อย ดูที่ https://example.com/a/b?c=1 หรือไฟล์ /Users/demo/work/report.pdf\n\n| ชื่อ | เวลา |\n|---|---|\n| ในตาราง | 12 |\n\n```sh\nrm -r ในโค้ด\n```\n\n- ข้อสุดท้าย พรุ่งนี้ทำต่อ'
long="$(python3 -I -c 'print("\n\n".join("ย่อหน้าที่ %d เล่าเรื่องยาวพอสมควร ให้เห็นว่าคำตอบนี้ไม่จบง่าย ๆ" % i for i in range(1, 60)))')"
OC_NEXT_SAYS="$mixed" run mixed "watch=Tide/2;wait=1;aloud;reply=วันนี้เป็นยังไงบ้าง;wait=5;voiced;tree=$out/mixed.tree;press=หยุดอ่าน;wait=.3;note=off;voiced;tree=$out/quiet.tree" &
OC_NEXT_SAYS="$long" run long "watch=Tide/2;wait=1;aloud;reply=เล่าให้ฟังหน่อย;wait=5;voiced" &
OC_NEXT_SAYS="All **three** are done. See the table." run english "watch=Tide/2;wait=1;aloud;reply=How far are you?;wait=5;voiced" en &
run old "watch=Tide/2;wait=1;aloud;wait=1.5;voiced;watch=Harbor;wait=1;watch=Tide/2;wait=1.5;note=back;voiced" &
OC_NEXT_SAYS="เสร็จแล้วครับ" run off "watch=Tide/2;wait=1;reply=เสร็จหรือยัง;wait=5;voiced" &
OC_NEXT_SAYS="เสร็จแล้วครับ" run mic "watch=Tide/2;wait=1;aloud;reply=เสร็จหรือยัง;wait=5;voiced;level=voice;wait=.3;orb=on;wait=.4;note=orb;voiced" &
place better $((port + 1)); place dead 9; place mac $((port + 1))
OC_NEXT_SAYS="$mixed" MORE="--clerk /usr/bin/false" run better "watch=Tide/2;wait=1;aloud;reply=วันนี้เป็นยังไงบ้าง;wait=5;voiced" & w="$!"
OC_NEXT_SAYS="เสร็จแล้วครับ" MORE="--clerk /usr/bin/false" run dead "watch=Tide/2;wait=1;aloud;reply=เสร็จหรือยัง;wait=6;voiced" & w="$w $!"
if [ -x "$one" ]; then
  OC_NEXT_SAYS="เสร็จแล้วครับ" OC_NEXT_DATA="$out/mac.data" "$one" --lang th --size 900x700 --limit 45 --clerk /usr/bin/false --door "$port" --do "until=listed;wait=40" > "$out/mac" 2>&1 & mine="$mine $!"
  ( for _ in $(seq 150); do curl -s -o /dev/null "http://127.0.0.1:$port/one/hello" && break; sleep .1; done; MORE="--far http://127.0.0.1:$port" run far "watch=River;wait=1.5;aloud;reply=เสร็จหรือยัง;wait=7;voiced" ) & w="$w $!"
fi
wait $w $(jobs -p | /usr/bin/grep -vxF "$(printf '%s\n' $mine)")
part() { awk -v n="NOTE $2" '$0 == n {on=1; next} /^NOTE /{on=0} on' "$out/$1" > "$out/$1.$2"; }; part mixed off; part old back; part mic orb
check "a new answer is read when its turn is over" mixed '^SAID th:ผลวันนี้ ' && check "  the Thai with a Thai voice, the English in it with an English one" mixed 'th:แล้ว 3 อัน และ [|] en:deploy [|] th:ขึ้น [|] en:TestFlight [|] th:เรียบร้อย'
check "  no code, no table, no address, no path" mixed 'th:ข้อสุดท้าย พรุ่งนี้ทำต่อ' 'ในโค้ด|ในตาราง|example|Users|report'
check "  one sees that it reads" mixed.tree 'Button "หยุดอ่าน"' && check "  a press ends it" mixed.off '^SAYS 1 quiet$' && check "  and new ones are still read" quiet.tree 'Button "เลิกอ่านคำตอบให้ฟัง"'
check "of a long one the beginning, and that there is more in the chat" long '^SAID th:ย่อหน้าที่ 1 .*ที่เหลืออยู่ในแชท' 'ย่อหน้าที่ 20 '
check "an English answer with an English voice" english '^SAID en:All three are done[.] See the table[.]$'
check "what stood there already is not read" old '^SAYS 0 quiet$' && check "  nor when one comes back to the chat" old.back '^SAYS 0 quiet$'
check "without a press nothing is read" off '^SAYS 0 quiet$'
check "the microphone ends it: there is one ear and one mouth" mic '^SAYS 1 reads$' && check "  at once" mic.orb '^SAYS 1 quiet$'
check "where the Mac has a better voice that one speaks" better '^SAID fetched: 1[.]5 s$' '^SAID th:' && check "  and is told only what is said" asked '^ASKED one ผลวันนี้ / รวม PR แล้ว 3 อัน และ deploy ขึ้น TestFlight' 'ในโค้ด|ในตาราง|example|Users'
check "  when it does not answer, the device speaks by itself" dead '^SAID th:เสร็จแล้วครับ$'
[ ! -x "$one" ] || check "  a device hears it through the door of the Mac" far '^SAID fetched: 1[.]5 s$'
[ -n "${KEEP:-}" ] && echo "kept: $out" || rm -r "$out"; [ $n = 0 ] && echo "all of it" || echo "$n failed"; exit $n
