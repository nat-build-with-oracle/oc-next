#!/bin/bash
# split.sh: pieces of work with a worktree of their own (Sources/OracleCore/Reach/Splitter.swift), from the line one writes to the merge, on made-up computers and with a
# stand-in for gh: nothing reaches GitHub. EXE=…/OracleDesk scripts/split.sh
set -u; cd "$(dirname "$0")/.."; exe="${EXE:-$PWD/.build/debug/OracleDesk}"; one="${ONE:-$(dirname "$exe")/OracleOne}"; port="${PORT:-4799}"; out="$(mktemp -d)"; failed=0
check() { local w="$1" f="$2" p="$3" no="${4:-}"; if /usr/bin/grep -qE -- "$p" "$out/$f" 2>/dev/null && { [ -z "$no" ] || ! /usr/bin/grep -qE -- "$no" "$out/$f"; }; then echo "ok    $w"; else echo "FAIL  $w   ($f)"; failed=$((failed + 1)); fi; }
cat > "$out/gh" <<'G'
#!/usr/bin/env -S python3 -I
import fcntl, json, os, sys
here = os.path.dirname(os.path.abspath(__file__)); a = sys.argv[1:]; lock = open(here + '/lock', 'w'); fcntl.flock(lock, fcntl.LOCK_EX)
if a[:2] == ['api', 'graphql']: print(json.dumps(dict(data=dict(search=dict(pageInfo=dict(hasNextPage=False, endCursor=None), nodes=[]))))); sys.exit()
open(here + '/asked', 'a').write(json.dumps(a) + '\n')
f = here + '/state.json'; S = json.load(open(f)) if os.path.exists(f) else dict(next=81, prs={})
def val(k): return next((w[len(k) + 1:] for w in a if w.startswith(k + '=')), a[a.index(k) + 1] if k in a else None)
def end(w=''): json.dump(S, open(f, 'w')); print(w); sys.exit()
def flag(n): return open(here + '/' + n).read().strip() if os.path.exists(here + '/' + n) else ''
if a[:2] == ['repo', 'view']: end(json.dumps(dict(visibility='PUBLIC' if flag('public') else 'PRIVATE')))
if a[:2] == ['issue', 'create']: n = S['next']; S['next'] += 1; end(f'https://github.com/{val("--repo")}/issues/{n}')
if a[:2] == ['issue', 'comment']: end('https://github.com/x/y/issues/1#issuecomment-1')
if a[:2] == ['pr', 'list']:
    # a pull request is there as soon as the check says so ("prs"), and gets another head when it says "pushed"
    b = val('--head')
    if flag('prs') and b not in S['prs']: S['prs'][b] = dict(number=S['next'], state='OPEN'); S['next'] += 1
    p = S['prs'].get(b); w = flag('checks')
    end(json.dumps([dict(p, changedFiles=3, headRefOid='bbb' if flag('pushed') else 'aaa', statusCheckRollup=[dict(status='COMPLETED', conclusion=w)] if w else [])] if p else []))
if a[:2] == ['pr', 'merge']:
    for p in S['prs'].values():
        if str(p['number']) == a[2]: p['state'] = 'MERGED'
    end()
