#!/bin/bash
# The friend's side of a shared chat: the real Oracle Desk with an invitation, a made-up host (ShareTry --host) and the real server (signal/signal.ts), in both languages. No network, and nobody's chat.
#   swift build --product ShareTry && swift build --product OracleDesk && EXE=.build/debug/OracleDesk scripts/shareroom.sh      about four minutes; ends with the number of failures
# TRY= ShareTry, BUN= bun, PICS= a folder that keeps the pictures (every state, -th and -en), PORT= six ports from here on are used, ONLY= some of: talk lines odd hostile lost bare liar
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build/debug/OracleDesk}"; case "$exe" in /*) ;; *) exe="$PWD/$exe";; esac; try="${TRY:-$(dirname "$exe")/ShareTry}"; case "$try" in /*) ;; *) try="$PWD/$try";; esac; bun="${BUN:-bun}"; port="${PORT:-47930}"; top="${PICS:-$(mktemp -d)}"; mkdir -p "$top"; top="$(cd "$top" && pwd)"; only="${ONLY:-talk lines odd hostile lost bare liar}"
[ -x "$try" ] && command -v "$bun" > /dev/null || { echo "ShareTry and bun are needed" >&2; exit 2; }
KNOCKS=100000 "$bun" ../signal/signal.ts "$port" > "$top/server.log" 2>&1 & server=$!; pipes=(); trap 'kill $server $(cat "$top"/*.pipe 2>/dev/null) 2>/dev/null' EXIT; sleep 1
kill -0 $server 2>/dev/null || { echo "the server did not start: is port $port in use?" >&2; exit 2; }
# a cable that can be pulled out
cat > "$top/pipe.ts" <<'T'
const [from, to] = process.argv.slice(2).map(Number) as [number, number]
Bun.listen<{ other?: any; held: Uint8Array[] }>({ hostname: "127.0.0.1", port: from, socket: {
  open(a) { a.data = { held: [] }; Bun.connect({ hostname: "127.0.0.1", port: to, socket: { open(b) { a.data.other = b; for (const p of a.data.held) b.write(p); a.data.held = [] }, data(_, d) { a.write(d) }, close() { a.end() }, error() { a.end() } } }).catch(() => a.end()) },
  data(a, d) { a.data.other ? a.data.other.write(d) : a.data.held.push(new Uint8Array(d)) }, close(a) { a.data.other?.end() }, error() {} } })
T
plug() { "$bun" "$top/pipe.ts" "$1" "$port" 8>&- > /dev/null 2>&1 & echo $! > "$top/$1.pipe"; sleep .7; }
pull() { local p; p="$(cat "$top/$1.pipe")"; { kill "$p"; wait "$p"; } 2>/dev/null; sleep .2; }

# ── one run: a host and a friend, both steered from here. l: the language, o: its folder ──
w() { if [ "$l" = th ]; then echo "$1"; else echo "$2"; fi; }
begin() { # NAME LANGUAGE [ARGUMENTS OF THE HOST]
  l="$2"; run="$1-$2"; o="$top/$run"; shift 2; mkdir -p "$o"; mkfifo "$o/in"; : > "$o/do"; n=0; bad=0
  # (over the server alone, where nothing else is said)
  local alone=1; case " $* " in *" --direct "*) alone=;; esac
  ( [ -z "$alone" ] || export OC_NEXT_NODIRECT=1; OC_NEXT_STUN= OC_NEXT_SHARE="http://127.0.0.1:${near:-$port}" exec "$try" --host --lang "$l" "$@" < "$o/in" > "$o/host" 2> /dev/null ) & h=$!
  exec 8> "$o/in"; hears '^BARE' || return 1; bare="$(sed -n 's/^BARE [^#]*#//p' "$o/host")"
  # (a link may name the server. Then it is that one, and here it is the friend's own cable to it)
  link="$(sed -n 's/^LINK [^#]*#//p' "$o/host" | python3 -c 'import base64,json,sys
