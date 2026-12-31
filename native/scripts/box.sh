#!/bin/bash
# box.sh: words that wait in the box of an oracle (Sources/OracleCore/Reach/Box.swift, OracleDesk/Box.swift), on made-up computers. EXE=…/OracleDesk scripts/box.sh
set -u; cd "$(dirname "$0")/.."; exe="${EXE:-$PWD/.build/debug/OracleDesk}"; out="$(mktemp -d)"; failed=0
check() { local w="$1" f="$2" p="$3" no="${4:-}"; if /usr/bin/grep -qE -- "$p" "$out/$f" 2>/dev/null && { [ -z "$no" ] || ! /usr/bin/grep -qE -- "$no" "$out/$f"; }; then echo "ok    $w"; else echo "FAIL  $w   ($f)"; failed=$((failed + 1)); fi; }
printf '#!/bin/bash\nif [ "$1 $2" = "api graphql" ]; then echo '"'"'{"data":{"search":{"pageInfo":{"hasNextPage":false,"endCursor":null},"nodes":[]}}}'"'"'; else echo no >&2; exit 1; fi\n' > "$out/gh"; chmod +x "$out/gh"
go() { mkdir -p "$out/$1.data"; OC_NEXT_DATA="$out/$1.data" "$exe" --lang en --look dark --size 1024x900 --limit 60 ${3:-} ${4:-} --do "settled;level=sessions;$2" > "$out/$1" 2>&1; }
keep() { echo "type=$1;wait=.3;carry=982,842,982,842;wait=.4;press=Keep it for later;wait=.5"; }
go hand "watch=River;wait=1;$(keep 'First thought');byitself=off;$(keep 'Second thought');$(keep 'Third thought');box;tasks;press=3 messages kept;wait=.4;press=Throw away: Third thought;wait=.4;press=Change: Second thought;wait=.4;tree=$out/hand.tree;box;$(keep '');press=Send as one;wait=3;box;tree=$out/sent.tree" &
go auto "watch=River;wait=1;$(keep 'When you are free');byitself=off;$(keep 'And this');byitself=on;wait=5;box;tree=$out/auto.tree;watch=Solis;wait=1;$(keep 'Not while it works');wait=4;box" --clerk "$out/gh" &
wait
check "held, the send button keeps what is written, and the field is free" hand '^BOX First thought \| Second thought \| Third thought$'
check "  it is no task" hand '^BOX First' 'NOTE.*First thought|TASK.*First thought'
check "one is thrown away, one goes back into the field" hand '^BOX First thought$' && check "  and it was there: it goes with the others later" sent.tree 'Second thought'
check "all go as one message, and the box is empty" hand '^BOX $' && check "  in the order in which they were written" sent.tree 'First thought'
check "with the switch they go by themselves when it is free" auto '^BOX $' && check "  both in one message" auto.tree 'When you are free'
check "on from the first one, and nobody at work is disturbed" auto '^BOX Not while it works auto$'
[ $failed = 0 ] && echo "all of it" || echo "$failed failed, $out"; exit $failed
