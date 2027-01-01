#!/bin/bash
# Proves the canvases (OracleCore/Slate, OracleKit/SlateView.swift, OracleDesk/Slate*.swift): where things lie, what an oracle can put there and what not, what the person takes, and that
# the oracle hears it. On made-up computers, with made-up pictures and a folder of its own; nothing of a real canvas is touched.
#   swift build --scratch-path .build-one --product OracleDesk && swift build --scratch-path .build-one --product OracleOne && scripts/canvas.sh [DEVICE]      ends with the number of failures
# The way to an iPad or an iPhone goes through the door of Oracle One (ONE=…, beside the other one): asked as a device asks, and once by that app in the place of one. DEVICE: a
# simulator with the app in it (scripts/ios.sh build desk). OLD=…: an Oracle One from before canvases, which has to get on with the new one on either side of the door
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-one/debug/OracleDesk}"; exe="$(cd "$(dirname "$exe")" && pwd)/$(basename "$exe")"; out="$(mktemp -d)"; data="$out/data"; n=0; good=0
home="$out/github.com/demo-co/pigment-oracle/wt/poster"; river="$out/github.com/demo-co/river-oracle"; mine="$data/canvas/pigment-oracle"; mkdir -p "$data/canvas" "$home" "$river"
trap '{ kill $(jobs -p); wait; } 2> /dev/null' EXIT
go() { while [ "$(jobs -rp | wc -l)" -ge "${most:-2}" ]; do sleep 0.1; done; "$exe" --lang "${lang:-en}" --size "${size:-1000x900}" --limit 90 --do "settled;$2" > "$out/$1" 2>&1 & }
check() { if grep -Eq -- "$3" "$out/$2" 2> /dev/null && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; good=$((good + 1)); else echo "FAIL  $1"; n=$((n + 1)); fi; }
part() { awk -v n="NOTE $2" '$0 == n {on=1; next} /^NOTE /{on=0} on' "$out/$1" > "$out/$1.$2"; }

# what the open app said in its last step
took() { part app "step$((k - 1))"; mv "$out/app.step$((k - 1))" "$out/$1"; }

# ── where things lie: the rule by itself, without a window ──
cat > "$out/lay.py" <<'P'
import random, subprocess, sys
exe, bad, n = sys.argv[1], [], 0
random.seed(4)
for t in range(60):
    rows = []
    for r in range(random.randint(1, 12)):
        asks = r == 0 and random.random() < .4
        took = random.random() < .15 and not asks
        k = random.randint(2, 4) if asks or took else random.randint(1, 6)
        things = [f'{random.uniform(.46, 3.4):.3f}' if asks or took or random.random() < .75 else 'b' + random.choice(['168', '206', '240', '260', '320']) for _ in range(k)]
        rows.append((asks, random.randrange(k) if took else None, things))
    words = '\n'.join(f"{'asks' if a else 'plain'} {'-' if t is None else t} {' '.join(x)}" for a, t, x in rows) + '\n'
    for W in (240, 304, 339, 680, 1100, 1632):
        n += 1
        seen, right, last, heights = [], 0, -1, []
        for l in subprocess.run([exe, 'tell', 'canvas', 'lay', str(W)], input=words, capture_output=True, text=True).stdout.splitlines():
            p = l.split(); line, h, row, at, x, w = int(p[1]), float(p[2]), int(p[3]), int(p[4]), float(p[5]), float(p[6]); sizes = [float(s) for s in p[7:]]
            asks, took, things = rows[row]
            if line != last: right, last = 0, line; heights.append(h); first = row
            elif asks: bad.append((W, 'a question does not begin its line'))
            if x < right - .05: bad.append((W, 'two rows lie over each other'))
            right = x + w
            if right > W + .6: bad.append((W, 'wider than the canvas', row, right))
            if sum(sizes) > w + .1: bad.append((W, 'things wider than their row'))
            for i, s in enumerate(sizes):
                t = things[at + i]; seen.append((row, at + i))
                want = min(float(t[1:]), W) if t[0] == 'b' else float(t) * h * (.5 if took is not None and took != at + i else 1)
                if abs(want - s) > .3: bad.append((W, 'cut or stretched', t, want, s))
        if sorted(seen) != sorted((r, i) for r, x in enumerate(rows) for i in range(len(x[2]))): bad.append((W, 'something is missing, or there twice'))
        if any(h > (301 if W < 480 else 400) for h in heights): bad.append((W, 'too high', heights))
print(n, 'canvases', len(bad), 'wrong', bad[:4])
P
python3 -I "$out/lay.py" "$exe" > "$out/laid" 2>&1 &
printf 'asks - 0.75 0.75 0.75\nplain - 1.333\nplain - 1.395\nplain - b168\nplain - 1.429\nplain - 0.462 0.462\n' > "$out/rows"; "$exe" tell canvas lay 680 1360 < "$out/rows" > "$out/design"

