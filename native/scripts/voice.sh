#!/bin/bash
# The voice orb in Oracle Desk: a page of its own, silent until a press, and at rest when nobody talks. On made-up computers with a made-up voice: no microphone is opened. After a release build:   scripts/voice.sh
# EXE= another binary. Seven runs at the same time, about 25 seconds
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-release/release/OracleDesk}"; out="$(mktemp -d)"; n=0; bad=0
go() { local name="$1" steps="$2"; shift 2; (L=en; for x; do case "$x" in L=*) L="${x#L=}";; esac; done; env "$@" OC_NEXT_DATA="$out/$name.data" perl -e 'alarm 60; exec @ARGV' "$exe" --lang "$L" --look dark --size 1000x900 --do "settled;$steps;wait=.1" > "$out/$name" 2>&1) & }
check() { n=$((n + 1)); if grep -qE -- "$3" "$out/$2" && { [ -z "${4:-}" ] || ! grep -qE -- "$4" "$out/$2"; }; then echo "ok   $1"; else echo "NOT  $1"; grep -E 'ORB|STAGE|FOUND' "$out/$2" | head -5; bad=$((bad + 1)); fi; }
go page "level=voice;wait=.5;lit;orb;tree=$out/page.tree;press=Listen;wait=.5;orb;tree=$out/on.tree;press=Stop;wait=.3;orb" OC_NEXT_MOTION=1
go rest "level=voice;wait=.5;orb=on;wait=1;orb;orb=off;wait=13;note=later;orb" OC_NEXT_MOTION=1
go left "level=voice;wait=.3;orb=on;wait=.3;level=computers;wait=.5;orb;level=voice;wait=.3;orb=on;wait=.2;looked=off;wait=.3;note=hidden;orb" OC_NEXT_MOTION=1
go kept "bar.on=voice;wait=.2;level=voice;wait=.2;lit;docked=voice;away=voice;wait=.2;packs" OC_NEXT_MOTION=1
Q=OC_NEXT_ORB_QUIET=3
go hush "level=voice;wait=.3;orb=silent;orb=on;wait=1;orb;wait=5;note=later;orb;tree=$out/hush.tree;orb=speaks;press=Listen;wait=5;note=again;orb" OC_NEXT_MOTION=1 $Q
go thai "level=voice;wait=.3;orb=silent;orb=on;wait=5;tree=$out/thai.tree" OC_NEXT_MOTION=1 $Q L=th
go slow "level=voice;wait=.3;orb=silent;orb=on;wait=2;orb;wait=6;note=quiet;orb;orb=speaks;wait=1;note=sound;orb" OC_NEXT_MOTION=1
wait
check "the orb has a page of its own, and listens to nobody yet" page '^ORB off' && check "  it says so, and that nothing is recorded or sent" page.tree 'Nothing is recorded or sent'
check "a press, and it listens and moves" page '^ORB listens [1-9][0-9]* pictures' && check "  the button now stops it" on.tree 'Button "Stop"'
check "left alone it comes to rest, and draws no picture more" rest '^ORB off 0 pictures' 'ORB Error|ORB listens 0'
check "whoever leaves the page takes the microphone away" left '^ORB off' 'ORB listens' && check "  and so does a window that nobody sees" left '^NOTE hidden'
check "it stands in the bar only when the person keeps it there" page '^LIT dots' && check "  kept, it is lit" kept '^LIT voice' && check "  it can stand in the Dock" kept '^DOCKED .*voice' && check "  and be put away" kept '^PACKS .*voice away'
after() { sed -n "/^NOTE $2/,\$p" "$out/$1" | grep -m1 '^ORB' > "$out/$1.$2"; }
after hush later; after hush again; after slow quiet; after slow sound
check "nobody speaks, and it closes the microphone by itself" hush '^ORB listens' && check "  after the time that was set" hush.later '^ORB hushed' && check "  it says why" hush.tree 'Stopped: nobody spoke for a minute' && check "  in Thai, too" thai.tree 'ปิดไมค์ให้แล้ว เพราะเงียบไปหนึ่งนาที'
check "a press, and it listens again, for as long as somebody speaks" hush.again '^ORB listens'
check "six seconds of silence, and it draws slowly" slow.quiet '^ORB listens ([89]|1[0-6]) pictures' && check "  the next sound brings it back" slow.sound '^ORB listens ([3-9][0-9]) pictures'
echo "$n checks, $bad failed"; [ "$bad" = 0 ]
