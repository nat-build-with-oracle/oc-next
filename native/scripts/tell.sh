#!/bin/bash
# Proves `desk tell`: words for an oracle out of a script, every answer it can give, and the exit code of each (Desk.hand in OracleDesk/Control.swift, Tell.swift).
# First the real Oracle Desk on made-up computers; then with the real herdr and the real Claude Code in a home of their own (scripts/real/tell.ts), where somebody has begun to write in the terminal.
# No account; none of your oracles is touched, and nothing leaves this computer.
#   swift build --scratch-path .build-one --product OracleDesk && scripts/tell.sh      about a minute and a half, ends with the number of failures. ONLY=made or ONLY=real, KEEP=1 leaves its folder
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-one/debug/OracleDesk}"; case "$exe" in /*) ;; *) exe="$PWD/$exe";; esac
out="$(mktemp -d /tmp/oc-tell.XXXXXX)" || exit 2; n=0; apps=
ok() { if eval "$2"; then echo "ok    $1"; else echo "FAIL  $1"; [ -z "${3:-}" ] || sed 's/^/      /' "$out/$3" | cut -c1-400; n=$((n + 1)); fi; }
# an app on made-up computers that takes its steps out of a file: begin NAME [arguments]
begin() { app="$1"; shift; : > "$out/$app.do"; OC_NEXT_DESK_SOCK="$out/$app.sock" "$exe" --lang en --size 900x760 --limit 150 "$@" --do "settled;note=READY;follow=$out/$app.do" > "$out/$app.txt" 2>&1 & apps="$apps $!"
  for _ in $(seq 300); do grep -q "NOTE READY" "$out/$app.txt" && [ -S "$out/$app.sock" ] && break; sleep 0.1; done; }
# one step, and until it is through
step() { marks=$((${marks:-0} + 1)); printf '%s\nnote=DONE%s.\n' "$1" "$marks" >> "$out/$app.do"; for _ in $(seq 300); do grep -q "NOTE DONE$marks\." "$out/$app.txt" && break; sleep 0.1; done; }
# tell FILE WHO WORDS…: what it says, and its exit code in the last line
tell() { local to="$out/$1"; shift; OC_NEXT_DESK_SOCK="$out/$app.sock" "$exe" tell tell "$@" > "$to" 2>&1; echo "rc=$?" >> "$to"; }
# is NAME DID CODE [what its JSON has to be, for jq]
is() { [ "$(tail -n 1 "$out/$1")" = "rc=$3" ] && sed '$d' "$out/$1" | jq -e --arg did "$2" '.did == $did and (.say | length > 0) and has("session") and has("who") and ('"${4:-true}"')' > /dev/null 2>&1; }
nothing() { step sent; [ "$(grep -c "$1" "$out/$app.txt")" = 0 ]; }

