#!/bin/bash
# A chat that is open to a friend, at the person's side (Sources/OracleDesk/ShareCard.swift, ShareStrip.swift): the card that asks somebody in, the strip under the head, the six boxes at the door, the friend's
# words over the field, and the end of it. The real app on made-up computers and the real server of ../signal, on this Mac alone. The friend is ShareTry (--friend), the same code as in the app without a page;
# once it is a second Oracle Desk, because the line straight from one to the other needs WebKit.
#   for p in OracleDesk ShareTry; do swift build --product $p; done; scripts/shareviews.sh      two minutes; ends with the number of failures. SHOTS=DIR keeps the pictures, EXE= another binary, PORT= another port
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-$PWD/.build/debug/OracleDesk}"; try="${TRY:-$(dirname "$exe")/ShareTry}"; port="${PORT:-47930}"; out="$(mktemp -d /tmp/oc-shareviews.XXXXXX)" || exit 2; shots="${SHOTS:-$out}"; n=0; all=0; fd=10; mkdir -p "$shots"
[ -x "$try" ] || { echo "no ShareTry beside $exe: swift build --product ShareTry"; exit 2; }
ends() { local p; for p in $(cat "$out"/*.pid 2> /dev/null); do kill "$p" 2> /dev/null; done; }; trap ends EXIT
check() { all=$((all + 1)); if /usr/bin/grep -Eq -- "$3" "$out/$2" 2> /dev/null && { [ -z "${4:-}" ] || ! /usr/bin/grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1   ($2)"; n=$((n + 1)); fi; }
is() { all=$((all + 1)); if [ "$2" = "$3" ]; then echo "ok    $1"; else echo "FAIL  $1: $2, not $3"; n=$((n + 1)); fi; }
server() { KNOCKS=100000 bun ../signal/signal.ts "$1" > "$out/server$1" 2>&1 & echo $! > "$out/server$1.pid"; for _ in $(seq 100); do curl -s -o /dev/null "http://127.0.0.1:$1/health" && return; sleep .1; done; echo "the server does not start"; exit 2; }
# host NAME STEPS: a window that does these, and then every line of NAME.do. LANG_, LOOK, SIZE, AT (the port of its server), DEAF
host() { : > "$out/$1.do"; OC_NEXT_DEAF="${DEAF:-0.6}" OC_NEXT_SHARE="http://127.0.0.1:${AT:-$port}" OC_NEXT_STUN= OC_NEXT_DATA="$out/$1.data" "$exe" --lang "${LANG_:-en}" --look "${LOOK:-dark}" --size "${SIZE:-760x820}" --limit 230 --do "settled;$2;follow=$out/$1.do" > "$out/$1" 2>&1 & echo $! > "$out/$1.pid"; }
say() { printf '%s\n' "${@:2}" >> "$out/$1.do"; }
# (how long a busy Mac takes no script can know: every step waits for what it is about)
sees() { local _; for _ in $(seq $((${3:-60} * 10))); do /usr/bin/grep -Eq -- "$2" "$out/$1" 2> /dev/null && return 0; sleep .1; done; echo "      ($1 never said: $2)"; return 1; }
link() { sees "$1" 'join/#v1' && /usr/bin/grep -oE 'http://127[^ ]*/join/#v1[A-Za-z0-9_.-]*' "$out/$1" | tail -1; }
# friend NAME LINK: somebody comes with it. tells NAME WORDS: what they say, or do (/behind, /leave)
friend() { mkfifo "$out/$1.in"; OC_NEXT_NODIRECT=1 OC_NEXT_SHARE="http://127.0.0.1:${AT:-$port}" "$try" --friend "$2" < "$out/$1.in" > "$out/$1" 2> /dev/null & echo $! > "$out/$1.pid"; fd=$((fd + 1)); eval "exec $fd> \"$out/$1.in\"; fd_$1=$fd"; }
tells() { eval "printf '%s\n' \"\$2\" >&\$fd_$1"; }
code() { sees "$1" '^CODE' && sed -n 's/^CODE //p' "$out/$1" | tail -1; }
shot() { echo "shot=$shots/$1.png"; }
# opens NAME WHO: the card of this chat, a name, the link; and the friend NAME-friend goes in
opens() { say "$1" "invite=$2" "type=Ann" "wait=.3" "press=Copy the link"; local l; l="$(link "$1")" || return 1; friend "$1_f" "$l"; local c; c="$(code "$1_f")" || return 1; say "$1" "appears=Ann is at the door" "wait=.4" "type=$c" "appears=Ann is in"; sees "$1_f" '^HEAD'; }
server "$port"; server "$((port + 1))"

# ── the whole way: asked in, at the door, inside, words, a pause, an hour, away, the end ──
way() {
  DEAF=4 host way "watch=Solis/3;wait=1.2;hold=Solis/3/card;lines;take=share;appears=Share this chat with a friend;wait=.6;tree=$out/card0.tree;press=Copy the link;wait=.4;shares;note=nameless"
  say way "type=Ann" "wait=.4" "tree=$out/card.tree" "$(shot 1-card)" "press=Copy the link" "appears=Waiting for Ann" "tree=$out/waits.tree" "$(shot 2-waits)" "wait=4.5" "tree=$out/waits2.tree" "note=waited"
  local l c w; l="$(link way)" || return; sees way '^NOTE waited'; friend ann "$l"; c="$(code ann)" || return; w="$(printf '%06d' $(((10#$c + 1) % 1000000)))"
  say way "appears=Ann is at the door" "wait=.5" "tree=$out/door.tree" "type=${w:0:4}" "wait=.3" "$(shot 3-door)" "type=${w:4:2}" "appears=That is not the number" "tree=$out/wrong.tree" "$(shot 4-wrong)" "type=$(python3 -I -c 'import sys; print("".join(chr(0xE50 + int(c)) for c in sys.argv[1]))' "${c:0:3}") ${c:3:3}" "appears=Ann is in this chat" "wait=1.2" "tree=$out/here.tree" "$(shot 5-here)" "shares" "mission" "wait=.5" "tree=$out/mission.tree" "screen" "wait=.5" "tree=$out/screen.tree" "screen=off"
  sees ann '^ROW oracle' || return; sees way '^SHARE Ann .* here' ; cp "$out/ann" "$out/ann.first"
  tells ann "/types"; say way "appears=is writing"; sees way 'SEEN is writing'
  tells ann "Mind the clouds: look at tmd.go.th, and at ~/solis/wind.csv"
  # (deaf for four seconds here, not for 0.6: a press that comes at once finds it so on the busiest Mac)
  say way "appears=Ann suggests" "press=Send to Solis" "wait=.3" "key=return" "note=deaf" "sent" "wait=4.5" "tree=$out/suggest.tree" "$(shot 6-suggestion)" "key=return" "key=space" "wait=.3" "note=keys" "sent" "slow=3" "press=Send to Solis" "wait=1" "tree=$out/going.tree" "slow=0" "appears=Got it" "wait=1" "note=pressed" "sent" "tree=$out/sent.tree" "$(shot 7-sent)" "note=seven"
  sees ann '^ROW guest' || return; sees way '^NOTE seven'
  tells ann "Say it in Thai"; say way "appears=Say it in Thai" "wait=4.5" "press=Edit" "wait=.6" "goes" "tree=$out/edit.tree" "$(shot 7b-edit)" "press=Make it small" "wait=.6" "watch=Solis/3" "note=edited"; sees way '^NOTE edited'
  tells ann "Never mind"; say way "appears=Never mind" "wait=4.5" "press=Not" "wait=.6" "tree=$out/not.tree" "note=notted"; sees way '^NOTE notted'
  tells ann "$(printf 'line %s of a long one\\n' $(seq 1 20))the end of it"; say way "appears=Read all of it" "tree=$out/long.tree" "$(shot 8-long)" "wait=4.5" "press=Read all of it" "wait=.5" "press=Send to Solis" "wait=.3" "note=unread" "sent" "wait=4.5" "tree=$out/long2.tree" "$(shot 9-long-read)" "press=Send to Solis" "wait=1" "field"
  sees ann '^ROW guest: line 1' || return
  say way "strip=pause" "appears=sees nothing new" "reply=PAUSED: the salaries" "wait=4" "tree=$out/pause.tree" "$(shot 10-pause)" "shares" "press=Go on" "appears=Ann is in this chat" "wait=4" "reply=We are back" "wait=4" "tree=$out/back.tree" "$(shot 11-back)" "note=back"
  sees ann '^ROW host: We are back' || return
  say way "strip=asks" "wait=.4" "tree=$out/hour.tree" "$(shot 12-hour)" "press=Let Ann send for an hour" "wait=1" "tree=$out/free.tree" "note=free"; sees way '^NOTE free'; tells ann "Straight in"; sees ann '^ROW guest: Straight in'; say way "sent" "strip=enough" "wait=.5" "tree=$out/enough.tree" "note=enough"; sees way '^NOTE enough'
  tells ann "/behind"; say way "appears=Ann is away since" "tree=$out/away.tree" "$(shot 13-away)" "note=away"; sees way '^NOTE away'; tells ann "/back"; say way "appears=Ann is in this chat" "wait=.5" "shares" "press=Stop sharing with Ann" "appears=No longer shared" "wait=.3" "tree=$out/over.tree" "$(shot 14-over)" "reply=AFTER THE END" "wait=3" "strip=away" "wait=.5" "shares" "tree=$out/clear.tree" "quit"
  sees ann '^OVER' ; sees way '^SHARES 0 apart 0 eyes $' 20
}
# ── two with one link, and it is taken back ──
two() {
  host two "watch=River/1;wait=1;invite=River/1;type=Ann;wait=.3;press=Copy the link"; local l; l="$(link two)" || return; friend two_a "$l"; friend two_b "$l"; code two_a > /dev/null; code two_b > /dev/null
  say two "appears=2 have come with this link" "tree=$out/two.tree" "$(shot 15-two)" "press=Cancel" "wait=1.2" "shares" "tree=$out/two2.tree" "note=cancelled"; sees two '^NOTE cancelled'; sees two_a '^OVER'; sees two_b '^OVER'
}
# ── the card is not open: on the page, and its small signs. From the next words on, and only to look at ──
page() {
  host page "invite=River/1;inviting=next;inviting=watches;wait=.3;tree=$out/next.tree;type=Ann;wait=.3;press=Copy the link;wait=1;press=Close;wait=.8;level=sessions;wait=.8;tree=$out/page.tree;$(shot 16-page-waits)"
  local l; l="$(link page)" || return; friend page_f "$l"; local c; c="$(code page_f)" || return
  say page "appears=Ann is at the door" "wait=.4" "$(shot 17-page-door)" "type=$c" "appears=Ann is in your chat with River" "wait=1" "tree=$out/page2.tree" "$(shot 18-page-here)" "shares" "note=in"; sees page '^NOTE in'; sees page_f '^HEAD'; sleep 1.5; cp "$out/page_f" "$out/page_f.first"; tells page_f "May I?"; sees page_f '^FATE .*: no$'
  say page "press=Ann is in your chat with River" "wait=1.5" "reply=How high is it now?" "wait=4" "stand=small" "wait=1" "tree=$out/small.tree" "$(shot 19-small)" "note=small"; sees page_f '^ROW host: How high'; sees page '^NOTE small'
}
# ── a suggestion while the card is not open; the friend goes, and only then the person sends it; the app is closed ──
quits() {
  host quits "wait=.1"; opens quits Pigment || return; say quits "press=Close" "wait=.8" "note=shut"; sees quits '^NOTE shut'; tells quits_f "Number 3, please"
  say quits "appears=Ann suggests something" "wait=.4" "tree=$out/apart.tree" "$(shot 20-page-suggests)" "shares" "press=Read it" "wait=1.5" "tree=$out/read.tree" "note=read"; sees quits '^NOTE read'; tells quits_f "/behind"
  say quits "appears=Ann is away" "press=Send to Pigment" "wait=6" "shares" "tree=$out/gone.tree" "note=gone"; sees quits '^NOTE gone' || return; tells quits_f "/back"; sees quits_f '^ROW guest: Number 3'; say quits "quits"; sees quits_f '^OVER' 15
}
# ── the server goes, and comes back; the friend leaves by themselves ──
server2() {
  AT=$((port + 1)) host cut "watch=River/1;wait=.6"; AT=$((port + 1)) opens cut River/1 || return; sees cut_f '^ROW'; kill "$(cat "$out/server$((port + 1)).pid")"
  say cut "appears=does not reach the server" "wait=.3" "tree=$out/cut.tree" "$(shot 21-cut)" "shares" "note=cut"; sees cut '^NOTE cut'; server "$((port + 1))"; say cut "wait=1"; sees cut_f '^QUIET -$' 5; sleep 12; say cut "tree=$out/cut2.tree" "shares" "note=again"; sees cut '^NOTE again'
}
# ── another session at that place; and a question of Claude Code is for the person alone ──
moved() {
  host moved "watch=Mosaic/1;wait=.6"; opens moved Mosaic/1 || return; say moved "crowd=2" "appears=began anew" "wait=.3" "tree=$out/moved.tree"; sees moved_f '^OVER'
}
asks() {
  host asks "watch=Homekeeper;wait=1"; opens asks Homekeeper || return; tells asks_f "Everything"; say asks "appears=Ann suggests" "wait=1.2" "press=Send to Homekeeper" "wait=.6" "tree=$out/asks.tree" "sent" "$(shot 22-asks)" "note=asked"; sees asks '^NOTE asked'
}
# ── forty others have the link, too: the strip says so, and what helps ──
crowd() {
  host crowd "watch=River/1;wait=1;invite=River/1;type=Ann;wait=.3;press=Copy the link"; local l; l="$(link crowd)" || return; "$try" --crowd "$l" > "$out/others" 2> /dev/null
  say crowd "appears=Others have this link" "wait=.4" "tree=$out/crowd.tree" "$(shot 32-crowd)" "shares" "note=crowd"; sees crowd '^NOTE crowd'; say crowd "press=Cancel" "wait=1" "shares" "quit"
}
# ── an oracle at work, from the next words on: what the person writes now does not go out yet, and it says so ──
begins() {
  host begins "watch=Petkeeper;wait=1;invite=Petkeeper;inviting=next;type=Ann;wait=.3;press=Copy the link"; local l c; l="$(link begins)" || return; friend begins_f "$l"; c="$(code begins_f)" || return
  say begins "appears=Ann is at the door" "wait=.4" "type=$c" "appears=Ann is in this chat" "wait=1" "tree=$out/begins.tree" "$(shot 31-begins)" "note=begins"; sees begins '^NOTE begins'
}
# ── straight from one device to the other: the friend is an Oracle Desk, too ──
direct() {
  host direct "watch=River/1;wait=.6;invite=River/1;type=Ann;wait=.3;press=Copy the link"; local l c; l="$(link direct)" || return
  host other "url=oracle-desk://join/#${l#*#};wait=.3;visit=ask;wait=1.5;visit"; sees other '^VISIT door.Optional' || { say other "wait=2" "visit"; sees other '^VISIT door.Optional' || return; }; c="$(sed -n 's/^VISIT door(Optional("\([0-9]*\)")).*/\1/p' "$out/other")"
  say direct "appears=Ann is at the door" "wait=.4" "type=$c" "appears=Ann is in this chat" "wait=8" "tree=$out/direct.tree" "$(shot 23-direct)" "shares" "note=direct"; sees direct '^NOTE direct'; say other "visit=say By which way?" "wait=1" "visit" "note=said"; say direct "appears=Ann suggests" "wait=1" "press=Stop sharing with Ann" "note=stopped"; sees direct '^NOTE stopped'; say other "wait=5" "visit" "note=end"; sees other '^NOTE end'
}
# ── in Thai, light and larger; and the link as a picture ──
thai() {
  LANG_=th LOOK=light SIZE=1100x860 host thai "watch=Solis/3;wait=1;invite=Solis/3;type=แอน;wait=.4;tree=$out/th-card.tree;$(shot 24-th-card);press=โชว์ QR;wait=1;tree=$out/th-code.tree;$(shot 25-th-code);press=ส่งลิงก์ผ่าน;wait=.3;press=คัดลอกลิงก์;wait=.6;$(shot 26-th-waits)"
  local l c; l="$(link thai)" || return; friend th "$l"; c="$(code th)" || return; say thai "appears=แอนอยู่หน้าประตู" "wait=.5" "$(shot 27-th-door)" "type=$c" "appears=แอนอยู่ในแชทนี้" "wait=1.2" "tree=$out/th-here.tree"; sees th '^HEAD'; tells th "เมื่อวานเมฆบ่ายทำให้คลาดไปเยอะ ลองเผื่อไว้ไหม"
  say thai "appears=แอนเสนอ" "wait=1" "tree=$out/th-says.tree" "$(shot 28-th-says)" "strip=pause" "wait=1" "$(shot 29-th-pause)" "strip=stop" "wait=.5" "tree=$out/th-over.tree" "$(shot 30-th-over)" "note=over"; sees thai '^NOTE over'
}
# (two at a time: each is a whole app or two, and somebody works on this Mac)
way & a=$!; two & b=$!; wait $b; page & b=$!; wait $b; quits & b=$!; wait $b; server2 & b=$!; wait $b; moved & b=$!; wait $b; asks & b=$!; wait $b; begins & b=$!; wait $b; crowd & b=$!; wait $b; direct & b=$!; wait $b; thai & b=$!; wait $b; wait $a
# (what stood in the made-up terminals at that note)
part() { awk -v n="NOTE $3" '$0 ~ "^" n { on = 1; next } on && /^SENT/ { got = 1; print; next } got && /^  SENT/ { print; next } got { exit }' "$out/$1" > "$out/$2"; }
part way deaf.sent deaf; part way keys.sent keys; part way pressed.sent pressed; part way unread.sent unread

check "a crowd with the same link: the strip says that others have it, and to send a new one" crowd.tree 'Ann cannot get in. Cancel, and send a new link another way'
check "the row stands in the menu of a chat" way '^MENU .*Share with a friend…'
check "without a name there is no link" card0.tree 'Copy the link' 'from my next'; is "  and none is made" "$(sed '/^NOTE nameless/q' "$out/way" | /usr/bin/grep -c COPIED)" 0
check "the card shows the person's own last words, and how many the friend gets after them" card.tree '“Fill in the missing days too” and 1 more'
check "  that the net under the words has holes" card.tree 'but not every kind'; check "  and whose words wait for a press" card.tree "Ann's words wait for your press"; check "  one's own name is a guess, and can be changed" card.tree 'You are Kim. Change it'
check "what is copied says who asks in to what, and until when" way '^COPIED Kim invites you to a chat with Solis, by a link for you alone that is good until '
check "the strip waits for them, says that it is copied" waits.tree 'Copied. Now send it to Ann'; check "  and then until when it is good" waits2.tree 'The link is good until (tomorrow|today) '
check "  it can be copied again, and taken back" waits2.tree 'Button "Copy the link again"' && check "  " waits2.tree 'Button "Cancel"'
check "the empty field says who will read along" waits.tree 'To Solis. Ann will see it'
check "somebody at the door: six boxes that take the keys at once" door.tree 'TextField "The six figures of Ann"'
check "a wrong number says so, and the boxes are empty" wrong.tree 'That is not the number. Ask again' 'TextField "[0-9]'
check "the right one, half of it in Thai figures, opens by itself" way '^SEEN Ann is in this chat'
check "the strip says by which way" here.tree 'through a server that cannot read it' && check "  and has the menu and Stop" here.tree 'Stop sharing with Ann'
check "the chat has a line where the friend's eyes begin" here.tree 'Ann sees from here on'; check "the empty field says that the friend reads along" here.tree 'To Solis. Ann sees it, too'
check "the strip stands in the tab of the mission" mission.tree 'Ann is in this chat'; check "  and in that of the terminal" screen.tree 'Ann is in this chat'
check "the friend's hands hold the chat from there on" ann.first '^ROW host: Fill in the missing days too'; check "  and nothing of before, nor what other oracles wrote" ann '^ROW' '186|How much did we|Homekeeper|kWh made|PANE'
check "that they are writing is told" way '^SEEN is writing'
check "a press in the first moment sends nothing" deaf.sent '^SENT 0$'; check "no key sends it" keys.sent '^SENT 0$'; check "the press does, with the name before it" pressed.sent 'SENT 0001 \[guest: Ann\]'
check "  it says so while it is on its way" going.tree 'On its way to Solis' && check "  and in the chat it is Ann's" sent.tree '"Ann"' && check "  the friend hears that it was sent" ann '^ROW guest: Mind the clouds'
check "Edit: the words stand in the person's own field" way '^GOES chat Say it in Thai' && check "  and the suggestion is gone" edit.tree 'Ann is in this chat' 'Ann suggests' && check "  the friend is told" ann '^FATE Say it in Thai: no$'
check "Not: it is gone" not.tree 'Ann is in this chat' 'Ann suggests'
check "a long one has to be read first" long.tree 'Read all of it' 'Send to Solis'; is "  a press that was meant for that sends nothing" "$(/usr/bin/grep -c 'SENT 0001 \[guest' "$out/unread.sent")" 1; check "  read, it can be sent" long2.tree 'Send to Solis' && check "  and goes whole" ann '^ROW guest: line 1 .*the end of it'
check "a pause says so, and since when" pause.tree 'Ann sees nothing new, Paused since' ; check "  the field is one's own again" pause.tree 'To Weekly solar report|Message Solis' 'Ann sees it, too'; check "  a line in the chat, where their eyes end" pause.tree 'Ann does not see what follows'
check "  what was said meanwhile stays at home" ann '^ROW host: We are back' 'PAUSED'
is "an hour without a press is asked about in one sentence" "$(/usr/bin/grep -c 'Ann can then have Solis do anything it can do on your computers' "$out/hour.tree")" 1; check "  then it stands in the strip" free.tree 'may send until' && check "  the friend's words go by themselves" ann '^ROW guest: Straight in' && check "  and it can be ended" enough.tree 'Ann is in this chat' 'may send until'
check "away, and since when" away.tree 'Ann is away since [0-9:]+'
check "Stop: how much they saw, and that it cannot be taken back" over.tree 'Ann saw 1?[0-9] messages, and that cannot be taken back' && check "  the friend hears it" ann '^OVER stopped' 'AFTER THE END'; check "  put away, nothing of it is left" clear.tree 'To Weekly solar report|Message Solis' 'Ann (sees|saw)|Shared with'
check "two with one link: it says so" two.tree 'The number tells which one is Ann'; check "taken back, the strip is gone" two2.tree 'Message River|To ' 'Ann is at the door|No longer shared'; check "  and the link opens nothing" two_a '^OVER used' && check "  for nobody" two_b '^OVER used'
check "from the next words on, only to look at: the card says both" next.tree 'Nothing that was said before' && check "  " next.tree 'reads along, and that is all'
check "while its card is not open the strip stands on the page, and says whose chat it is" page.tree 'Your chat with River' && check "  with a sign at the tile" page.tree 'Button "River, .*(Shared with a friend|A friend waits)'; check "the figures are typed there, too" page2.tree 'Ann is in your chat with River'
check "  the friend has nothing of before" page_f.first '^HEAD River of Kim' '^ROW'; check "  and may not write" page_f '^FATE May I[?]: no$' ; check "  a press on the strip opens the chat, and the next words come" page_f '^ROW host: How high is it now'
check "made small, the strip is on the page again" small.tree 'Ann is in your chat with River'
check "a suggestion for a chat that is not open calls from the page" apart.tree 'Ann suggests something for Pigment' && check "  Read it leads there" read.tree 'Send to Pigment'
check "sent when the friend has gone already, it does not wait on" gone.tree 'Ann is away' 'On its way|Ann suggests'; check "  and they find it when they are back" quits_f '^ROW guest: Number 3'; check "the app is closed: the friend hears of it at once" quits_f '^OVER stopped'
check "this Mac does not reach the server: it says so" cut.tree 'This Mac does not reach the server' && check "  and it mends itself" cut2.tree 'Ann is in this chat|Ann is away' 'does not reach'
check "another session at that place: it is over, and says why" moved.tree 'This chat began anew' && check "  the friend hears it, too" moved_f '^OVER moved'
check "while Claude Code asks something the friend's words wait" asks.tree 'It is asking you something. Answer that first' ; check "  and nothing went in" asks '^SENT 0$'
check "an oracle at work, shared from the next words on: the strip says that it has not begun" begins.tree 'Sees nothing until [^ ]+ is done' && check "  and so does the empty field" begins.tree 'Ann does not see it yet' 'Ann sees it, too'
check "straight from one device to the other" direct.tree 'direct' 'through a server'; check "  what they say comes that way, too" direct '^SEEN Ann suggests' && check "  and Stop ends it" other '^VISIT over'
check "in Thai: the card" th-card.tree 'คำของแอนรอคุณกดก่อนถึง Solis' && check "  the link as a picture" th-code.tree 'ให้แอนส่องด้วยกล้อง' && check "  the system's sheet gets the same words" thai '^OFFERED Kim ชวนคุณเข้าแชทกับ Solis'
check "  inside" th-here.tree 'แอนอยู่ในแชทนี้' && check "  the field" th-here.tree 'ถึง Solis · แอนเห็นด้วย' && check "  a suggestion" th-says.tree 'ส่งให้ Solis' && check "  the end" th-over.tree 'สิ่งที่เห็นแล้วเอาคืนไม่ได้'
echo "$all checks, $n failed; pictures in $shots, logs in $out"; chmod -R a+rX "$out"; exit "$n"
