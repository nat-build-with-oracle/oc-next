#!/bin/bash
# recall.sh: what one who sleeps has said about something, without waking it (Sources/OracleCore/Reach/Recalling.swift, OracleDesk/Recalled.swift): the real Oracle Desk and its real script, on conversations
# written for this, in a home of their own. herdr is a stand-in that writes down what it is asked. No oracle and no conversation of yours is read.
#   EXE=…/OracleDesk scripts/recall.sh      about 20 seconds; ends with the number of failures. KEEP=1 leaves its home
set -u; cd "$(dirname "$0")/.."; exe="${EXE:-$PWD/.build-release/release/OracleDesk}"; case "$exe" in /*) ;; *) exe="$PWD/$exe";; esac; out="$(mktemp -d /tmp/oc-recall.XXXXXX)" || exit 2; n=0
check() { if /usr/bin/grep -qE -- "$3" "$out/$2" 2>/dev/null && { [ -z "${4:-}" ] || ! /usr/bin/grep -qE -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1   ($2)"; /usr/bin/grep -E '^(RECALL|FOUND|STAGE)' "$out/$2" 2>/dev/null | cut -c1-200 | head -6; n=$((n + 1)); fi; }
home="$out/home"; data="$out/data"; mkdir -p "$home/.local/bin" "$data"
printf '#!/bin/bash\necho "$*" >> %s/herdr\nexit 0\n' "$out" > "$home/.local/bin/herdr"; chmod +x "$home/.local/bin/herdr"
python3 -I - "$home" "$data" <<'P'
import json, os, sys, time
home, data = sys.argv[1:]; S = '11111111-2222-4333-8444-%012d'; now = time.time(); k = [0]
def line(role, text, ago, **more):
    k[0] += 1; c = text if role == 'user' or isinstance(text, list) else [dict(type='text', text=text)]
    return json.dumps(dict(type=role, uuid='u%d' % k[0], timestamp=time.strftime('%Y-%m-%dT%H:%M:%S.000Z', time.gmtime(now - ago)), message=dict(role=role, model='claude-opus-5-6', content=c), **more), ensure_ascii=False, separators=(',', ':'))
def talk(who, i, lines):
    d = f'{home}/.claude/projects/-Users-demo-Code-github-com-demo-co-{who}-oracle'; os.makedirs(d, exist_ok=True); open(f'{d}/{S % i}.jsonl', 'w', encoding='utf-8').write('\n'.join(lines) + '\n')
long = 'เริ่มจากเสา ' * 300 + 'แล้วตั้งความสูงของเสากล้องไว้ที่ 4 เมตร เพื่อให้พ้นน้ำหลาก ' + 'จากนั้นเก็บสาย ' * 300
talk('river', 1, [
    line('user', 'ตั้งกล้องริมน้ำให้หน่อย', 9000), line('assistant', 'กล้องริมน้ำส่งภาพทุก 5 นาที เก็บไว้ 90 วัน', 8900),
    line('assistant', [dict(type='tool_use', id='t1', name='Bash', input=dict(command='echo กล้อง ภาพ นาที'))], 8800), line('user', [dict(type='tool_result', tool_use_id='t1', content='กล้อง ภาพ นาที จากเครื่องมือ')], 8790),
    line('assistant', 'กล้อง ภาพ นาที จากผู้ช่วยย่อย', 8700, isSidechain=True), line('user', 'Another Claude session sent a message:\n<teammate-message teammate_id="x">กล้อง ภาพ นาที จากเอเจนต์อื่น</teammate-message>', 8600),
    line('assistant', long, 8500), line('assistant', 'We did it in a day, and it did not rain', 8400), line('assistant', 'The Face ID is asked for once, at the Mac', 8300), line('user', 'ขอบคุณครับ', 8200)] + [line(('user', 'assistant')[i % 2], 'อากาศวันนี้ดี %d' % i, 8000 - i) for i in range(600)])
talk('river', 2, [line('assistant', 'เลนส์เดิมแตก เปลี่ยนเป็นขนาด 35 มม. แล้ว', 900000)] + [line('assistant', 'อากาศวันก่อนก็ดี %d ' % i + 'ฝนไม่ตก ' * 200, 890000 - i) for i in range(20000)]); talk('tide', 3, [line('assistant', 'กล้องของ Tide ส่งภาพทุก 1 นาที', 100)])
cwd = '/Users/demo/Code/github.com/demo-co/river-oracle'
json.dump({S % 1: dict(account=dict(target=''), user='demo', host='attic', session=S % 1, cwd=cwd, folder=cwd, hsession='fern', space='w1', label='river', number=1, name='river', flags=[], title='The river camera', at=now * 1000 - 5e6, size=9, changed=now, beside=[])}, open(data + '/sleeping.json', 'w'))
json.dump(dict(accounts=[], purrbots=[], asksHerdr=False), open(data + '/places.json', 'w'))
P
sums() { (cd "$home" && find .claude -type f -exec shasum {} + | sort); }; sums > "$out/before"
run() { local name="$1" steps="$2"; mkdir -p "$out/$name.data"; cp "$data"/*.json "$out/$name.data/"; env -i HOME="$home" CFFIXED_USER_HOME="$home" SHELL=/bin/bash LANG=en_US.UTF-8 TMPDIR="${TMPDIR:-/tmp}" PATH="$home/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin" OC_NEXT_DATA="$out/$name.data" perl -e 'alarm 60; exec @ARGV' "$exe" --live --lang en --look dark --size 1000x900 --limit 50 --do "settled;wait=.5;$steps;wait=.1" > "$out/$name" 2>&1; }
run asks "recall=River/กล้องส่งภาพทุกกี่นาที;tree=$out/asks.tree;press=Back to the chat;wait=.3;tree=$out/chat.tree;naps" & run long "recall=River/ความสูงของเสา;tree=$out/long.tree;press=Read all of it;wait=.4;tree=$out/open.tree" &
run lens "recall=River/เลนส์ขนาดเท่าไหร่" & run id "recall=River/face id" & run none "recall=River/who won the football match;tree=$out/none.tree" & run odd "recall=River/'\$(touch $out/hurt)' \`touch $out/hurt\` กล้อง" & wait
sums > "$out/after"
check "it finds what was said about it, the best first" asks '^RECALL [1-9][0-9]* of 2 .* it: กล้องริมน้ำส่งภาพทุก 5 นาที' && check "  what the person said counts, too" asks '^FOUND you here ตั้งกล้องริมน้ำ'
check "  not what a tool, a helper or another agent wrote" asks '^FOUND' 'จากเครื่องมือ|จากผู้ช่วยย่อย|จากเอเจนต์อื่น' && check "  and nothing of another oracle" asks '^FOUND' 'Tide ส่งภาพ'
check "it stands in the place of the chat, and says that nobody woke" asks.tree 'nobody woke, no tokens' && check "  the way back leads to the chat, and the words still stand in the field" chat.tree 'Button "Search, let it sleep"' 'nobody woke'
check "of a long answer the part that fits" long '^FOUND it here ….*ความสูงของเสากล้องไว้ที่ 4 เมตร.*…$' && check "  and all of it on a press" open.tree 'Button "Less"'
check "an earlier conversation counts" lens '^FOUND it earlier เลนส์เดิมแตก เปลี่ยนเป็นขนาด 35'
check "a short English word is no part of another one" id '^FOUND it here The Face ID' 'We did it'
check "nothing was said about it: it says so" none.tree 'Nothing was said about that'
check "what looks like a command is only words" odd '^RECALL'; [ ! -e "$out/hurt" ] && echo "ok      and nothing of it was done" || { echo "FAIL    and nothing of it was done"; n=$((n + 1)); }
check "it sleeps on" asks '^NAPS River@[^|]*[|] awake 0' 'waking'
! /usr/bin/grep -qE 'agent start|pane run|workspace create' "$out/herdr" 2>/dev/null && echo "ok      nobody was started" || { echo "FAIL    nobody was started"; n=$((n + 1)); }
cmp -s "$out/before" "$out/after" && echo "ok      and its conversations are as they were" || { echo "FAIL    and its conversations are as they were"; n=$((n + 1)); }
if [ "$n" = 0 ] && [ -z "${KEEP:-}" ]; then rm -r "$out"; echo "all of it"; else echo "$n failed, kept: $out"; fi; exit $n
