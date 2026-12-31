#!/bin/bash
# voicein.sh: what somebody says becomes words in the field of a chat (Sources/OracleCore/Hearing.swift, OracleDesk/VoiceIn.swift). No microphone is opened: the sounds are made here, and who turns them into
# words is a small stand-in of ours. Oracle One is the Mac, Oracle Desk stands in for the iPad (--far). Nothing leaves this computer.
#   EXE=…/OracleDesk ONE=…/OracleOne scripts/voicein.sh      about half a minute; ends with the number of failures
set -u; cd "$(dirname "$0")/.."; exe="${EXE:-$PWD/.build-release/release/OracleDesk}"; one="${ONE:-$(dirname "$exe")/OracleOne}"; port="${PORT:-4831}"; while lsof -nP -iTCP:"$port" -sTCP:LISTEN > /dev/null 2>&1 || lsof -nP -iTCP:$((port + 1)) -sTCP:LISTEN > /dev/null 2>&1; do port=$((port + 7)); done; out="$(mktemp -d)"; n=0
check() { if /usr/bin/grep -qE -- "$3" "$out/$2" 2>/dev/null && { [ -z "${4:-}" ] || ! /usr/bin/grep -qE -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1   ($2)"; tail -3 "$out/$2" 2>/dev/null | cut -c1-200; n=$((n + 1)); fi; }
mine=""; quit() { for p in $mine; do kill "$p" 2> /dev/null; done; [ -n "${KEEP:-}" ] && echo "kept: $out" || rm -r "$out" 2> /dev/null; }
trap quit EXIT
# the sounds: a short one, 75 seconds with a breath every five, two minutes, more than that, and something that is no sound
python3 -I - "$out" <<'P'
import array, math, sys, wave
def sound(name, seconds, rate=16000):
    a = array.array('h', (0 if t % (5 * rate) > 4.5 * rate else int(9000 * math.sin(t * 0.13)) for t in range(int(seconds * rate))))
    with wave.open(f'{sys.argv[1]}/{name}.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate); w.writeframes(a.tobytes())
for n, s in (('short', 1.5), ('long', 75), ('two', 120), ('over', 130)): sound(n, s)
open(sys.argv[1] + '/notes.wav', 'w').write('no sound at all, but a name that says so' * 9)
P
# who turns sound into words: he writes down how long each piece is, and whether it ends in a breath
cat > "$out/ears.py" <<'P'
import array, http.server, json, sys
class Ears(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        b = self.rfile.read(int(self.headers['Content-Length'])); i = b.index(b'RIFF'); d = b[i + 44:b.rindex(b'\r\n--')]; a = array.array('h', d[:len(d) // 2 * 2]); end = a[-1600:]
        print('HEARD %.1f %s %s' % (len(a) / 16000, 'breath' if max(map(abs, end)) == 0 else 'loud', self.path), flush=True)
        o = json.dumps({'text': 'ช่วยดีพลอยสยามมิสให้หน่อย'}).encode(); self.send_response(200); self.send_header('Content-Length', str(len(o))); self.end_headers(); self.wfile.write(o)
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(('127.0.0.1', int(sys.argv[1])), Ears).serve_forever()
P
python3 -I "$out/ears.py" $((port + 1)) > "$out/ears" 2>&1 & mine="$!"
place() { mkdir -p "$out/$1.data"; printf '{"url":"http://127.0.0.1:%s/v1/audio/transcriptions","name":"Stand-in","words":{"สยามมิส":"Siamese"}}\n' "$2" > "$out/$1.data/voice.json"; }
run() { local name="$1" steps="$2"; shift 2; OC_NEXT_DATA="$out/$name.data" perl -e 'alarm 60; exec @ARGV' "$exe" --lang en --look dark --size 1000x900 --limit 50 "$@" --do "settled;$steps;wait=.1" > "$out/$name" 2>&1; }
place mac $((port + 1)); OC_NEXT_DATA="$out/mac.data" "$one" --lang en --size 900x700 --limit 75 --clerk /usr/bin/false --door "$port" --do "until=listed;wait=70" > "$out/mac" 2>&1 & mine="$mine $!"
for _ in $(seq 150); do curl -s -o /dev/null "http://127.0.0.1:$port/one/hello" && break; sleep .1; done
place near $((port + 1)); place dead 9
# (with a clerk the folder of the apps is the one we give)
run near "hear=$out/short.wav;hear=$out/notes.wav;hear=$out/over.wav" --clerk /usr/bin/false & a=$!; run none "hear=$out/short.wav" --clerk /usr/bin/false & b=$!; run dead "hear=$out/short.wav" --clerk /usr/bin/false & c=$!
OC_NEXT_HEARS="ช่วยเมิร์จให้หน่อย" run field "watch=Tide/2;wait=.8;tree=$out/rest.tree;speak;wait=.3;tree=$out/listens.tree;shot=$out/listens.png;spoke;wait=.4;tree=$out/field.tree;speak;spoke;sent;wait=.3;tree=$out/again.tree" & d=$!
OC_NEXT_HEARS="" run nothing "watch=Tide/2;wait=.8;speak;spoke;wait=.3;tree=$out/nothing.tree" & e=$!
wait $a $b $c $d $e; : > "$out/ears.mark"; cp "$out/ears" "$out/ears.near"
run far "hear=$out/two.wav;hear=$out/long.wav" --far "http://127.0.0.1:$port"; tail -n +$(($(wc -l < "$out/ears.near") + 1)) "$out/ears" > "$out/ears.far"
check "a sound becomes words, and English ones are written as English" near '^HEAR Stand-in: ช่วย deploy Siamese ให้หน่อย$'
check "what is no sound is refused" near '^HEAR no: that is no sound of ours$' && check "  more than two minutes, too" near 'HEAR no' 'HEAR Stand-in.*HEAR Stand-in'
check "a Mac where nobody listens says so" none '^HEAR no: nobody listens there$' && check "  and one where he does not answer" dead '^HEAR no: nobody listens there$'
check "two minutes from an iPad go through the door of the Mac" far '^HEAR Stand-in: (ช่วย deploy Siamese ให้หน่อย ?){5}'
check "  in pieces of less than half a minute" ears.far '^HEARD 2[0-9]\.[0-9] breath' 'HEARD ([3-9][0-9]|1[0-9][0-9])\.' && check "  cut where there is a breath, and in no word" ears.far '^HEARD' 'HEARD 2[0-9]\.[0-9] loud'
check "an empty field has a microphone in the place of the arrow" rest.tree 'Button "Speak instead of typing"' && check "  pressed, one sees that it listens, and how long" listens.tree 'Listening' && check "  with a way to stop" listens.tree 'Button "Stop, and turn it into words"'
check "the words stand in the field, to be read" field '^SPOKE ช่วย merge ให้หน่อย \| $' && check "  nothing was sent" field '^SENT 0$' && check "  it says who turned them into words" field.tree 'Words by a stand-in' && check "  there one can go on speaking" field.tree 'Button "Say more"'
check "what is said next goes behind it" field '^SPOKE ช่วย merge ให้หน่อย ช่วย merge ให้หน่อย \| $'
check "nothing understood: it says so, and the field stays empty" nothing '^SPOKE - [|] It was not understood. Try again$'
[ -z "$(/usr/bin/grep -rlaE '^RIFF' "$out"/*.data 2> /dev/null)" ] && echo "ok    no sound is left on any disk" || { echo "FAIL  no sound is left on any disk"; n=$((n + 1)); }
[ $n = 0 ] && echo "all of it" || echo "$n failed"; exit $n