if [ "${ONLY:-made}" = made ]; then
  begin made
  tell told petkeeper@studio "first" --now --json   # (at work, and now: as Claude Code takes what is typed meanwhile)
  ok "at work, with --now: told, 0" 'is told told 0 ".who == \"petkeeper@studio/home\" and .session == \"00000000-0000-4000-8000-000000000008\""' told
  OC_NEXT_DESK_SOCK="$out/made.sock" "$exe" tell list > "$out/list"
  tell free night-nobody "x" --json; ok "nobody of that name: 6" 'is free nobody 6 ".who == null and .session == null"' free
  tell river solis@studio "To one who is free" --json; ok "free: told, 0, with the conversation in which the answer will be" 'is river told 0 ".session == \"00000000-0000-4000-8000-000000000001\""' river
  step sent; ok "  it arrived, marked as the words of whoever ran the command" 'grep -q "SENT 0001 \[studio: an agent, desk\] To one who is free" "$out/made.txt"' made.txt
  tell words solis@attic "Not while it works"; ok "at work: 3, and in words without --json" '[ "$(tail -n 1 "$out/words")" = rc=3 ] && head -n 1 "$out/words" | grep -q "^solis@attic/river is at work: with --now"' words
  tell works solis@attic "Not while it works" --json; ok "  the same as JSON" 'is works works 3 ".who == \"solis@attic/river\""' works; ok "  nothing was sent" 'nothing "Not while it works"' made.txt
  tell asks homekeeper@garden "Not as an answer" --now --wake --json; ok "asks the person something: 4, whatever is said" 'is asks asks 4 ".who == \"homekeeper@garden/studio\""' asks; ok "  nothing was sent" 'nothing "Not as an answer"' made.txt
  tell many solis "x" --json; ok "more than one: 7, and all of them" 'is many several 7 ".session == null and (.these | length) >= 3 and (.these[0] | test(\"^solis@\"))"' many
  tell lost solis@barn "x" --json; ok "on a computer that does not answer: 1, and not nobody" 'is lost failed 1 ".say | test(\"barn does not answer\")"' lost
  for bad in "solis" "solis@studio --wkae x" "solis@studio --json"; do tell bad $bad; ok "not understood: $bad: 2" '[ "$(tail -n 1 "$out/bad")" = rc=2 ]' bad; done
  tell dash river@studio --json -- --now; ok "words that look like a switch, behind --" 'is dash told 0' dash; step sent; ok "  arrive" 'grep -q "desk\] --now" "$out/made.txt"' made.txt
  step "doze=Tide/studio"; tell asleep tide@studio "Not in its sleep" --json; ok "asleep: 5" 'is asleep asleep 5 ".who == \"tide@studio/home\""' asleep; ok "  nothing was sent" 'nothing "Not in its sleep"' made.txt
  tell woken tide@studio "Good morning" --wake --json; ok "  with --wake: woken, 0, in the same conversation" 'is woken woken 0 ".session == \"$(sed "\$d" "$out/asleep" | jq -r .session)\""' woken
  step sent; ok "  and it has the words" 'grep -q "desk\] Good morning" "$out/made.txt"' made.txt
  step "breaks=after"; tell unknown river@attic "Perhaps" --json; step "breaks="; ok "the line breaks while they go: 8, for they may be there" 'is unknown unknown 8 ".who == \"river@attic/river\""' unknown
  { printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}' '{"jsonrpc":"2.0","id":2,"method":"tools/list"}' '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"desk_tell","arguments":{"who":"homekeeper@garden","words":"By a tool","now":true}}}' \
    '{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"desk_tell","arguments":{"who":"river@attic","words":"By a tool","now":true}}}'; } | OC_NEXT_DESK_SOCK="$out/made.sock" "$exe" mcp > "$out/mcp"
  ok "the same as a tool" 'jq -se "any(.[]; .id == 2 and any(.result.tools[]; .name == \"desk_tell\" and .inputSchema.required == [\"who\", \"words\"] and .inputSchema.properties.wake.type == \"boolean\"))" "$out/mcp" > /dev/null'
  ok "  one that asks: a mistake, with the same JSON" 'jq -se "any(.[]; .id == 3 and .result.isError and (.result.content[0].text | fromjson | .did == \"asks\"))" "$out/mcp" > /dev/null' mcp
  ok "  told: none" 'jq -se "any(.[]; .id == 4 and (.result.isError | not) and (.result.content[0].text | fromjson | .did == \"told\"))" "$out/mcp" > /dev/null' mcp
  echo quit >> "$out/made.do"; begin off -aiCommands "<false/>"
  tell off solis@studio "x" --json; ok "switched off in the settings: 9" 'is off off 9' off; echo quit >> "$out/off.do"
  app=gone; tell closed solis@studio "x" --json; ok "Oracle Desk is not open: 10" 'is closed closed 10' closed
  tell closed2 solis@studio "x"; ok "  in words" 'head -n 1 "$out/closed2" | grep -q "^Oracle Desk is not open"' closed2
  "$exe" tell help > "$out/help"; ok "it stands in the help" 'grep -q "desk tell WHO \"WORDS\"" "$out/help"'
fi
if [ "${ONLY:-real}" = real ]; then
  for x in bun herdr claude python3; do command -v $x > /dev/null || { echo "$x is not there" >&2; exit 2; }; done
  mkdir "$out/real"; EXE="$exe" CLAUDE="$(command -v claude)" bun scripts/real/tell.ts "$out/real"; n=$((n + $?))
fi
for p in $apps; do kill "$p" 2> /dev/null; done; wait 2> /dev/null
echo "$n failed"
if [ "$n" = 0 ] && [ -z "${KEEP:-}" ]; then rm -r "$out"; else echo "kept: $out"; fi
exit "$n"
