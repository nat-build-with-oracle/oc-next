#!/bin/bash
# The pictures that were sent (Sources/OracleCore/Reach/SentShelf.swift): shown, sent again, and cleared away after a yes. The real app on made-up computers, with a folder of pictures made for this, once as the app
# of a Mac and once as a device that comes in through the door of another one. No network, and nothing of yours is touched.
#   for p in OracleDesk OracleOne; do swift build --scratch-path .build-one --product $p; done; scripts/sent.sh      half a minute; ends with the number of failures. SHOTS=DIR takes pictures
set -uo pipefail
cd "$(dirname "$0")/.."
bin="${BIN:-.build-one/debug}"; out="$(mktemp -d /tmp/oc-sent.XXXXXX)" || exit 2; n=0; port="${PORT:-4797}"
trap '[ -z "${door:-}" ] || kill "$door" 2> /dev/null; [ -n "${KEEP:-}" ] && echo "kept: $out" || rm -r "$out"' EXIT
check() { if grep -Eq -- "$3" "$out/$2" 2> /dev/null && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1"; n=$((n + 1)); fi; }
is() { if [ "$2" = "$3" ]; then echo "ok    $1"; else echo "FAIL  $1: $2, not $3"; n=$((n + 1)); fi; }
# 130 pictures, one for each of the hours that ended two days ago, the newest is p001. And what is not ours to clear away: a file with another name, a video
fill() {
  mkdir -p "$1/sent" "$1/data"
  python3 -I - "$1/sent" <<'P'
import colorsys, os, struct, sys, time, zlib
to, now = sys.argv[1], time.time()
def png(n):
    r, g, b = (int(255 * v) for v in colorsys.hsv_to_rgb(n * 0.13 % 1, 0.55, 0.85)); w, h = 640, 400 if n % 2 else 800
    part = lambda k, d: struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d))
    rows = b"".join(b"\0" + bytes((r, g, b)) * (w * (y + 1) // h) + bytes((245, 245, 240)) * (w - w * (y + 1) // h) for y in range(h))
    return b"\x89PNG\r\n\x1a\n" + part(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + part(b"IDAT", zlib.compress(rows)) + part(b"IEND", b"")
def put(name, data, at):
    f = os.path.join(to, name); open(f, "wb").write(data); os.utime(f, (at, at))
for n in range(1, 131): put("20261201000000-abcde-p%03d.png" % n, png(n), now - 172800 - n * 3600)
put("family.png", png(3), now - 9e6); put("20261201000000-abcde-film.mp4", b"film", now - 9e6)
P
  # p128 waits in the box of somebody, p129 in the draft of another app, and a canvas shows p127
  mkdir -p "$1/data/canvas/solis-oracle/k3f7"; echo '{"text":"20261201000000-abcde-p127.png"}' > "$1/data/canvas/solis-oracle/k3f7/row.json"
  echo '{"notes":{"k1":{"id":"k1","by":"","at":5,"reads":false,"text":"Look","changed":5,"state":"dropped","kept":{"to":"x","files":["20261201000000-abcde-p128.png"]}}}}' > "$1/data/notes.json"
  echo '{"files":{"s:1":[{"path":"20261201000000-abcde-p129.png"}]}}' > "$1/data/local-one.json"
}
count() { ls "$1/sent" | grep -c "^2026.*p[0-9]*\.png$"; }
has() { [ -e "$1/sent/20261201000000-abcde-$2" ] && echo yes || echo no; }
shot() { [ -z "${SHOTS:-}" ] || printf ';wait=1;shot=%s/%s.png' "$SHOTS" "$1"; }
desk() { local d="$1" f="$2"; shift 3; OC_NEXT_SENT="$d/sent" OC_NEXT_DATA="$d/data" "$bin/OracleDesk" --lang "${lang:-en}" --look "${look:-dark}" --size 1000x900 --limit 60 --clerk /usr/bin/false "$@" --do "settled;$do" > "$out/$f" 2>&1; }
steps() { echo "watch=Solis/1;wait=1;history;wait=1.5;tree=$out/$1.tree$(shot "$1-page");press=Choose p002.png;wait=.2;press=Attach 1 picture;wait=1.2;tree=$out/$1-bag.tree;reply=This one again;wait=4;talk;sent"; }
clears() { echo "watch=Solis/1;wait=1;history=100;wait=1.5;press=Look, then delete;wait=1;tree=$out/$1-asks.tree$(shot "$1-asks");press=Keep them;wait=.5;tree=$out/$1-kept.tree;press=Look, then delete;wait=.6;press=Delete 27;wait=1.5;tree=$out/$1-after.tree$(shot "$1-after")"; }

fill "$out/mac"; fill "$out/far"; fill "$out/bare"; mkdir -p "$out/dev/data" "$out/dev/sent"
OC_NEXT_SENT="$out/far/sent" OC_NEXT_DATA="$out/far/data" "$bin/OracleOne" --lang en --size 700x600 --limit 58 --clerk /usr/bin/false --door "$port" --do "wait=55" > "$out/one" 2>&1 & door=$!
for _ in $(seq 80); do curl -s -o /dev/null "http://127.0.0.1:$port/one/door?n=1" && break; sleep .2; done
( do="$(steps mac)"; desk "$out/mac" mac.txt --; count "$out/mac" > "$out/mac.n1"; do="$(clears mac)"; desk "$out/mac" mac2.txt -- ) & a=$!
( do="$(steps far)"; desk "$out/dev" far.txt -- --far "http://127.0.0.1:$port"; count "$out/far" > "$out/far.n1"; do="$(clears far)"; desk "$out/dev" far2.txt -- --far "http://127.0.0.1:$port" ) & b=$!
# however many there are: none goes by itself when a new one comes
echo 100 > "$out/bare/sent/.keep"; cp "$out/bare/sent/family.png" "$out/new.png"
( do="watch=Solis/1;wait=1;bag=$out/new.png;wait=3"; desk "$out/bare" bare.txt -- ) & c=$!
wait $a $b $c

for w in mac far; do
  t="the Mac"; [ $w = mac ] || t="a device"
  check "$t: all of them are there, and how many are kept" $w.tree '130 pictures · .*' 'family|film'
  check "$t: the number can be changed" $w.tree 'How many are kept: Keep the last 200'
  check "$t: one that is chosen lies in the field" $w-bag.tree 'Remove p002.png'
  check "$t: it goes with the message, under the name it has" $w.txt 'SENT .*20261201000000-abcde-p002.png|abcde-p002.png'
  is "$t: and no second copy of it is made" "$(cat "$out/$w.n1")" 130
  check "$t: what is old is shown by its name" $w-asks.tree '"p10[1-9].png"' 'p12[789].png'
  check "$t: with its number and size" $w-asks.tree 'Delete 27 pictures · [0-9.]+ KB'
  check "$t: Keep them deletes nothing" $w-kept.tree '130 pictures'
  is "$t: after the yes 103 are left: the last 100, and three that are still used" "$(count "$out/$w")" 103
  is "$t: what a canvas shows stays" "$(has "$out/$w" p127.png)" yes
  is "$t: the one that was sent again counts as new" "$(has "$out/$w" p002.png)" yes
  is "$t: what waits in the box stays" "$(has "$out/$w" p128.png)" yes
  is "$t: what waits in a draft stays" "$(has "$out/$w" p129.png)" yes
  is "$t: the oldest is gone" "$(has "$out/$w" p130.png)" no
  is "$t: the video stays" "$(has "$out/$w" film.mp4)" yes
  is "$t: a file that is not ours stays" "$([ -e "$out/$w/sent/family.png" ] && echo yes)" yes
  check "$t: the page shows what is left" $w-after.tree '103 pictures'
done
is "a new picture comes, and none of the old ones goes by itself" "$(count "$out/bare") $(ls "$out/bare/sent" | grep -c new.png)" "130 1"
# the door hands out nothing but these pictures
word="$(curl -s "http://127.0.0.1:$port/one/door?n=1" | jq -r .word)"; none="$(printf '' | shasum -a 256 | cut -d' ' -f1)"
get() { curl -s -m 10 -o "$out/got" -w '%{http_code}' -H "X-Door-Body: $none" -H "Authorization: Door $word $(printf 'ask\n%s\nGET\n%s\n%s' "$word" "$1" "$none" | openssl dgst -sha256 -hmac stage | sed 's/.* //')" "http://127.0.0.1:$port$1"; }
is "the door gives a picture" "$(get "/one/sent/picture?name=20261201000000-abcde-p001.png")" 200
is "a small one of it is a JPEG" "$(get "/one/sent/picture?name=20261201000000-abcde-p001.png&small=1") $(head -c 2 "$out/got" | xxd -p)" "200 ffd8"
for bad in family.png .keep 20261201000000-abcde-film.mp4 ../data/notes.json 20261201000000-abcde-../x.png; do is "and not $bad" "$(get "/one/sent/picture?name=$bad")" 404; done
echo "$n failures"; exit "$n"