print('unknown command', file=sys.stderr); sys.exit(1)
G
chmod +x "$out/gh"
go() { local n="$1" l="${3:-60}"; mkdir -p "$out/$n"; cp "$out/gh" "$out/$n/gh"; OC_NEXT_DATA="$out/$n/data" "$exe" --lang en --look dark --size 1000x900 --limit "$l" --clerk "$out/$n/gh" --do "settled;level=tasks;$2" > "$out/$n.log" 2>&1; }
mkdir -p "$out"/{all,line,open,red,newer}/data
# the whole way: written, an issue, a worktree, a pull request, its folder put away, more, merged
( go all "split=Fix the gate at the shed;wait=.5;begun;wait=.3;splits;tree=$out/all1.tree;reviewed;wait=1.5;splits;tree=$out/all2.tree;press=More…;wait=.4;tree=$out/all3.tree;type=Also when it rains;key=return;note=more;wait=9;splits;wait=6;splits;press=Merge;wait=.4;press=Yes, merge;wait=4;splits;tree=$out/all4.tree" 90 ) &
# (what comes from GitHub comes behind what the app has done, however slow the computer is)
( sleep 9; echo 1 > "$out/all/prs"; for _ in $(seq 600); do /usr/bin/grep -q "^NOTE more" "$out/all.log" 2> /dev/null && break; sleep .1; done; sleep 7; echo 1 > "$out/all/pushed" ) &
# no more than three at a time, and one is begun anyway with a press
go line "split=One;split=Two;split=Three;split=Four;wait=6;splits;press=Start now;wait=5;splits" &
# where others can see it the person is asked first
echo 1 > "$out/open/public"; go open "split=Paint the fence;reviewed;wait=.6;splits;tree=$out/open1.tree;press=Open it;wait=.5;begun;wait=.3;splits" &
# (the words leave the field when the picture is on the Mac, so that takes a moment)
# From the held send button of a chat: it begins at once, also when three are at it, and the chat goes on. A picture goes to whoever is in the worktree, and not into the issue
sips -s format png -Z 300 ../docs/pictures/one.jpg --out "$out/shed.png" > /dev/null
go off "split=One;split=Two;split=Three;wait=4;watch=Solis;wait=1;bag=$out/shed.png;wait=.6;splitoff=Paint this shed;wait=2.5;goes;tree=$out/off1.tree;wait=5;splits;sent;press=Look;wait=.6;tree=$out/off2.tree" 90 &
# The field switched to a new worktree, as from the arc over it on an iPad: what is written there begins one, then the field speaks to the chat again. Who thinks better of it takes the cross
go aside "watch=Solis;wait=1;aside=Count the tiles;wait=.3;goes;tree=$out/aside1.tree;push;wait=1;goes;wait=5;splits;aside=Only a word;wait=.2;press=Not apart;wait=.3;goes;push;wait=2;splits;sent" 90 &
go bare "watch=Solis;wait=1;bag=$out/shed.png;wait=.6;splitoff;wait=1;splits;tree=$out/bare.tree" &
# From an iPad: it only writes the words down, and they go through the door to the Mac, which does the rest. Here Oracle One is the Mac, and Oracle Desk beside it stands in for the iPad (--far)
if [ -x "$one" ]; then
  mkdir -p "$out/mac"; cp "$out/gh" "$out/mac/gh"
  ( OC_NEXT_DATA="$out/mac/data" "$one" --lang en --size 1000x700 --limit 75 --door "$port" --clerk "$out/mac/gh" --do "until=listed;wait=60" > "$out/mac.log" 2>&1 ) &
  ( for _ in $(seq 150); do curl -s -o /dev/null "http://127.0.0.1:$port/one/hello" && break; sleep .1; done
    OC_NEXT_DATA="$out/pad.data" "$exe" --lang en --look dark --size 1000x900 --limit 55 --far "http://127.0.0.1:$port" --do "settled;split=One;split=Two;split=Three;wait=7;watch=Solis;wait=2;aside=Sweep the yard;wait=.3;goes;push;wait=1;goes;wait=9;splits;tree=$out/pad.tree" > "$out/pad.log" 2>&1 ) & pad=$!