v,k,c=sys.stdin.read().strip().split("."); d=json.loads(base64.urlsafe_b64decode(c+"=="))
if "s" in d: d["s"]=sys.argv[1]
print(".".join([v,k,base64.urlsafe_b64encode(json.dumps(d,ensure_ascii=False).encode()).decode().rstrip("=")]))' "http://127.0.0.1:${far:-$port}")"
  local who=(--demo --remembers); [ -z "${nobody:-}" ] || who=(--live)
  (cd "$o"; [ -z "${nobody:-}" ] || { mkdir -p home; export HOME="$o/home" CFFIXED_USER_HOME="$o/home" PATH=/usr/bin:/bin; }
   OC_NEXT_SHARE="http://127.0.0.1:${far:-$port}" OC_NEXT_DATA="$o/data" OC_NEXT_ONE_SOCK="$o/none.sock" exec "$exe" "${who[@]}" --lang "$l" --look "$(w dark light)" --size "${size:-760x820}" --limit 900 --do "settled;follow=$o/do" > "$o/log" 2>&1 8>&-) & a=$!
}
host() { printf '%s\n' "$@" >&8; }
hears() { local _; for _ in $(seq 300); do grep -qE -- "$1" "$o/host" && return 0; sleep .1; done; echo "FAIL  $run: the host never said $1"; bad=$((bad + 1)); return 1; }
# (numbered by the lines of the file: a count of this shell is lost where it is asked for in $( ))
does() { local _ k; k=$(($(wc -l < "$o/do") + 1)); printf '%s\n' "$@" "note=till$k" >> "$o/do"; for _ in $(seq 900); do grep -aq "^NOTE till$k$" "$o/log" && return 0; kill -0 $a 2> /dev/null || break; sleep .1; done; echo "FAIL  $run: the app did not do $*"; bad=$((bad + 1)); }
# looks until it is so, for ten seconds: NAME WHAT WORDS [NOT THESE]
sees() { local i; for i in $(seq 25); do does "wait=.3" "tree=$o/$1.tree"; grep -Eqs -- "$3" "$o/$1.tree" && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" "$o/$1.tree"; } && break; done
  does "shot=$top/$1-$l.png"; note "$2" "$(grep -Eqs -- "$3" "$o/$1.tree" && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" "$o/$1.tree"; } && echo yes)" yes; }
note() { n=$((n + 1)); if [ "$2" = "$3" ]; then echo "ok    $l  $1"; else echo "FAIL  $l  $1  [$2]"; bad=$((bad + 1)); fi; }
visit() { does visit; grep -a '^VISIT' "$o/log" | tail -1; }
figures() { visit | sed -n 's/^VISIT door(Optional("\([0-9]*\)")).*/\1/p'; }
opens() { does "url=oracle-desk://join/#$1" "wait=.3"; }
enters() { opens "$link"; does visit=ask; hears '^KNOCKS 1'; does "wait=.4"; host "code $(figures)"; hears '^HERE'; }
over() { echo quit >> "$o/do"; wait $a; exec 8>&-; wait $h; echo "$n $bad" > "$o/sum"; }

