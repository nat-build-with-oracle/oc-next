#!/bin/bash
# The sleep bucket of Oracle Desk (Sources/OracleDesk/Bucket.swift), on made-up computers and without a mouse: who is in it, what each said last, who is taken out, and that only those sleep
# who are left in it. After a release build:   scripts/bucket.sh        EXE= another binary. Five runs at the same time, about 20 seconds; ends with the number of failures
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-release/release/OracleDesk}"; out="$(mktemp -d)"; n=0; bad=0
go() { local name="$1" steps="$2"; shift 2; (env "$@" OC_NEXT_DATA="$out/$name.data" perl -e 'alarm 70; exec @ARGV' "$exe" --lang en --look dark --size 1180x860 --limit 60 --do "settled;$steps;wait=.1" > "$out/$name" 2>&1) & }
check() { n=$((n + 1)); if grep -qE -- "$3" "$out/$2" 2> /dev/null && { [ -z "${4:-}" ] || ! grep -qE -- "$4" "$out/$2"; }; then echo "ok   $1"; else echo "NOT  $1"; grep -E 'BUCKET|NAPS|SMART|STAGE|NOT FOUND' "$out/$2" 2> /dev/null | head -4 | cut -c1-240; bad=$((bad + 1)); fi; }
W=OC_NEXT_BUCKET=1
go in "bucket;wait=.6;tree=$out/in.tree" $W
go out "bucket;wait=.6;press=Atlas,;wait=.4;tree=$out/out.tree;press=Atlas,;wait=.4;tree=$out/back.tree" $W
go list "bucket;wait=.6;press=As a list of names;wait=.5;tree=$out/list.tree;press=See what each said last;wait=.5;tree=$out/again.tree;key=esc;wait=.4;tree=$out/esc.tree" $W
go night "naps;bucket;wait=.6;press=Atlas,;wait=.3;press=Let 24 sleep;wait=14;naps" $W
go chat "bucket;wait=.6;press=Open the chat of Kettle;wait=1.2;tree=$out/chat.tree" $W
wait
check "whoever may well sleep is in it, and each has said something" in '^BUCKET Kettle, Atlas, .* \| heard 25 of 25 '
check "what the person asked last stands there" in.tree 'You: Draw a map of the forest path'
check "  and what came back" in.tree 'Done, with three ways'
# (a card's words are cut in the tree, and the mark is the last of them)
check "  a question that nobody has answered is marked" in '[|] asks ([A-Z][a-z]+, )*Ember'
check "the button says how many" in.tree 'Button "Let 25 sleep"' && check "  and how much memory comes back" in.tree '[0-9.]+ GB of memory back'
check "one that is taken out stays awake, and says so" out.tree 'stays awake' && check "  the button counts one less" out.tree 'Button "Let 24 sleep"'
check "pressed again it is in it again" back.tree 'Button "Let 25 sleep"' 'stays awake'
check "the same as a list of names, with its ticks" list.tree 'Who shall sleep\?' 'You: Draw a map'
check "  and back" again.tree 'You: Draw a map of the forest path'
check "Esc closes it, and nobody sleeps" esc.tree 'may well sleep' 'You: Draw a map'
check "after the press only those sleep who were left in it" night '^NAPS .*Kettle@.*\| awake 14( |$)' 
check "  the one that was taken out is not among them" night '\| awake 38'
check "its chat is one press away" chat.tree 'Kettle' 'You: Draw a map of the forest path'
echo "$n checks, $bad failed"; exit $bad
