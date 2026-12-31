#!/bin/bash
# The first start on a Mac that has nothing yet: what Oracle Desk says without herdr, and with a herdr in which nobody is. The real scripts, each in an empty home of its own.
# After a release build:   scripts/missing.sh          EXE= another binary, PICS= a folder for pictures. Six runs at the same time, about 15 seconds
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-release/release/OracleDesk}"; out="$(mktemp -d)"; n=0; bad=0
for f in /opt/homebrew/bin/herdr /usr/local/bin/herdr; do [ ! -e "$f" ] || { echo "$f is there: every home on this Mac has a herdr, so this cannot be tried here" >&2; exit 2; }; done
# a herdr that was put there and never started
stub() { mkdir -p "$1/.local/bin"; printf '#!/bin/sh\nexit 0\n' > "$1/.local/bin/herdr.new"; chmod +x "$1/.local/bin/herdr.new"; mv "$1/.local/bin/herdr.new" "$1/.local/bin/herdr"; }
go() { local name="$1" lang="$2" look="$3" size="$4" steps="$5"; mkdir -p "$out/$name.home"
  (env -i HOME="$out/$name.home" CFFIXED_USER_HOME="$out/$name.home" PATH=/usr/bin:/bin:/usr/sbin:/sbin TMPDIR="${TMPDIR:-/tmp}" OC_NEXT_DATA="$out/$name.data" perl -e 'alarm 60; exec @ARGV' "$exe" --live --lang "$lang" --look "$look" --size "$size" --do "settled;missing;tree=$out/$name.tree;${PICS:+shot=$PICS/$name.png;}$steps;wait=.1" > "$out/$name" 2>&1) & }
check() { n=$((n + 1)); if grep -qE -- "$3" "$out/$2" && { [ -z "${4:-}" ] || ! grep -qE -- "$4" "$out/$2"; }; then echo "ok   $1"; else echo "NOT  $1"; grep -E 'MISSING|PLAY|STAGE' "$out/$2" | head -5; bad=$((bad + 1)); fi; }
stub "$out/nobody.home"; stub "$out/nobody-th.home"
go none en light 760x820 "play"
go none-th th dark 760x820 "wait=.1"
go nobody en dark 1194x834 "wait=.1"
go nobody-th th light 760x820 "wait=.1"
go later en dark 760x820 "wait=12;missing"
(OC_NEXT_DATA="$out/demo.data" perl -e 'alarm 60; exec @ARGV' "$exe" --lang en --size 760x820 --do "settled;missing;tree=$out/demo.tree;wait=.1" > "$out/demo" 2>&1) &
# herdr comes while the page is open (after its first look has failed)
for _ in $(seq 100); do grep -q '^MISSING herdr' "$out/later" 2>/dev/null && break; sleep .2; done; stub "$out/later.home"
wait
check "without herdr it knows what is missing" none '^MISSING herdr$'
check "and says so in one sentence" none.tree 'This Mac has no herdr yet' 'asking|does not answer|Collapse'
check "with the line that brings it" none.tree 'https://herdr.dev/install.sh'
check "also in Thai" none-th.tree 'Mac เครื่องนี้ยังไม่มี herdr' 'กำลังถาม|not installed'
check "a herdr with nobody in it is another case" nobody '^MISSING nobody$'
check "with the way to the first one" nobody.tree 'No agent is open in herdr yet' 'install.sh'
check "also in Thai" nobody-th.tree 'ยังไม่มี AI เปิดอยู่ใน herdr'
check "herdr is found by itself once it is there" later '^MISSING nobody$'
check "where somebody is, nothing of it stands there" demo '^MISSING nothing$' && check "not on the page either" demo.tree 'New session' 'made-up agents first'
check "the made-up computers are one press away" none.tree 'Play with made-up agents first'
check "and the press opens them" none '^PLAY [0-9]+$'
pid="$(sed -n 's/^PLAY \([0-9][0-9]*\)$/\1/p' "$out/none")"; n=$((n + 1))
if [ -n "$pid" ] && ps -p "$pid" -o command= | grep -q -- '--demo'; then echo "ok   in a window of their own that stays"; kill "$pid"; else echo "NOT  in a window of their own that stays"; bad=$((bad + 1)); fi
echo "$n checks, $bad failed"; [ "$bad" = 0 ]
