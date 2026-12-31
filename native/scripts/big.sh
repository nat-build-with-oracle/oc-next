#!/bin/bash
# big.sh: a large file on its way from an iPad to the Mac (Sources/OracleCore/Reach/BigFile.swift): in pieces, over a line that breaks again and again, and whole at the end. Oracle One is the Mac here,
# with its door, Oracle Desk stands in for the iPad (--far), and between them a small line of ours that is cut every eleven megabytes. Nothing leaves this computer.
#   EXE=…/OracleDesk ONE=…/OracleOne scripts/big.sh      about half a minute; ends with the number of failures. OLD=… an Oracle One from before it
set -u; cd "$(dirname "$0")/.."; exe="${EXE:-$PWD/.build-release/release/OracleDesk}"; one="${ONE:-$(dirname "$exe")/OracleOne}"; port="${PORT:-4811}"; while lsof -nP -iTCP:"$port" -sTCP:LISTEN > /dev/null 2>&1 || lsof -nP -iTCP:$((port + 1)) -sTCP:LISTEN > /dev/null 2>&1; do port=$((port + 7)); done; out="$(mktemp -d)"; n=0
check() { if /usr/bin/grep -qE -- "$3" "$out/$2" 2>/dev/null && { [ -z "${4:-}" ] || ! /usr/bin/grep -qE -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1   ($2)"; tail -3 "$out/$2" 2>/dev/null | cut -c1-200; n=$((n + 1)); fi; }
mine=""; quit() { for p in $mine; do kill "$p" 2> /dev/null; done; [ -n "${KEEP:-}" ] && echo "kept: $out" || rm -r "$out" 2> /dev/null; }
trap quit EXIT
head -c 64000000 /dev/urandom > "$out/film.mp4"; mkfile -n 2100m "$out/huge.mov"; home="$out/home"; mkdir -p "$home"
cat > "$out/line.py" <<'P'
# line.py FROM TO EVERY TIMES: a line to a port of this computer that breaks after so many bytes, so many times
import asyncio, sys
a, b, every, times = map(int, sys.argv[1:5]); gone = cuts = 0
async def meets(r, w):
    global gone
    try: R, W = await asyncio.open_connection('127.0.0.1', b)
    except OSError: return w.close()
    async def goes(f, t, counts):
        global gone, cuts
        try:
            while d := await f.read(65536):
                if counts:
                    gone += len(d)
                    if cuts < times and gone >= every: gone = 0; cuts += 1; print('CUT', cuts, flush=True); w.transport.abort(); W.transport.abort(); return
                t.write(d); await t.drain()
        except (OSError, asyncio.CancelledError): pass
        finally:
            try: t.close()
            except OSError: pass
    await asyncio.gather(goes(r, W, True), goes(R, w, False))
async def main():
    async with await asyncio.start_server(meets, '127.0.0.1', a): await asyncio.Event().wait()
asyncio.run(main())
P
python3 -I "$out/line.py" $((port + 1)) "$port" 11000000 4 > "$out/line" 2>&1 & mine="$!"
# (what was sent lies in the home of whoever runs it: here it gets one of its own)
mac() { HOME="$home" CFFIXED_USER_HOME="$home" OC_NEXT_DATA="$out/$2.data" "$1" --lang en --size 900x700 --limit 85 --door "$3" --do "until=listed;wait=75" > "$out/$2" 2>&1 & mine="$mine $!"; for _ in $(seq 150); do curl -s -o /dev/null "http://127.0.0.1:$3/one/hello" && break; sleep .1; done; }
pad() { OC_NEXT_DATA="$out/$1.data" /usr/bin/time -l "$exe" --lang en --look dark --size 1000x900 --limit 80 --far "http://127.0.0.1:$2" --do "settled;$3" > "$out/$1" 2>&1; }
mac "$one" mac "$port"
pad big $((port + 1)) "watch=Solis;wait=1;bag=$out/film.mp4;wait=.7;bags;tree=$out/big.tree;arrived;type=Look at this film;wait=.3;tree=$out/field.tree;push;wait=3;tree=$out/after.tree"
check "a film of 64 megabytes goes, and one sees how far it is" big '^BAGS film.mp4 [0-9]+ %'
check "the line broke four times" line '^CUT 4$' && check "  and it is there all the same" big '^BAGS film.mp4 there$'
lies="$home/.cache/oc-next/sent"; f="$(ls "$lies"/*-film.mp4 2> /dev/null | head -1)"; [ -n "$f" ] && cmp -s "$f" "$out/film.mp4" && echo "ok      every byte of it, once" || { echo "FAIL    every byte of it, once   (${f:-nothing there})"; n=$((n + 1)); }
[ -d "$lies" ] && [ -z "$(ls -A "$lies" | grep '^\.part-')" ] && echo "ok      and no piece is left behind" || { echo "FAIL    and no piece is left behind"; n=$((n + 1)); }
check "it goes with the words" after.tree 'Look at this film' 'Text(Area|Field) "[^"]*Look at this film'
m="$(awk '/maximum resident/ { print int($1 / 1048576) }' "$out/big")"; echo "      (the app took ${m} MB at most)"
pad huge $((port + 1)) "watch=Solis;wait=.6;bag=$out/huge.mov;arrived"
check "more than two gigabytes are too much, and it says so" huge 'BAGS huge.mov That file is too large. One may have up to 2 GB'
if [ -x "${OLD:-}" ]; then mac "$OLD" old $((port + 2)); pad before $((port + 2)) "watch=Solis;wait=.6;bag=$out/film.mp4;arrived"; check "a Mac from before that says that it is too old" before 'BAGS film.mp4 Oracle One on the Mac is too old'; fi
[ $n = 0 ] && echo "all of it" || echo "$n failed"; exit $n