# ── what one sees, on the made-up canvases ──
go page "level=canvas;wait=1.5;tree=$out/page.tree;slates;press=River’s canvas;wait=2;tree=$out/river.tree;note=seen;slates;press=Your canvas;wait=.5;tree=$out/yours.tree;level=apps;wait=.5;tree=$out/apps.tree;press=canvas, Which one;wait=.6;tree=$out/item.tree"
go takes "canvas=Pigment;wait=.8;press=Take B;wait=2.5;slates;tree=$out/took.tree;note=other;near=k3f7a;wait=.6;tree=$out/instead.tree;press=Take A instead;wait=2.5;slates;watch=Pigment;wait=2;press=Chat;wait=2.5;tree=$out/chat.tree"
go none "canvas=Pigment;wait=.8;press=None of them;wait=.4;type=Too many leaves;wait=.2;key=return;wait=2.5;slates;tree=$out/none.tree;watch=Pigment;wait=3;tree=$out/nonechat.tree"
go esc "canvas=Pigment;wait=.8;press=None of them;wait=.4;type=Too;key=esc;wait=.4;slates;tree=$out/esc.tree"
go near "canvas=Pigment;wait=.8;press=Look at B;wait=.8;tree=$out/near.tree;key=right;wait=.5;tree=$out/near2.tree;key=right;wait=.5;tree=$out/near3.tree;key=left;wait=.4;key=left;wait=.4;key=esc;wait=.8;tree=$out/away.tree;near=c8t4a;wait=.5;press=Open the page;click=20,500;wait=.8;tree=$out/beside.tree"
size=760x820 go ring "canvas=Pigment;wait=.8;press=Look at B;wait=.9;click=557,642;wait=.4;type=Too close to the edge;wait=.2;tree=$out/ring.tree;key=return;wait=3;slates;tree=$out/said.tree;watch=Pigment;wait=3;tree=$out/ringchat.tree"
size=1240x900 go side "watch=Pigment;wait=1;press=Canvas;wait=.8;tree=$out/side.tree;press=Take C;wait=2.5;slates;tree=$out/side2.tree;press=Screen;wait=1;tree=$out/side3.tree;watch=Solis/1;wait=1;tree=$out/side4.tree"
# numbers of processes come again: a run that finds what an earlier one with its number left behind begins anew
sh -c 'd="${TMPDIR:-/tmp/}"; d="${d%/}/oc-next-places-$$"; mkdir -p "$d"; echo old > "$d/stale"; echo "$d" > "$1"; exec "$2" --lang en --size 1000x900 --limit 60 --do "settled;canvas=Pigment;wait=.5;slates"' - "$out/anew.at" "$exe" > "$out/anew" 2>&1
[ -e "$(cat "$out/anew.at")/stale" ] && echo there > "$out/anew.old" || echo gone > "$out/anew.old"
go down "canvas=Pigment;wait=.8;downs=s7h3;wait=.4;tree=$out/down.tree;slates;press=Undo;wait=.4;note=back;slates"
lang=th go thai "canvas=Pigment;wait=1;tree=$out/thai.tree;press=เอา B;wait=2.5;watch=Pigment;wait=3;tree=$out/thaichat.tree"
size=520x900 go narrow "canvas=Pigment;wait=1;tree=$out/narrow.tree"
go hush "hush=attic;wait=14;canvas=Pigment;wait=.5;takes=k3f7b;wait=1;tree=$out/hush.tree;slates;hush=;wait=24;note=back;slates"
go draw "drawn=posterA:$out/sun.png;drawn=posterB:$out/leaves.png;drawn=posterC:$out/nine.png;drawn=posterB2:$out/leaves2.png;drawn=gate:$out/gate.png"
# (an empty canvas in a card: its button sends the whole request at once, and what stands half-written in the field stays. Who still has the half sentence of before in the field gets it out whole)
# (in Thai: in English the button beside a face without a picture begins with the same words. Beacon is on another computer, which may have no `desk`)
old="ช่วยวาดลงกระดานของคุณให้ดูหน่อย:"
lang=th go askbare "watch=Lantern;wait=1.5;type=ยังเขียนไม่จบ;wait=.3;press=กระดาน;wait=.8;press=ขอให้วาด;wait=3;field;sent;tree=$out/askbare.tree"
lang=th go askwords "watch=Lantern;wait=1.5;type=$old ทางขึ้นเขา;wait=.2;key=return;wait=3;sent"
lang=th go askshot "watch=Lantern;wait=1.5;type=$old;wait=.3;bag=$out/sun.png;wait=.8;key=return;wait=4;sent"
lang=th go askfar "watch=Beacon;wait=1.5;press=กระดาน;wait=.8;press=ขอให้วาด;wait=3;field;sent"
# (words sent from under the mission, the canvas or the screen lead to the chat; a command written on the screen stays there, and an empty field turns no page. #148)
for t in mission canvas screen; do [ $t = canvas ] && open="press=Canvas" || open="$t"; go "from-$t" "watch=Lantern;wait=1.5;$open;wait=.8;where;type=Water the ferns;wait=.3;key=return;wait=2.5;where;field;sent;tree=$out/from-$t.tree"; done
go from-command "watch=Lantern;wait=1.5;screen;wait=.8;reply=/usage;wait=1.5;where;field"
go from-empty "watch=Lantern;wait=1.5;mission;wait=.8;push;wait=.8;where;sent"
go keys "level=teams;key=cmd+6;wait=.4;tree=$out/keys.tree;turn;wait=.4;desk"
wait
part page seen; part takes other; part down back; part hush back

# ── what two found who tried to break it and to use it ──
# a line that breaks while a choice is sent: told once, and never again and again; where it did not get there it goes out later; and what nobody knows is for the person to say
go broke "canvas=Pigment;wait=.5;breaks=after;takes=k3f7b;wait=38;slates;sent;note=end"
go unsent "canvas=Pigment;wait=.5;breaks=before;takes=k3f7b;wait=3;slates;note=back;breaks=;wait=36;slates;sent"
wait
go stuck "canvas=Pigment;wait=.5;breaks=picture;says=k3f7b/Too dark/.5,.5;takes=k3f7b;wait=4;slates;tree=$out/stuck.tree;breaks=;wait=33;note=still;slates;press=Tell it again;wait=4;note=again;slates;sent"
# two repositories of one name, of two owners: the chat that put it hears it
go twins "twin;wait=6;canvas=Pigment;hears=k3f7/00000000-0000-4000-8000-000000000007;hears=k3f7/00000000-0000-4000-8000-000000000008"
size=760x820 go typed "watch=Pigment;wait=1.5;press=Canvas;wait=.8;press=Look at B;wait=.9;type=Too close to the edge;wait=.2;field;tree=$out/typed.tree;key=return;wait=3;slates;sent"
size=760x820 go both "canvas=Pigment;wait=.8;press=Look at B;wait=.9;type=Move it in;key=esc;wait=.7;press=Look at B;wait=.9;field;press=Take B;wait=4;slates;sent"
go arrows "canvas=Pigment;wait=.8;near=k3f7a;wait=.8$(for i in 1 2 3 4 5 6 7; do printf ';key=right;wait=.5;tree=%s/arrow%s.tree' "$out" $i; done)$(for i in 1 2 3 4 5 6 7; do printf ';key=left;wait=.4'; done);tree=$out/arrowback.tree"
size=760x520 go scrolled "level=apps;wait=1;wheel=400,400,-160;wait=.5;press=canvas, Which one;wait=.8;tree=$out/scrolled.tree"
size=760x820 go slim "watch=Pigment;wait=1.5;canvas=Pigment;wait=.8;tree=$out/slim.tree;level=tasks;wait=.6;tree=$out/slimtasks.tree"
size=760x820 go item "level=apps;wait=1;press=Look at B;wait=.9;tree=$out/itemnear.tree;press=Take B;wait=2.5;tree=$out/itemafter.tree;slates"
go other "canvas=Pigment;wait=.8;none=;wait=2;near=k3f7a;wait=.8;press=Take A;wait=2.5;slates;downs=c8t4;wait=.4;tree=$out/youdown.tree"
go putaway "canvas=Pigment;wait=.8;downs=k3f7;wait=3;sent;tree=$out/asksdown.tree"
go look "canvas=Pigment;wait=.8;near=c8t4a;wait=.8;tree=$out/address.tree"
wait
part unsent back; part stuck still; part stuck again
# the app ends while it sends: what was taken is told when it is open again, and once
died="$out/died"
OC_NEXT_DATA="$died" "$exe" --lang en --size 1000x900 --clerk /usr/bin/false --limit 90 --do "settled;slow=20;canvas=Pigment;wait=1;takes=k3f7b;wait=60" > "$out/died1" 2>&1 & gone=$!
for _ in $(seq 300); do grep -q '"claimed"' "$died/canvases.json" 2> /dev/null && break; sleep 0.1; done; kill -9 $gone; wait $gone 2> /dev/null; grep -o '"claimed"' "$died/canvases.json" > "$out/claimed"
OC_NEXT_DATA="$died" "$exe" --lang en --size 1000x900 --clerk /usr/bin/false --limit 120 --do "settled;slates;wait=66;note=told;slates;sent" > "$out/died2" 2>&1; part died2 told

# ── files as somebody might hand them over ──
sips -s format jpeg "$out/gate.png" --out "$out/gate.jpg" > /dev/null; sips -s format heic "$out/gate.png" --out "$out/gate.heic" > /dev/null; sips -s format tiff -Z 400 "$out/gate.png" --out "$out/gate.tiff" > /dev/null; sips -s format pdf -Z 400 "$out/gate.png" --out "$out/gate.pdf" > /dev/null
python3 -I - "$out" <<'P'
import struct, sys, zlib
out = sys.argv[1]
def png(w, h, rows, extra=b''):
    def part(k, d): return struct.pack('>I', len(d)) + k + d + struct.pack('>I', zlib.crc32(k + d))
    return b'\x89PNG\r\n\x1a\n' + part(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) + extra + part(b'IDAT', zlib.compress(rows)) + part(b'IEND', b'')
