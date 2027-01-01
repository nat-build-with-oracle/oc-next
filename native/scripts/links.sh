#!/bin/bash
# Where a link in a chat ends: without the bracket round it, and without the Thai word right behind it. A few seconds, nothing is opened:   scripts/links.sh        EXE= another binary
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build/debug/OracleDesk}"; out="$(mktemp -d)"; n=0; bad=0; U=https://github.com/a/b
L=("($U/pull/40)" "ดู ($U/pull/40)ครับ" "$U/pull/40)ครับ" "$U/pull/40ครับ" "ดู [#40]($U/pull/40)ครับ" "($U/pull/40)." "**$U/pull/40**" "(ดู $U/issues/1#issuecomment-82)ค่ะ" "https://en.wikipedia.org/wiki/A_(b)" "(https://en.wikipedia.org/wiki/A_(b))ครับ" "https://th.wikipedia.org/wiki/แมว" "$U/pull/1 กับ ($U/pull/2)และ $U/pull/3" "www.example.com/a)นะ" "https://fr.wikipedia.org/wiki/Café" "https://de.wikipedia.org/wiki/München," "(https://th.wikipedia.org/wiki/แมว2ตัว)ครับ" "https://th.wikipedia.org/wiki/แมว_(สัตว์)")
W=("$U/pull/40" "$U/pull/40" "$U/pull/40" "$U/pull/40" "$U/pull/40" "$U/pull/40" "$U/pull/40" "$U/issues/1#issuecomment-82" "https://en.wikipedia.org/wiki/A_(b)" "https://en.wikipedia.org/wiki/A_(b)" "https://th.wikipedia.org/wiki/แมว" "$U/pull/1 | $U/pull/2 | $U/pull/3" "http://www.example.com/a" "https://fr.wikipedia.org/wiki/Café" "https://de.wikipedia.org/wiki/München" "https://th.wikipedia.org/wiki/แมว2ตัว" "https://th.wikipedia.org/wiki/แมว_(สัตว์)")
do=""; for l in "${L[@]}"; do do="$do;leads=$l"; done
OC_NEXT_DATA="$out/data" perl -e 'alarm 40; exec @ARGV' "$exe" --lang en --size 900x700 --limit 20 --do "wait=.3$do;wait=.1" > "$out/said" 2>&1
for i in "${!L[@]}"; do n=$((n + 1)); if grep -qxF -- "LEADS ${L[$i]} => ${W[$i]}" "$out/said"; then echo "ok   ${L[$i]}"; else echo "NOT  ${L[$i]}"; grep -F -- "LEADS ${L[$i]} =>" "$out/said"; bad=$((bad + 1)); fi; done
echo "$n checks, $bad failed"; [ "$bad" = 0 ]