fi
# nothing red is merged
echo 1 > "$out/red/prs"; echo FAILURE > "$out/red/checks"; go red "split=Mend the pump;reviewed;wait=.6;splits;tree=$out/red.tree" &
# new code that came after the page was looked at does not go along: the press is for what stood there
( echo 1 > "$out/newer/prs"; go newer "split=Oil the hinge;reviewed;wait=.6;splits;press=Merge;wait=1.5;press=Yes, merge;wait=1.5;splits;tree=$out/newer.tree" ) &
( for i in $(seq 300); do /usr/bin/grep -q 'PRESSED Merge' "$out/newer.log" 2>/dev/null && { echo 1 > "$out/newer/pushed"; break; }; sleep .05; done ) &
[ -z "${pad:-}" ] || { wait "$pad"; for p in $(pgrep -f -- "--door $port --clerk $out/mac/gh"); do kill "$p" 2> /dev/null; done; }
wait
[ "${1:-}" = show ] && { for n in all line open red newer; do echo "== $n"; /usr/bin/grep SPLIT "$out/$n.log"; done; }
sed -n 's/^SPLIT /SPLIT /p' "$out/all.log" > "$out/way"
check "a line becomes an issue, and somebody is at it in a worktree of its own" way '^SPLIT [a-z-]+/[a-z-]+#81 (working|review) round 1 .* out issue81-fix-the-gate-at'
check "  who hears what to do, and to stop then" all/asked '"issue", "create".*Fix the gate at the shed'
check "its pull request is seen, and its worktree put away" way '#81 review round 1 pr 82 away'
check "  the page says so" all2.tree 'Pull request #82 is there · its worktree is put away' && check "  and how many files" all2.tree '3 files changed'
check "asked for more it goes on in another folder" way '#81 (working|review) round 2 pr 82 .* issue81-2-fix-the'
check "  and the words stand in the issue" all/asked '"issue", "comment", "81".*Also when it rains'
check "merged with two presses" all/asked '"pr", "merge", "82".*--squash.*--match-head-commit", "bbb"' && check "  and it is through" way '#81 merged'
check "three at a time, the fourth waits" line.log '^SPLIT - queued' && [ "$(/usr/bin/grep -c 'issues\|"issue", "create"' "$out/line/asked")" = 4 ] && echo "ok    a press begins it anyway" || { echo "FAIL  a press begins it anyway"; failed=$((failed + 1)); }
check "from the send button of a chat it begins at once, also when three are at it" off.log '^SPLIT [a-z-]+/[a-z-]+#8[0-9] working .*paint-this-shed' && check "  the field is free again, and it says where that went" off1.tree 'begins it in a worktree of its own' && check "  nothing is left in it" off.log '^GOES chat empty'
check "  its oracle hears the words" off.log 'SENT [0-9]+ Paint this shed' && check "  Look goes to the page of the worktrees" off2.tree 'Paint this shed' && check "  the picture is not in the issue" off/asked 'Paint this shed' 'shed[.]png'
check "  a picture alone makes no issue, and says so" bare.tree 'Say first what shall be done' && check "  nothing was begun" bare.log '^SPLITS 0'
check "the field switched to a new worktree says so" aside1.tree 'TextArea "What to do in a new worktree"' && check "  its button, too" aside1.tree 'Button "Begin it in a worktree of its own"'
check "  what is written there begins one" aside.log '^SPLIT [a-z-]+/[a-z-]+#81 (making|working) .*count-the-tiles' && check "  and after that the field speaks to the chat again" aside.log '^GOES chat empty'
check "  who takes the cross writes to the chat" aside.log '^GOES chat Only a word' && check "  and begins nothing" aside.log '^SPLITS 1' '^SPLITS 2'
[ ! -x "$one" ] || { check "from an iPad: the Mac hears of it and begins at once, also when three are at it" pad.log '^SPLIT [a-z-]+/[a-z-]+#8[0-9] (making|working) .*sweep-the-yard' && check "  it was the Mac that opened the issue" mac/asked '"issue", "create".*Sweep the yard'; }
check "where others can see it the person is asked first" open1.tree 'Everybody can see this repository' && check "  and then it goes on" open.log '^SPLIT [a-z-]+/[a-z-]+#81 (making|working)'
check "code that came after the person looked is not merged with it" newer.tree "New code came after you looked" && check "  gh was not asked to" newer/asked 'pr", "list' '"pr", "merge"'
check "nothing red is merged" red.tree 'a check failed' && check "  nobody asked for it" red/asked 'pr", "list' '"pr", "merge"'
[ $failed = 0 ] && echo "all of it" || echo "$failed failed, $out"; exit $failed