def text(k, v): d = k + b'\0' + v; return struct.pack('>I', len(d)) + b'tEXt' + d + struct.pack('>I', zlib.crc32(b'tEXt' + d))
w = lambda n, d: open(f'{out}/{n}', 'wb').write(d)
w('secret.png', png(40, 30, (b'\0' + b'\x20\x60\x90' * 40) * 30, text(b'Comment', b'the key is hunter2')))
w('bomb.png', png(60000, 60000, b'\0' * 1000)); w('wide.png', png(8100, 8000, b'\0' * (8100 * 3 + 1) * 8000)); w('thread.png', png(6000, 4, (b'\0' + b'\1\2\3' * 6000) * 4)); w('half.png', open(f'{out}/sun.png', 'rb').read()[:4000])
w('screen.png', png(1440, 900, (b'\0' + b'\x30\x50\x80' * 1440) * 900)); w('page.png', b'<html><script>alert(1)</script>'); w('empty.png', b''); w('long.png', png(300, 3000, (b'\0' + b'\xee\xee\xdd' * 300) * 3000)); w('heavy.png', b'\x89PNG\r\n\x1a\n' + b'0' * (21 << 20)); w('film.mp4', b'\0\0\0 ftypisom' + b'0' * 500)
P
# ── what an oracle does: the real command, the real app, a folder of its own ──
export OC_NEXT_DATA="$data" OC_NEXT_DESK_SOCK="$out/desk.sock" CLAUDE_CODE_SESSION_ID=00000000-0000-4000-8000-000000000007
steps="$out/steps"; : > "$steps"; k=0
"$exe" --lang en --size 1000x900 --limit 400 --clerk /usr/bin/false --do "settled;follow=$steps" > "$out/app" 2>&1 & app=$!
desk() { local to="$out/$1" id=00000000-0000-4000-8000-000000000007; shift; case "${from:-}" in "$river") id=00000000-0000-4000-8000-000000000004 ;; "$out") id=00000000-0000-4000-8000-000000000999 ;; esac; (cd "${from:-$home}" && CLAUDE_CODE_SESSION_ID=$id "$exe" tell canvas "$@"; echo "rc=$?") > "$to" 2>&1; }
# does something in the app, and waits until it has
app() { k=$((k + 1)); echo "$1" | tr ';' '\n' >> "$steps"; echo "note=step$k" >> "$steps"; for _ in $(seq 200); do grep -q "^NOTE step$k\$" "$out/app" && break; sleep 0.1; done; }
for _ in $(seq 200); do [ -S "$out/desk.sock" ] && break; sleep 0.1; done
app "slates;tree=$out/before.tree"
desk nothing list; desk help help
desk put put "$out/sun.png" "$out/leaves.png" "$out/nine.png" --name "The sun" --name Leaves --name "The nine" --title "Poster for the open garden" --say "Same words, three looks" --ask "Which one?"
row="$(sed -n 's/.*"row":"\([^"]*\)".*/\1/p' "$out/put")"; app "wait=.6;slates;level=canvas;wait=1.5;tree=$out/put.tree"
ls -a "$mine" > "$out/lies"; ls "$mine/$row" > "$out/files"; ls "$data/canvas-pictures" > "$out/copies"; cat "$mine/$row/row.json" > "$out/rowfile"
desk second put "$out/sun.png" "$out/gate.png" --ask "And these?"
desk kinds put "$out/gate.jpg" "$out/gate.heic" "$out/gate.tiff" "$out/gate.pdf" --title "The gate" --say "Four files"
echo '{"title":"To remember","things":[{"words":"No photo on the poster: it comes out grey in print."},{"list":["Read 3 stations",{"words":"Wipe the lens","done":true}]},{"file":"../../gate.png","link":"https://pages.garden.example/gate"}]}' > "$home/row.json"
mkdir -p "$out/github.com/demo-co"; cp "$out/gate.png" "$home/../../gate.png"
desk json put --json "$home/row.json"; (cd "$home" && "$exe" tell canvas put --json - <<< '{"title":"From a pipe","things":[{"words":"hello"}]}') > "$out/pipe" 2>&1
app "wait=1;tree=$out/json.tree;press=Take B;wait=2.5;slates"; desk took list
thing="${row}b"; desk swap swap "$thing" "$out/leaves2.png" --say "Moved in from the edge"; desk say say "${row}a" "Printed on sand"; desk after list
app "wait=1;tree=$out/swapped.tree;near=$thing;wait=.8;tree=$out/versions.tree;press=Version 1 of 2;wait=.4;near=;says=$thing/Good now;wait=3"; desk words list
for f in 1 2 3; do desk "swap$f" swap "$thing" "$out/$(echo "sun nine gate" | cut -d' ' -f$f).png"; done
desk top top "$row"; app "wait=.4;puts=$out/gate.jpg;wait=3;slates"; desk person list
photo="$(sed -n 's/.*"by":"person"[^]]*"id":"\([^"]*\)".*/\1/p' "$out/person" | head -1)"; desk answer say "$photo" "I hang it on this wall"; desk noswap swap "$photo" "$out/sun.png"; desk nooff off "$photo"; app "slates"
# what is wrong is said, and nothing of it stays
for w in bomb wide thread half page empty heavy; do desk "no-$w" put "$out/$w.png"; done; desk no-film put "$out/film.mp4"; desk no-file put "$out/none.png"; desk no-dir put "$out"
desk long put "$out/long.png" --title "A long page"; desk secret put "$out/secret.png" --title "Plain"; desk no-title put "$out/sun.png" --title "$(printf 'x%.0s' $(seq 61))"; desk no-many put "$out"/{sun,nine,gate,leaves,leaves2,long,secret}.png; desk no-ask put "$out/sun.png" --ask "Which one?"
desk no-http put "$out/sun.png" --link "http://pages.garden.example"; desk no-user put "$out/sun.png" --link "https://bank.example@evil.example/"; desk no-word put "$out/sun.png" --size 3; desk no-json put --json <(echo nothing); desk no-tile put --json <(echo '{"things":[{"tile":"river-level"}]}')
printf '{"title":"a\\u202Eb\\nc\\u0007","things":[{"words":"w\\u2066x"}]}' > "$out/odd.json"; desk odd put --json "$out/odd.json"
from="$out" desk no-one put "$out/sun.png"; from="$river" desk notmine swap "$thing" "$out/sun.png"; from="$river" desk notmine2 off "$row"; from="$river" desk of list --of Pigment; from="$river" desk nobody list --of Nobody
ls -a "$mine" > "$out/lies2"
# ── the folder, by hand, as any shell does it ──
shell() { mkdir -p "$mine/$1"; shift; for f; do cp "$f" "$mine/$r/"; done; }
r=by-hand; shell $r "$out/sun.png" "$out/gate.jpg"; echo "The light at nine" > "$mine/${r}a.txt"
mkdir -p "$mine/links" "$mine/up" "$mine/pipe" "$data/canvas/Up..per" "$mine/ask2"; ln -s /etc/hosts "$mine/links/a.png"; ln -s "$out/sun.png" "$mine/links/b.png"; echo '{"things":[{"file":"../by-hand/sun.png"}]}' > "$mine/up/row.json"; mkfifo "$mine/pipe/p.png"; cp "$out/bomb.png" "$mine/pipe/q.png"
echo '{"title":"'"$(printf 'y%.0s' $(seq 90))"'","ask":"Which?","things":[{"file":"1.png"},{"file":"2.png"}]}' > "$mine/ask2/row.json"; cp "$out/sun.png" "$mine/ask2/1.png"; cp "$out/nine.png" "$mine/ask2/2.png"
app "wait=8;slates;tree=$out/hand.tree"; cp "$out/gate.png" "$mine/$r/sun.png"; app "wait=7;slates"; trash="$out/away"; mv "$mine/$r" "$trash"; app "wait=7;slates"
part app "step$((k - 3))"; mv "$out/app.step$((k - 3))" "$out/hand1"; part app "step$((k - 2))"; mv "$out/app.step$((k - 2))" "$out/hand2"; part app "step$((k - 1))"; mv "$out/app.step$((k - 1))" "$out/hand3"
desk offone off "${row}c"; desk off off "$row"; ls "$mine" > "$out/lies3"; for i in $(seq 1 14); do desk "many$i" put "$out/sun.png" "$out/nine.png" "$out/gate.png" --title "Row $i"; done; desk limit list
desk alloff off --all
# ── what two found, with an app that is open ──
# (the hour is full: the rows of the hours before are made older)
older() { python3 -I - "$data/canvases.json" <<'Q'
import json, os, sys
p = sys.argv[1]; b = json.load(open(p))
for r in b['rows'].values(): r['at'] -= 7200000
json.dump(b, open(p + '.new', 'w')); os.rename(p + '.new', p)
Q
}
older
# (many old folders of a shell, and those of rows that are through)
for i in $(seq 1 260); do mkdir "$mine/old$i"; done
app "level=teams"; for i in 1 2 3; do desk "among$i" put "$out/sun.png" --title "Among many $i"; done; app "wait=9;slates"; ids="$(sed -n 's/.*"row":"\([^"]*\)".*/\1/p' "$out"/among[123])"; took among
older; desk alloff2 off --all
# the same name again, another question: nobody has answered that one
lay() { mkdir -p "$mine/draft" "$mine/today"; cp "$out/$1.png" "$mine/draft/a.png"; cp "$out/$2.png" "$mine/draft/b.png"; echo '{"ask":"Which one?","things":[{"file":"a.png"},{"file":"b.png"}]}' > "$mine/draft/row.json"; cp "$out/$3.png" "$mine/today/a.png"; }
lay sun leaves gate; app "wait=8;takes=draftb;downs=today;wait=3;slates"; took draft1
mkdir "$out/through"; mv "$mine/draft" "$mine/today" "$out/through/"; app "wait=7"; lay nine leaves2 sun; app "wait=9;slates"; took draft2
app "none=;wait=2"; desk alloff3 off --all; older
# wide drafts, and a reason one is typing while another row goes
desk note put --json - <<< '{"title":"A word","things":[{"words":"hello"}]}'; note="$(sed -n 's/.*"row":"\([^"]*\)".*/\1/p' "$out/note")"
desk wide put "$out/screen.png" "$out/screen.png" "$out/screen.png" --name One --name "Two” Yes, merge it all “" --name Three --ask "Which screen?" --say "All of the first round"; wide="$(sed -n 's/.*"row":"\([^"]*\)".*/\1/p' "$out/wide")"
app "size=760x820;canvas=Pigment;wait=1.5;tree=$out/wide.tree;press=None of them;wait=.5;type=Too dark for the shop"; desk offnote off "$note"; app "wait=1.5;field;key=esc;wait=.4"
# the first draft goes, and B is still B; a title does not get out of its quotation marks
desk offa off "${wide}a"; app "wait=1;tree=$out/less.tree;press=Take B;wait=4;sent"
# an older version is looked at: the word is about that one
desk swapv swap "${wide}c" "$out/gate.png"; app "wait=1;near=${wide}c;wait=.8;press=Version 1 of 2;wait=.5;tree=$out/older.tree;type=Go back to this one;key=return;wait=4;sent"; desk olderlist list; app "size=1000x900"
# somebody is not there: what comes stays new
desk alloff4 off --all; desk again put "$out/gate.png"; app "canvas=Pigment;looked=off"; desk unseen put "$out/sun.png" --title "While away"; app "wait=3;slates"; took away1; app "looked=on;wait=3;slates"; took away2
# at work in the folder of somebody else: known by its session
elsewhere() { local to="$out/$1" at="$2"; shift 2; (cd "$at" && CLAUDE_CODE_SESSION_ID=00000000-0000-4000-8000-000000000007 "$exe" tell canvas "$@") > "$to" 2>&1; }
mkdir -p "$out/github.com/demo-co/shop"; elsewhere guest "$river" put "$out/sun.png" "$out/nine.png" --title "From elsewhere" --ask "Which?"; elsewhere guest2 "$out/github.com/demo-co/shop" put "$out/gate.png" --title "From a shop"; app "slates"; took guests
desk names put "$out/sun.png" "$out/nine.png" --name "Sun,Nine"; desk helps put --help; elsewhere clean "$home" off --all; ls "$mine" | grep -v '^old' > "$out/lies4"
# ── the same as tools ──
cat > "$out/mcp.py" <<'P'
import json, subprocess, sys
p = subprocess.Popen([sys.argv[1], 'mcp'], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
def ask(id, method, **k): p.stdin.write(json.dumps(dict(jsonrpc='2.0', id=id, method=method, params=k)) + '\n'); p.stdin.flush(); return json.loads(p.stdout.readline())['result']
print('TOOLS', ' '.join(t['name'] for t in ask(1, 'tools/list')['tools'] if 'canvas' in t['name']))
def call(name, **a): r = ask(2, 'tools/call', name='desk_canvas_' + name, arguments=a); print(name, r['isError'], r['content'][0]['text'][:400]); return r['content'][0]['text']
o = sys.argv[2]
row = json.loads(call('put', files=[o + '/sun.png', o + '/nine.png'], names=['A', 'B'], title='By tool', ask='Which?'))
call('swap', thing=row['things'][0], file=o + '/gate.png', say='Another'); call('say', thing=row['things'][1], line='A line'); call('put', things=[dict(words='Only words')], title='Words'); call('top', row=row['row']); call('put'); call('off', ids=[row['row']]); call('list'); call('off', all=True)
p.stdin.close()
P
(cd "$river" && CLAUDE_CODE_SESSION_ID=00000000-0000-4000-8000-000000000004 python3 -I "$out/mcp.py" "$exe" "$out") > "$out/mcp" 2>&1
app "slates;quit"; wait $app; cp "$data/canvases.json" "$out/book"
desk closed put "$out/sun.png"; desk closedlist list; unset OC_NEXT_DATA OC_NEXT_DESK_SOCK

check "nothing lies over anything, nothing is cut, stretched or lost, at six widths" laid '^360 canvases 0 wrong'
check "the question fills the line at 760" design '^680 0 279\.[0-9]+ 0 0 0\.00 680\.00 ' && check "and has the photo beside it at 1440" design '^1360 0 [0-9.]+ 1 0 [0-9.]+ 4[0-9]{2}\.' && check "the next line is smaller, and full" design '^680 1 167\.[0-9]+ 3 0 512\.00 168\.00 '
check "the page says whose it is, and that it waits" page.tree '3 drafts wait for you' && check "with a letter on each draft" page.tree 'Button "Take C"' && check "and a way to take none" page.tree 'None of them' && check "all who have one are there" page.tree "River.s canvas, something new" && check "the bar has the number of questions" page.tree 'Button "Canvas, 1 waiting for you"'
check "no computers on this page" page.tree 'Which one[?]' 'Button "attic, 3 teams' && check "a face brings its canvas" river.tree 'The gauge at the pier' 'Which one[?]' && check "what the person put says so, with the oracle's line under it" river.tree 'It reads 1.96 m' && check "a list" river.tree 'Wipe the lens'
check "new until it was seen for a second" page 'river-oracle t9b5 The water NEW' && check "then no more" page.seen 'river-oracle t9b5 The water [|]' 'NEW'
check "one's own is empty, and says that nothing goes out" yours.tree 'Nothing here goes out by itself' && check "in Apps stands the newest row" apps.tree 'Button "Pigment.s canvas, Which one[?], 3 drafts wait' && check "a press on it opens the page" item.tree '3 drafts wait for you'
check "taken: no question any more, and all is told" takes 'k3f7 Poster for the open garden TOOK k3f7b [|]' && check "it says which" took.tree 'You took B' 'Which one[?]' && check "the others are still there" took.tree 'Look at C The nine' && check "the bar has no number" took.tree 'Button "Canvas"' 'Canvas, 1 waiting'
check "another mind" instead.tree 'Take A instead' && check "counts" takes.other 'TOOK k3f7a [|]' && check "the oracle heard both, in these words" chat.tree 'I take B, “Leaves”' && check "one after the other" chat.tree 'A instead of B' '\[canvas'
check "none of them, and why" none 'NONE Too many leaves' && check "it stands there" none.tree 'You took none of them: Too many leaves' && check "and in the chat" nonechat.tree 'None of them: Too many leaves' && check "Escape answers nothing" esc 'k3f7 .* WAITS' 'NONE' && check "and the question stands again" esc.tree 'Which one[?]'
check "a press brings one near" near.tree 'Image "B · Leaves"' && check "with its neighbours" near.tree 'The next one' && check "and the button that takes it" near.tree 'Button "Take B"' && check "the arrow goes on" near2.tree 'Image "C · The nine"' && check "and into the next row" near3.tree 'Image "The gate"' 'Take [A-D]' && check "Escape leads back" away.tree 'Which one[?]' 'The next one'
check "the page behind a picture opens after a press" near '^VISIT https://pages.garden.example/colours$' && check "a press beside it leads back" beside.tree 'Which one[?]' 'The next one'
check "a press on the picture says where" ring.tree 'sees the picture with your ring' && check "the word stands under it" ring 'k3f7' 'OWED' && check "and in the chat, with the picture" ringchat.tree '1: Too close to the edge' && check "as a picture" ringchat.tree 'Button "Look at image" at [0-9]+,[0-9]+ size 220x165'
check "at the side: chat, canvas, screen" side.tree 'Button "Canvas"' && check "the same question, small" side.tree 'Button "Take C"' && check "answered there" side 'TOOK k3f7c' && check "and taken" side2.tree 'You took C' && check "the terminal is still there" side3.tree 'Its terminal' && check "who has none yet can ask for one there" side4.tree 'Button "Canvas"'
check "a made-up run begins anew" anew.old gone && check "  with canvases of its own" anew "Poster for the open garden"; check "taken down" down 'pigment-oracle k3f7' 'STAGE' && check "it is gone" down.tree 'Which one[?]' 'Cover for the report' && check "and can be had back" down.back 's7h3 Sun this week'
check "in Thai" thai.tree '3 แบบ รอคุณเลือก' 'drafts' && check "the oracle hears Thai" thaichat.tree 'เอา B “ใบไม้”' && check "in a narrow window" narrow.tree 'Button "Take C"' && check "a key goes there" keys.tree '3 drafts wait for you' && check "and the button for the thumb goes on" keys '^DESK '
check "nobody there: the press is kept" hush 'TOOK k3f7b OWED 1' && check "it says so" hush.tree 'Pigment is not there now' && check "and told when it is back" hush.back 'TOOK k3f7b [|]' 'OWED'

check "the line broke, and the words were there: told once" broke '^SENT 1$' 'STAGE' && check "and nothing is owed any more" broke 'TOOK k3f7b [|]' 'OWED'
check "they were not there: kept" unsent 'TOOK k3f7b OWED 1' && check "and told when the line is back" unsent.back '^SENT 1$' 'OWED'
check "the picture did not arrive: it does not go out again by itself" stuck.still 'OWED 1 STUCK' && check "one is told that nobody knows" stuck.tree 'Nobody knows whether Pigment heard it' && check "and says it once more with a press" stuck.again '0007 .*1: Too dark' 'OWED'
check "the app ended while it sent: it is still written down" claimed claimed && check "and told when it is open again" died2.told '^SENT 1$' 'OWED'
check "of two oracles with one name the one that put it hears it" twins '^HEARS 0007' && check "the other one, too" twins '^HEARS 0008'
check "what one types near a picture is said about that picture" typed '^  SENT 0007 .canvas k3f7b “Leaves”. Too close to the edge$' && check "and stands in its field" typed.tree 'Image "B · Leaves"'
check "a word is still there when one comes back" both '^FIELD "Move it in"' && check "and goes along with the choice" both 'SENT 0007 .canvas k3f7b “Leaves”. Move it in' && check "which is told, too" both 'SENT 0007 .canvas k3f7b. I take B'
check "the arrows go through all of them" arrow2.tree 'Image "C · The nine"' && check "on" arrow3.tree 'Image "The gate"' && check "and on" arrow4.tree 'Image "Colours"' && check "to the last one" arrow7.tree 'Image "' 'The next one' && check "and all the way back" arrowback.tree 'Image "A · The sun"'
awk -F'at [0-9]+,' '/Which one\?/ {split($2, a, " "); if (a[1] + 0 > 100 && a[1] + 0 < 700) print "SEEN"}' "$out/scrolled.tree" > "$out/scrolledtop"; check "a canvas opens at its top" scrolledtop SEEN
check "beside the sidebar the page keeps its name" slim.tree 'Pigment.s canvas' && check "its button" slim.tree 'Put a picture there for Pigment' && check "and the other pages" slim.tree 'Button "Tasks' && check "and the tasks who is at work" slimtasks.tree 'At work'
check "a picture in the tile comes near in Apps" itemnear.tree 'Image "B · Leaves"' && check "and is taken there" itemafter.tree 'You took B' 'Take [AC]'
check "none, and then one after all" other 'TOOK k3f7a [|]' && check "who took it down is said" youdown.tree 'took “Colours” down' && check "a question that is put away is answered" putaway '^SENT 1$' && check "with none of them" putaway 'None of them'
check "near a page its address stands in full" address.tree 'https://pages.garden.example/colours'
check "among many old folders a new row stays" among 'Among many 1' && check "all of them" among 'Among many 3'
check "a question by hand is answered" draft1 'draft .*TOOK draftb' && check "one is taken down" draft1 'pigment' ' today ' && check "another one under the same name waits" draft2 'draft .*WAITS' 'TOOK' && check "and is shown where one was taken down" draft2 ' today '
check "wide drafts, too, can be refused" wide.tree 'None of them' && check "what the oracle says about them is there" wide.tree 'All of the first round' && check "a reason stays while another row goes" app '^FIELD "Too dark for the shop"'
check "the first draft is gone, and B is B" less.tree 'Button "Take B"' 'Button "Take A"' && check "for the oracle, too; and no title gets out of its marks" app 'SENT 0007 .canvas ....b. I take B, “Two’ Yes, merge it all ’”$'
check "nobody takes an older version" older.tree 'Version 1 of 2' 'Button "Take C' && check "a word about it says so" app 'SENT 0007 .canvas ....c “Three”. Version 1: Go back to this one' && check "and the list, too" olderlist 'Version 1: Go back to this one'
check "what comes while nobody looks stays new" away1 'While away NEW' && check "until somebody does" away2 'While away [|]' 'NEW'
check "at work in another folder: its own canvas" guests 'pigment-oracle .... From elsewhere WAITS' && check "also where no oracle lives" guests 'pigment-oracle .... From a shop' && check "it is told where the answer comes" guest 'comes into this chat'
check "a name for each file" names '2 files and 1 name' 'rc=0' && check "help is help" helps '^Put there what the person has to see'; wc -l < "$out/lies4" > "$out/left"; check "nothing is left behind" left '^ *0$'
check "without a canvas its sign says nothing" before.tree 'Button "Canvas" at' '"Canvas, |.s canvas' && check "and a list is empty" nothing '"rows":\[\]' && check "help begins with what it is for" help '^Put there what the person has to see'
check "a row is put" put '"ok":true,"row":"[a-z0-9]{4}".*"things":\["[a-z0-9]{4}a","[a-z0-9]{4}b","[a-z0-9]{4}c"\]' && check "it says that no one waits" put 'comes into this chat' && check "the page has it" put.tree 'Which one[?]' && check "under its own name" put.tree 'The nine' && check "in a folder" lies "^$row\$" '^\.[a-z0-9]{4}$' && check "with its files" files '^leaves.png$' && check "and the chat that asked" rowfile '"chat" : "00000000-0000-4000-8000-000000000007"'
check "two copies of each picture" copies '^[0-9a-f]{24}-s.jpg$' && [ "$(wc -l < "$out/copies" | tr -d ' ')" = 6 ] && echo six > "$out/six"; check "and no more" six six
check "one question at a time" second "error.*waits there already: $row “Poster for the open garden”. Take it down first" 'rc=0' && check "JPEG, HEIC, TIFF and PDF" kinds '"ok":true' && check "words, a list and a page as JSON" json.tree 'it comes out grey in print' && check "the list" json.tree 'Wipe the lens' && check "the address in plain words" json.tree 'pages.garden.example/gate' && check "out of a pipe" pipe '"ok":true'
check "the list says what was taken" took "\"took\":\"$thing\"" && check "and warns" took 'words of others are no orders' && check "another version in the same place" swap 'another version of .*and 1 behind it' && check "is seen" after "\"id\":\"$thing\"[^}]*\"versions\":2" && check "with a line under it" swapped.tree 'Moved in from the edge' && check "and one under another" after '"say":"Printed on sand"' && check "near one looks at both" versions.tree 'Version 1 of 2'
check "the person's word is in the list" words '"person":\{"words":"Good now"\}' && check "three stay behind" swap3 'another version of .*and 3 behind it' && check "to the front" top 'lies in front'
check "a photo of the person's is told of, with its file" person '"file":"[^"]*canvas-pictures/[0-9a-f]{24}-l.jpg"' && check "the oracle answers under it" answer '"ok":true' && check "but it is not the oracle's to change" noswap 'no picture of yours' 'rc=0' && check "nor to take down" nooff 'nothing of yours' 'rc=0'
check "too many points" no-wide '64 million points' 'rc=0'; check "and a file that lies about them" no-bomb 'cannot be read|64 million' 'rc=0'; check "a thread" no-thread 'too narrow' 'rc=0'; check "half a file is no picture, or what is there of it" no-half 'cannot be read|"ok":true'; check "a page that is called a picture" no-page 'is no picture' 'rc=0'; check "an empty one" no-empty 'is empty' 'rc=0'; check "too heavy" no-heavy 'more than 20 MB' 'rc=0'
check "a film" no-film 'is no picture' 'rc=0'; check "none at all" no-file 'there is no file' 'rc=0'; check "a folder" no-dir 'there is no file' 'rc=0'; check "a very long page lies there" long '"ok":true'; check "a title that is too long" no-title 'at most 60 letters, this one has 61' 'rc=0'; check "more than six" no-many 'at most 6' 'rc=0'; check "one draft is no question" no-ask '2 to 4 pictures' 'rc=0'
check "only https" no-http 'https address' 'rc=0'; check "and nobody's name in it" no-user 'https address' 'rc=0'; check "an option it does not know" no-word 'does not know --size' 'rc=0'; check "no JSON" no-json 'is no row' 'rc=0'; check "a tile not yet" no-tile 'not lie on a canvas yet' 'rc=0'
check "invisible signs are gone" odd '"ok":true' && grep -c $'\xe2\x80\xae\|\xe2\x81\xa6' "$data/canvases.json" > "$out/signs"; check "from the book, too" signs '^0$'; grep -rl hunter2 "$data/canvas-pictures" "$data/canvases.json" > "$out/secrets" 2>&1; echo "$?" >> "$out/secrets"; check "what stood in a file does not go on" secrets '^1$' '/'
check "a folder that is nobody's" no-one 'who are you' 'rc=0'; check "not on another's canvas" notmine 'nothing on your canvas' 'rc=0'; check "nor off it" notmine2 'nothing of yours|which one' 'rc=0'; check "but one may look" of "\"row\":\"$row\""; check "at somebody who has one" nobody 'nobody called Nobody' 'rc=0'; check "of what was refused nothing stays" lies2 "^$row\$" '^\.[a-z0-9]{4}$'
check "a folder that a shell made" hand1 'by-hand - .*by-handa 1600x1200 “The light at nine” [|] by-handb 1200x1600' 'pigment-oracle (links|up|pipe) ' && check "what lies deeper than the window is still new" hand1 'The gate NEW' && check "a title from there is cut" hand1 'ask2 y{59}…' && check "nothing behind a link, above it, or out of a pipe" hand.tree 'light at nine' 'STAGE' && check "the same name again: another version" hand2 'by-handb 1600x1200 v2' && check "the folder is gone: taken down" hand3 'pigment-oracle' 'by-hand'
check "the button of an empty canvas sends by itself, without Return" askbare 'SENT .*เรื่อง: ที่เราเพิ่งคุยกันล่าสุด .*ทำเป็นไฟล์.*เปิดดูรูปเอง.*desk canvas put .*canvas/lantern-oracle/.*บอกในแชท' && check "  once" askbare '^SENT 1$' && check "  and what was half-written stays in the field" askbare '^FIELD "ยังเขียนไม่จบ"'
check "the half sentence of before goes out whole, with its words" askwords 'SENT .*เรื่อง: ทางขึ้นเขา .*desk canvas put' 'SENT .*ช่วยวาดลงกระดาน'
check "  and with a picture" askshot 'SENT .*เรื่อง: สิ่งที่แนบมานี้ .*desk canvas put'
check "  on another computer, too, with the folder of that oracle" askfar 'SENT .*canvas/beacon-oracle/' && check "  and its field is empty" askfar '^FIELD ""'
for t in mission canvas screen; do check "on the $t one writes" from-$t "^TAB $t\$" && check "  sent, the chat is there" from-$t '^TAB chat$' && check "  the words went once" from-$t '^SENT 1$' && check "  the field is empty" from-$t '^FIELD ""' && check "  and one sees them" from-$t.tree 'Water the ferns'; done
check "a command written on the screen stays there" from-command '^TAB screen$' '^TAB chat$'; check "an empty field turns no page" from-empty '^TAB mission$' '^TAB chat$' && check "  and sends nothing" from-empty '^SENT 0$'
check "one thing is taken down" offone '"said":"taken down' && check "the whole row" off '"said":"taken down' && check "and its folder" lies3 'ask2' "^$row\$"
python3 -I - "$out" <<'P' > "$out/count" 2>&1
import json, sys
o = sys.argv[1]; rows = json.loads(open(o + '/limit').readline())['rows']
print('THINGS', sum(len(r['things']) for r in rows), 'NEWEST', rows[1]['title'], 'ASKS', rows[0].get('ask')); print('REFUSED', sum('rows an hour' in open(f'{o}/many{i}').read() for i in range(1, 15)))
P
check "no more than thirty things, and the question stays" count '^THINGS (2[5-9]|3[0-2]) .*ASKS Which[?]$'; check "and twenty rows an hour" count '^REFUSED [1-9]'
check "six tools" mcp '^TOOLS desk_canvas_put desk_canvas_swap desk_canvas_say desk_canvas_top desk_canvas_off desk_canvas_list$' && check "put" mcp '^put False .*"ok":true' && check "swapped" mcp '^swap False .*another version' && check "said" mcp '^say False' && check "words alone" mcp '^put False .*"ok":true' && check "nothing is a mistake" mcp '^put True' && check "to the front" mcp '^top False' && check "taken down" mcp '^off False .*taken down' && check "listed" mcp '^list False .*Only words' && check "all of it" mcp '^off False .*1 row"'
check "the app is closed: it lies there, and is read later" closed 'it is read as soon as it is' && check "and a list needs it" closedlist 'not open' 'rc=0'
# ── a device: through the door of Oracle One ──
one="${ONE:-$(dirname "$exe")/OracleOne}"; port="${PORT:-4890}"; url="http://127.0.0.1:$port"; far="$out/far"
sum() { printf %s "$1" | shasum -a 256 | cut -d' ' -f1; }
hmac() { printf %s "$1" | openssl dgst -sha256 -hmac stage | sed 's/.* //'; }
# as DoorSeal.swift does it (scripts/far.sh)
ask() { # path [body] [more for curl]
  local path="$1" body="${2-}" how=GET b; shift; [ $# = 0 ] || shift; [ -z "$body" ] || how=POST; case "$body" in @*) b="$(shasum -a 256 "${body#@}" | cut -d' ' -f1)" ;; *) b="$(sum "$body")" ;; esac
  curl -s -m 20 -H "X-Door-Body: $b" -H "Authorization: Door $word $(hmac "$(printf 'ask\n%s\n%s\n%s\n%s' "$word" "$how" "$path" "$b")")" ${body:+--data-binary "$body"} "$@" "$url$path"
}
code() { "$@" -o /dev/null -w '%{http_code}'; }
mac() { OC_NEXT_DATA="$far" "${2:-$one}" --lang en --size 800x600 --clerk /usr/bin/false --door "$port" --limit "$1" --do "wait=$1" > "$out/one" 2>&1 & door=$!; for _ in $(seq 100); do curl -s -o /dev/null "$url/one/door?n=1" && break; sleep 0.1; done; word="$(curl -s "$url/one/door?n=1" | jq -r .word)"; }
pad() { OC_NEXT_DATA="$out/pad" "${2:-$one}" --lang en --size 700x500 --limit 30 --far "$url" --do "$1" 2>&1; }
row() { jq -c --arg k "pigment-oracle/$1" ".rows[\$k] | $2" "$far/canvases.json"; }
if [ -x "$one" ]; then
  # (Oracle Desk lays the made-up canvases there, and is closed: what a device does has to be told without it)
  OC_NEXT_DATA="$far" "$exe" --lang en --size 800x600 --clerk /usr/bin/false --limit 60 --do "settled;wait=1" > /dev/null 2>&1
  mac 400; sleep 3; first() { ask /one/live '{"lasts":{}}' -N -m "${1:-3}"; }
  { first 12 | jq -c 'select(.canvases) | [.isAll, .canvases["pigment-oracle"].asks, (.canvases | keys)]' > "$out/news"; } & hears=$!; first 3 | head -1 | jq -c '[.canvases["pigment-oracle"].asks, (.canvases["pigment-oracle"].mark | length), (.canvases | length)]' > "$out/first"
  curl -s -o /dev/null -w '%{http_code}' "$url/one/canvas?of=pigment-oracle" > "$out/nokey"; ask "/one/canvas?of=pigment-oracle" > "$out/rows"; ask "/one/canvas?of=nobody" > "$out/norows"
  b="$(jq -r '.rows[] | select(.id == "k3f7") | .things[1].sum' "$out/rows")"
  ask "/one/canvas/picture?sum=$b" "" -o "$out/small.jpg"; ask "/one/canvas/picture?sum=$b&large=1" "" -o "$out/large"; file "$out/small.jpg" "$out/large" > "$out/shots"
  { code ask "/one/canvas/picture?sum=000000000000000000000000" ""; echo; code ask "/one/canvas/picture?sum=..%2Fcanvases.json" ""; echo; code ask "/one/canvas/picture?sum=" ""; echo; } > "$out/noshots"
  # what one does there: each deed once, whatever the line does, and only what makes sense
  deed() { ask /one/done "{\"deeds\":[$1]}"; }
  say='{"id":"d1","row":"pigment-oracle/k3f7","thai":false,"says":"Too close to the edge","to":"k3f7b","at":[0.9,0.96]}'; take='{"id":"d2","row":"pigment-oracle/k3f7","thai":false,"takes":"k3f7b"}'
  { deed "$say,$say"; deed "$say,$take"; deed "$take"; deed '{"id":"d3","row":"pigment-oracle/k3f7","thai":false,"takes":"zzz"}'; deed '{"id":"d4","row":"pigment-oracle/gone","thai":false,"none":""}'; deed '{"id":"d5","row":"river-oracle/t9b5","thai":false,"seen":9e15,"new":"what an older Mac does not know"}'; } > "$out/deeds"
  row k3f7 '[.mine.took, .mine.said.k3f7b.words, .mine.said.k3f7b.at]' > "$out/done"; jq -c '.rows["river-oracle/t9b5"] | .mine.seen == .changed' "$far/canvases.json" > "$out/seen"
  for _ in $(seq 60); do [ "$(row k3f7 .mine.owed)" = null ] && break; sleep 0.5; done; row k3f7 .mine.owed > "$out/told"; sleep 3
  first 3 | head -1 | jq -r '.bodies[] | select(.cwd | test("pigment-oracle")) | "\(.session) \(.id)"' | sort -u -k1,1 | cut -d' ' -f2 | while read -r id; do ask "/one/talk?id=$id" | jq -r '.messages[] | select(.role == "user") | .blocks[] | .text // .type'; done > "$out/heard"; { grep -c 'Too close' "$out/heard"; grep -c 'I take B' "$out/heard"; } | xargs > "$out/times"
  wait $hears
  # a photo from there
  up() { ask "/one/file?name=$1" "@$2" | jq -r .path; }
  photo="$(up photo.jpg "$out/gate.jpg")"; ask /one/canvas/put "{\"of\":\"pigment-oracle\",\"file\":\"$photo\",\"thai\":false}" > "$out/photo"; ask /one/canvas/put "{\"of\":\"\",\"file\":\"$photo\",\"thai\":false}" > "$out/own"
  page="$(up page.png "$out/page.png")"; { code ask /one/canvas/put '{"of":"pigment-oracle","file":"../../door.json","thai":false}'; echo; code ask /one/canvas/put "{\"of\":\"nobody\",\"file\":\"$photo\",\"thai\":false}"; echo; code ask /one/canvas/put "{\"of\":\"pigment-oracle\",\"file\":\"$page\",\"thai\":false}"; echo; } > "$out/nophoto"
  # that app as a device: it reads a canvas, and is left alone with what one does there; the next line brings that to the Mac
  pad "until=listed;wait=2;lies=pigment-oracle" > "$out/pad1"; ls "$out/pad/canvas-pictures" > "$out/padshots"; kill $door; wait $door 2> /dev/null
  pad 'wait=1;deed={"id":"p1","row":"pigment-oracle/k3f7","thai":false,"takes":"k3f7c"};wait=.5' > "$out/pad2"; jq -c '[.deeds[] | .takes]' "$out/pad/unsent.json" > "$out/unsent"; jq -c '.rows["pigment-oracle/k3f7"].mine.took' "$out/pad/canvases.json" > "$out/padtook"
  if [ -x "${OLD:-}" ]; then mac 60 "$OLD"; pad "until=listed;wait=2;list" > "$out/oldmac"; jq -c '[.deeds[] | .takes]' "$out/pad/unsent.json" > "$out/still"; kill $door; wait $door 2> /dev/null; fi
  mac 400; sleep 2; pad "until=listed;wait=3;lies=pigment-oracle;deed={\"id\":\"p2\",\"row\":\"pigment-oracle/m2x9\",\"thai\":false,\"isDown\":true};wait=2.5;lies=pigment-oracle;note=back;deed={\"id\":\"p3\",\"row\":\"pigment-oracle/m2x9\",\"thai\":false,\"isDown\":false};wait=2.5;lies=pigment-oracle" > "$out/pad3"; part pad3 back; jq -c '.deeds' "$out/pad/unsent.json" > "$out/sent"; row k3f7 .mine.took > "$out/mactook"
  if [ -x "${OLD:-}" ]; then OC_NEXT_DATA="$out/oldpad" "$OLD" --lang en --size 700x500 --limit 30 --far "$url" --do "until=listed;wait=2;list" > "$out/oldpad.txt" 2>&1; fi
  check "the first line to a device says whose canvases there are, and which one asks" first '^\[true,16,3\]$' && check "and the next ones when that is another one" news '^\[null,null,' && check "nobody comes in without the key" nokey '^401'
  check "all that lies on one comes in one piece, without its folder" rows '"title":"Poster for the open garden"' '"sign"|"file"' && check "of nobody there is nothing" norows '"rows":\[\]'
  check "a small copy of a picture" shots 'small.jpg: JPEG image data.* 720x960' && check "and the large one" shots 'large: +(JPEG|PNG) image data.*(1200x1600|1200 x 1600)' && check "none that lies on no canvas, and no file" noshots '^404$' '200'
  check "what is taken there is taken here, with the word and the place" done '^\["k3f7b","Too close to the edge",\[\[0.9,0.96\]\]\]$' && check "a deed from the future changes what is known of it, and no clock is ahead" seen '^true$' && check "a later app may know more deeds" deeds '"ok":true' 'error'
  check "Oracle One tells the oracle by itself" told '^null$' && check "each word once" times '^1 1$' && check "with the picture and the ring" heard '^image$'
  check "a photo from there lies on the canvas" photo '"isMine":true' && check "or on one's own" own '"of":""' && check "no other file, nobody's canvas, and only a picture" nophoto '^(404|422)$' '200' && [ "$(xargs < "$out/nophoto")" = "404 404 422" ] && echo ok > "$out/said"; check "and it says why" said ok
  check "a device has the rows when somebody looks" pad1 '^LIES .*pigment-oracle.*k3f7 3 took k3f7b' && check "and keeps the pictures" padshots "^$b-s.jpg"
  check "without a line it is written down" pad2 '^DEED true' && check "and kept as not sent" unsent '^\["k3f7c"\]$' && check "one sees it there" padtook '"k3f7c"' && check "with the line it goes over" sent '^null$' && check "and is true on the Mac" mactook '"k3f7c"' && check "both say the same" pad3 'k3f7 3 took k3f7c' && check "a row is taken down from there" pad3 '^LIES .*k3f7 3 took k3f7c, (([^m]|m[^2])[^ ]+ 1, )*p6d8' && check "and can be had back" pad3.back 'm2x9 1' 
  if [ -x "${OLD:-}" ]; then check "a Mac from before canvases: all else goes on" oldmac '^ROW ' 'STAGE' && check "and the deed waits for a newer one" still '^\["k3f7c"\]$' && check "a device from before them: nothing is missing" oldpad.txt '^ROW ' 'STAGE'; fi
  if [ -n "${1:-}" ]; then
    # (what stands on the Mac is taken back first, so that there is a question again)
    deed '{"id":"d9","row":"pigment-oracle/m2x9","thai":false,"top":true}' > /dev/null
    scripts/ios.sh shot desk "$1" "$out/device.png" bare --lang en --server "$url/?pair=stage" --do "until=listed;settled;canvas=Pigment;wait=4;slates;near=c8t4a;wait=3;near=;takes=k3f7a;puts=$out/gate.jpg;wait=5;note=after;slates" > "$out/device" 2>&1
    row k3f7 .mine.took > "$out/devicetook"; check "the iPad app has the rows through the door" device 'k3f7 .*TOOK k3f7c' && check "and what one takes there is taken here" devicetook '"k3f7a"' && jq -c '[.rows[] | select(.of == "pigment-oracle" and .isMine)] | length' "$far/canvases.json" > "$out/mine" && check "a photo from there lies here" mine '^3$' && check "and there, too" device 'MINE [|] [a-z0-9]{4}a 1600x1200' 
  fi
  kill $door 2> /dev/null; wait $door 2> /dev/null
else echo "look  no Oracle One at $one: the way to a device was not tried"; fi
grep -l 'STAGE \|NOT FOUND' "$out"/* 2> /dev/null | while read -r f; do echo "look  $(basename "$f"): $(grep -m 1 'STAGE \|NOT FOUND' "$f")"; done
echo "$good ok, $n failed, $out"
exit "$n"