talk() { # from the link to the last word
  begin talk "$1" || return; far=
  opens "$link"; sees invited "who invites to which chat, and under which name one goes in" "$(w 'Nat ชวนคุณเข้าแชทกับ Solis' 'Nat invites you to a chat with Solis')" 'session'; note "  and to go in only when one knows who sent it" "$(grep -Ec "$(w 'ที่อยู่อินเทอร์เน็ตของคุณ' 'see your internet address')" "$o/invited.tree")" 1
  note "  nobody is asked before the press" "$(tail -1 "$o/host")" "KNOCKS 0"
  does "press=$(w ขอเข้าแชท 'Ask to come in')"; hears '^KNOCKS 1'; sees door "six figures, and to whom to tell them" 'StaticText "[0-9]( [0-9]){5}"'; note "  that they stay" "$(grep -Ec "$(w เลขไม่เปลี่ยน 'The number stays')" "$o/door.tree")" 1
  local c; c="$(figures)"; does "press=$(w คัดลอกเลข 'Copy the number')"; note "  a press copies them, with words" "$(grep -aEc "^COPIED .*${c:0:2} ${c:2:2} ${c:4:2}\$" "$o/log")" 1
  does "url=oracle-desk://join/#$link"; note "  the same link once more changes nothing" "$(figures)" "$c"
  host "code $c"; sees inside "the page turns into the chat: person and oracle with a face and a name" 'StaticText "Nat, [0-9:]*"'; note "  what is left out is a number" "$(grep -Ec "Solis, [0-9:]*, $(w 'ทำไป 7 ขั้น' '7 steps')" "$o/inside.tree")" 1
  sees server "over the server, and it says so" "$(w 'ผ่านตัวกลาง อ่านไม่ได้' 'a server that cannot read it')"
  does "type=$(w 'ลองเผื่อเมฆไว้ไหม' 'Leave some room for clouds?')" "key=return"; hears '^SUGGESTS'; sees waits "words stand there at once, and wait" "$(w 'รอ Nat กดส่ง' 'Waits for Nat')"
  host drop; sees not "or they were not sent" "$(w 'Nat ไม่ได้ส่งข้อความนี้' 'Nat did not send this one')"
  does "press=$(w แก้แล้วเสนอใหม่ 'Change it and offer')" "wait=.3" "key=return"; for _ in $(seq 50); do [ "$(grep -c '^SUGGESTS' "$o/host")" = 2 ] && break; sleep .1; done; note "  a press brings them back into the field" "$(grep -c '^SUGGESTS' "$o/host")" 2
  host send; sees sent "and then they were" "$(w 'Nat ส่งให้ Solis แล้ว' 'Nat sent it to Solis')"
  host "steps 3" "answer | h | kWh |\\n|---|---|\\n| 10 | 9 |\\n\\n[tmd](https://www.tmd.go.th) [f](file:///etc/hosts) ![p](https://x.example/p.png)"; sees answer "an answer is read as Markdown, and only a web address is a link" 'Link "tmd"' 'Link "f"'
  host "files 2 $(w ดูรูปนี้ 'Look at these')" "mood asks"; sees asks "it asks the person something, and pictures are a number" "$(w 'Solis กำลังถาม Nat อยู่' 'Solis is asking Nat')"; note "  so many" "$(grep -Ec "$(w 'แนบรูปหรือไฟล์ 2 อย่าง' '2 pictures or files')" "$o/asks.tree")" 1
  host "other" "say $(w ต่อเลย 'And on')"; sees works "it did something else, too; and it is at work" "$(w 'Solis กำลังทำงาน' 'Solis is at work')"; note "  not what" "$(grep -Ec "$(w 'ทำเรื่องอื่นด้วย' 'something else, too')" "$o/works.tree")" 1
  host pause "say BEFORE-THE-FRIEND-CAME: said in the pause"; sees rests "a pause" "$(w 'Nat พักไว้ก่อน' 'Nat has paused')"; host "goon 10" "say $(w กลับมาแล้ว 'Back again')"; sees gap "  and how long it was" "$(w 'Nat พักไป 10 นาที' 'Nat paused for 10 min')"
  host free; sees free "their words go straight on, and they are told" "$(w 'ข้อความของคุณไปถึง Solis เลย' 'Your words go straight to Solis')"; does "visit=say straight"; sees straight "  and they do" 'StaticText "straight"'; host "free off"
  does "press=$(w 'ไปดู Desk' 'To my own Desk')"; hears '^AWAY'; sees aside "to one's own computers and back" "$(w 'แชทของ Nat กับ Solis' "Nat's chat with Solis")"; does "press=$(w 'แชทของ Nat กับ Solis' "Nat's chat with Solis")" "wait=.5"
  does "key=cmd+0" "wait=.4"; note "a key that turns the page shows the page, and the chat waits" "$(visit | grep -o 'shown=[a-z]*')" shown=false; does "press=$(w 'แชทของ Nat กับ Solis' "Nat's chat with Solis")" "wait=.5"
  opens "v1.AAAAOElAoyyx9aBNQHgt6aA6bAx63RJvYmJcD3AD2lc"; sees other "another invitation takes nobody out of a chat" "$(w 'อยู่ในแชทของ Nat ต่อ' "Stay in Nat's chat")"; does "press=$(w 'อยู่ในแชทของ Nat' "Stay in Nat's")"; note "  one stays" "$(visit | cut -d' ' -f2)" inside
  host "mood asleep"; sees asleep "it sleeps" "$(w 'Solis หลับอยู่' 'Solis is asleep')"
  does "holds=EMAC-DNEIRF-EHT-EROFEB" "holds=siloS"; note "no word of before, of the pause or for others is in the memory of the friend's app" "$(grep -a '^HOLDS' "$o/log" | sed -n '1s/HOLDS //p')" 0; note "  (and the search finds what is there)" "$([ "$(grep -a '^HOLDS' "$o/log" | sed -n '2s/HOLDS //p')" -gt 0 ] && echo yes)" yes
  note "  nor on any page" "$(cat "$o"/*.tree | grep -c BEFORE-THE)" 0
  host stop; sees stopped "the person ends it" "$(w 'Nat ปิดแชทนี้แล้ว' 'Nat has closed this chat')"; does "press=$(w เสร็จแล้ว Done)" "wait=.4"; note "  and it is gone" "$(visit)" "VISIT none odd=-"
  note "nothing of it lies on this device" "$(grep -rlaE "$(w 'ลองเผื่อเมฆ|พยากรณ์แดด' 'room for clouds|forecast for tomorrow')|${bare#v1.}" "$o/data" 2>/dev/null | wc -l | tr -d ' ')" 0
  over
}
lines() { # nobody answers, and lines that break
  local d=0; [ "$1" = th ] && d=2; near=$((port + 1 + d)); far=$((port + 2 + d)); plug $near; plug $far; begin lines "$1" || return
  opens "$link"; pull $near; sleep .6; does visit=ask; sees away "the Mac sleeps: until when the link is good, and words to wake it" "$(w 'ยังไม่มีใครตอบจาก Mac ของ Nat' "Nat's Mac does not answer")"
  plug $near; hears '^KNOCKS 1'; sees back "it is back: the figures come by themselves" 'StaticText "[0-9]( [0-9]){5}"'; local c; c="$(figures)"
  pull $far; sees doornonet "no line at the door: the number is still good" "$(w 'เลขนี้ยังใช้ได้' 'The number is still good')"; plug $far
  does patience=1 "url=oracle-desk://join/#$link"; for _ in $(seq 40); do visit | grep -q 'quiet=-' && break; sleep .5; done; note "  the same figures afterwards" "$(figures)" "$c"
  host "code $c"; hears '^HERE'; does "wait=.5"
  pull $far; sees nonet "the line is gone" "$(w 'เน็ตหลุด กำลังต่อให้ใหม่ พิมพ์ต่อได้เลย' 'The line is gone. It comes back')"; does "type=$(w ไม่มีเน็ต 'No line here')" "key=return"; sees later "  words wait, and say so" "$(w ส่งให้เองเมื่อต่อได้ 'Goes by itself')"; plug $far; hears '^SUGGESTS'; note "  and go by themselves, once" "$(grep -c '^SUGGESTS' "$o/host")" 1
  pull $near; sees macgone "the Mac goes: since when" "$(w 'Mac ของ Nat หายไปตอน [0-9:]* กลับมา' "Nat's Mac has been away since [0-9:]*[.] It goes")"; plug $near; sees again "  and comes back by itself" "$(w 'ผ่านตัวกลาง' 'through a server')" "$(w หายไปตอน 'been away')"
  does "press=$(w ออก Leave)" "wait=.7"; sees leaves "leaving asks first" "$(w 'ต้องขอลิงก์ใหม่' 'you need a new link')"; does visit=leave; hears '^OVER left'; note "  and the other side hears that it was meant so" "$(tail -1 "$o/host")" "OVER left"
  over; pull $near; pull $far
}
odd() { # links that are none, a link that is used up, and what else ends it
  near=; far=; begin odd "$1" --watch || return
  opens v1.short; sees cut "a link that was cut off" "$(w 'ลิงก์นี้มาไม่ครบ' 'This link is not complete')"; does "press=$(w ปิด Close)" "url=https://x.example/join/#v2.abc"; sees newer "one of a later version" "$(w ต้องใช้แอปรุ่นใหม่กว่า 'needs a newer app')"
  does "press=$(w ปิด Close)" "copied=hello"; sees nothing "the menu, and nothing was copied" "$(w ไม่ใช่ลิงก์คำเชิญ 'is no invitation')"; does "press=$(w ปิด Close)" "copied=https://x.example/join/#$bare"; sees nocard "a copied link; and one that names nobody" "$(w เพื่อนชวนคุณเข้าแชท 'A friend invites you to a chat')"
  does visit=close "key=cmd+k" "wait=.6" "type=look: https://x.example/join/#$link" "wait=.3"; sees finder "pasted into the finder it is a line" "$(w 'Nat ชวนคุณ' 'Nat invites you')"; does "seek=$link"; note "  and the only one" "$(grep -a '^FOUND' "$o/log" | tail -1 | grep -c '| 1$')" 1; does "key=return" "wait=.4"; note "  Return opens it" "$(visit | cut -d' ' -f2)" invited
  # (a clock may be wrong, so one may knock: the server knows this door no more)
  does visit=close "url=oracle-desk://join/#v1.AAAAOElAoyyx9aBNQHgt6aA6bAx63RJvYmJcD3AD2lc.$(printf '{"h":"Nat","c":"Solis","y":"Kim","u":1700000000,"s":"http://127.0.0.1:%s"}' "$port" | base64 | tr -d '=\n')" "wait=.3"; note "one whose day seems to be over may still be tried" "$(visit | cut -d' ' -f2)" invited; does visit=ask; sees late "  and then one hears that it is" "$(w คำเชิญนี้ปิดไปแล้ว 'This invitation is closed')"; does visit=close
  enters; sees watch "who may only watch has no field, and is told" "$(w 'Nat ให้คุณดูอย่างเดียว' 'Nat lets you watch')" 'TextArea'
  host "stop moved"; sees moved "a new chat there ends this one" "$(w 'Nat เริ่มแชทใหม่' 'Nat began a new chat')"; does "press=$(w เสร็จแล้ว Done)"; opens "$link"; does visit=ask; sees used "a link that is used up" "$(w คำเชิญนี้ปิดไปแล้ว 'This invitation is closed')"; over
  begin time "$1" --direct || return; enters; hears '^HERE direct'; sees direct "from device to device, and it says so" "$(w 'AI ของ Nat · ต่อตรง' "Nat's AI · direct")"; does "visit=say direct"; hears '^SUGGESTS [^ ]+ direct'; host send; sees directsent "  words go that way, too" 'StaticText "direct"'
  host "stop time"; sees time "its time is over" "$(w 'ครบเวลาแล้ว|Nat ปิดแชทนี้' 'as long as it may be|has closed this chat')"; over
}
hostile() { # a host who is no friend
  near=; far=; begin hostile en --direct || return; enters; hears '^HERE direct'
  gap() { does "beat=$1"; grep -a '^BEAT' "$o/log" | tail -1 | grep -oE '[0-9]+' | head -1; }
  r() { python3 -c "import sys; print(sys.argv[1] * $2, end='')" "$1"; }
  host "rows 4000"; local a1 b1 c1; a1="$(gap 6)"; note "4,000 rows: they are there" "$(visit | grep -o 'rows=4000')" rows=4000; note "  and nothing stood still for half a second (longest $a1 ms)" "$([ "$a1" -lt 500 ] && echo yes)" yes
  host "flood 10"; b1="$(gap 15)"; hears '^FLOODED 1[0-9]{7}$'; note "10 MB of text, neither (longest $b1 ms)" "$([ "$b1" -lt 500 ] && echo yes)" yes
  does "wheel=400,400,9000" "beat=1" "wheel=400,400,9000"; sees up "one can scroll up in it" 'flood of words'; does "press=To the newest" "wait=.5"
  # (each behind the flood: what is new stands at the end of the transcript, and that one before it)
  host unflood "answer $(r '> ' 3000)x" "say a" "answer $(r '1. ' 2000)" "say b" "answer # $(r '#' 9000)x" "say c" "answer |$(r 'a|' 60)\\n|$(r '-|' 60)\\n$(r 'a|b\n' 2500)" "say d" "answer $(r '- [ ] ' 1500)" "say e" "answer $(r 'http://a.b ' 900)" "say f" 'answer [mybank.com](http://evil.example) ![x](http://evil.example/p.png)'; c1="$(gap 12)"
  sees oddwords "words that are made to break a reader (longest $c1 ms); and where a link really goes" 'evil.example'; note "  the app is there" "$(visit | cut -d' ' -f2)" inside
  host vanish; sees vanished "and is gone" 'coming back'; does visit=leave; over
}
lost() { # the other Mac never comes back: two hours of it, two hundred times as fast
  near=; far=; begin lost "$1" || return; enters; does pace=0.005; host vanish; for _ in $(seq 120); do visit | grep -q '^VISIT over' && break; sleep .5; done
  sees lost "the other Mac did not come back in two hours: it says so, and nobody is said to have closed it" "$(w 'หายไปตั้งแต่ [0-9:]+ แชทนี้จึงจบ' 'It was gone since [0-9:]+, so this chat is over')" "$(w ปิดแชทนี้แล้ว 'has closed this chat')"; over
}
liar() { # a Mac that is none, and tries number after number
  near=; far=; begin liar "$1" || return; OC_NEXT_SHARE="http://127.0.0.1:$port" "$try" --liar --lang "$1" < "$o/in" > "$o/lies" 2> /dev/null & local lies=$!; for _ in $(seq 100); do grep -q '^LINK' "$o/lies" && break; sleep .05; done
  opens "$(sed -n 's/^LINK [^#]*#//p' "$o/lies")"; does visit=ask; sees swapped "the number changed by itself twice: it has stopped, and says what to do" "$(w 'อย่าบอกเลขใคร แล้วขอลิงก์ใหม่ด้วยทางอื่น' 'Tell nobody the number, and ask for a new link')" 'StaticText "[0-9]( [0-9]){5}"'; note "  after two of them" "$(grep -c '^ROUND' "$o/lies")" 2
  kill $lies; host stop; over
}
bare() { # a Mac that has no herdr and nobody on it
  near=; far=; nobody=1; size=420x480; begin bare en || return; does "wait=1" "tree=$o/before.tree"; note "(a Mac without herdr, that says so)" "$(grep -c 'no herdr yet' "$o/before.tree")" 1
  opens "$link"; sees bareinvited "it sees the invitation, and not the card about herdr" 'Nat invites you to a chat' 'herdr'; does visit=ask; hears '^KNOCKS 1'; host "code $(figures)"; sees bareinside "it needs nothing of its own; and has no way to a Desk that is empty" 'Tomorrow the sun' 'herdr|my own Desk'; host stop; sees barestopped "at the end it is asked nothing" 'An AI like this of your own'; over; nobody=
}
for t in $only; do case $t in hostile|bare) langs=en ;; *) langs="th en" ;; esac; all=(); for x in $langs; do ($t $x) & all+=($!); done; wait "${all[@]}"; done
awk '{ n += $1; b += $2 } END { print n " checks, " b " failed"; exit b > 0 }' "$top"/*/sum; rc=$?; echo "pictures: $top"; exit $rc
