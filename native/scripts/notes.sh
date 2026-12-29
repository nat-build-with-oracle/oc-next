#!/bin/bash
# Proves what Oracle One of the Mac does for the notes (Reach/Clerk.swift): the open issues, a word to the reader, an issue that is closed again. On made-up computers, with a
# stand-in for gh that writes down what it was asked: nothing reaches GitHub, no real oracle hears of it, and all files are in a folder of their own.
#   swift build --scratch-path .build-one --product OracleOne && scripts/notes.sh
# Before a release also on the optimised build, EXE=.build-release/release/OracleOne: one fault showed itself only there.
# About three quarters of a minute (seconds stand for minutes: Clerk.Pace.check). Ends with the number of failures.
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-one/debug/OracleOne}"; port="${PORT:-4803}"; out="$(mktemp -d)"; data="$out/data"; url="http://127.0.0.1:$port"; n=0; mkdir "$data"
trap '{ kill "$(cat "$out/mac.pid")"; wait; } 2> /dev/null' EXIT
sum() { printf %s "$1" | shasum -a 256 | cut -d' ' -f1; }
hmac() { printf %s "$1" | openssl dgst -sha256 -hmac stage | sed 's/.* //'; }
mac() {
  OC_NEXT_DATA="$data" "$exe" --lang en --size 800x600 --limit 120 --clerk "$out/gh" --door "$port" --do "wait=110" > "$out/mac.txt" 2>&1 & echo $! > "$out/mac.pid"
  for _ in $(seq 80); do word="$(curl -s "$url/one/door?n=1" | jq -r .word 2> /dev/null)"; [ -n "$word" ] && return; sleep 0.1; done
}
end() { { kill "$(cat "$out/mac.pid")"; wait "$(cat "$out/mac.pid")"; } 2> /dev/null; }
# what a chat was told, out of its transcript (the seal: DoorSeal.swift)
heard() { # NUMBER OF THE CHAT
  local path b; path="/one/talk?id=$(printf '00000000-0000-4000-8000-%012d' "$1")"; b="$(sum "")"
  curl -s -m 10 -H "X-Door-Body: $b" -H "Authorization: Door $word $(hmac "$(printf 'ask\n%s\nGET\n%s\n%s' "$word" "$path" "$b")")" "$url$path" | jq -r '.messages[].blocks[].text // empty' | grep 'Oracle One\]'
}
# as Oracle Desk and the reader write into it, with the others kept out
book() { [ -f "$data/notes.json" ] || echo '{"notes":{}}' > "$data/notes.json"; lockf -k "$data/state.lock" sh -c 'jq -c "$2" "$1" > "$1.new" && mv "$1.new" "$1"' - "$data/notes.json" "$1"; }
now() { python3 -I -c 'import time; print(int(time.time() * 1000))'; }
note() { local t more="${2:-null}"; t="$(now)"; book ".notes[\"$1\"] = {id: \"$1\", text: \"The copper kettle \$(id)\", by: \"\", at: $t, changed: $t, reads: true, state: \"waiting\"} + $more"; }
of() { jq -c ".notes[\"$1\"] | [.state, .issue, .wish, .question]" "$data/notes.json"; }
gone() { for _ in $(seq 40); do [ "$(jq -r ".notes[\"$1\"].wish" "$data/notes.json")" = null ] && return; sleep 0.2; done; } # until a wish is done
check() { if grep -Eq -- "$3" "$out/$2" 2> /dev/null && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1"; n=$((n + 1)); fi; }

cat > "$out/gh" <<'G'
#!/bin/bash
here="$(dirname "$0")"; { printf '[%s]' "$@"; echo; } >> "$here/asked"
[ -f "$here/out" ] && { echo "To get started with GitHub CLI, please run:  gh auth login" >&2; exit 4; }
row() { printf '{"number":%s,"title":"%s","url":"https://github.com/demo-co/solis-oracle/issues/%s","createdAt":"%s","repository":{"nameWithOwner":"demo-co/solis-oracle","isPrivate":true},"closedByPullRequestsReferences":{"nodes":[%s]}}' "$1" "$2" "$1" "$3" "${4:-}"; }
found() { echo "{\"data\":{\"search\":{\"pageInfo\":{\"hasNextPage\":false,\"endCursor\":null},\"nodes\":[$1]}}}"; }
case "$*" in
  "api graphql "*"q=is:issue is:open repo:"*) found "$(row 12 "The kettle" 2099-01-01T10:00:00Z '{"number":40}'),$(row 7 "An old one" 2020-01-01T10:00:00Z)"; exit;;
  "api graphql "*) found ""; exit;;
  *"--repo demo-co/river-oracle"*) echo "GraphQL: Could not resolve to a Repository with the name 'demo-co/river-oracle'. (repository)" >&2; exit 1;;
esac
case "$1 $2 $3 $4" in
  "issue view 21 --repo") echo '{"state":"CLOSED"}';;
  "issue view 22 --repo") echo '{"state":"OPEN"}';;
  "issue close 13 "*) echo "GraphQL: demo-kim does not have the correct permissions (closeIssue)" >&2; exit 1;;
esac
G
chmod +x "$out/gh"
mac
for _ in $(seq 60); do [ -f "$data/issues.json" ] && break; sleep 0.2; done; sleep 2
jq -c '[.issues[] | [.id, .hasPR]], .trouble' "$data/issues.json" > "$out/issues"

# ── the reader ──
note a; note b; sleep 3.5; heard 1 > "$out/nobody"; echo end >> "$out/nobody"
book '.reader = "demo-co/homekeeper-oracle"'; sleep 1.5; heard 6 > "$out/busy"; echo end >> "$out/busy"
book '.reader = "demo-co/solis-oracle"'; sleep 2; heard 1 > "$out/two"; note c; sleep 1; heard 1 > "$out/soon"; sleep 3.5; heard 1 > "$out/three"; heard 2 > "$out/else"; heard 3 >> "$out/else"; echo end >> "$out/else"
end; mac; sleep 4; heard 1 > "$out/anew"; echo end >> "$out/anew"; sleep 7; heard 1 > "$out/again"
note a '{answer: "The blue one"}'; sleep 3.5; heard 1 > "$out/answered"
# ── closed on GitHub ──
note shut '{state: "open", issue: "demo-co/solis-oracle#21"}'; note far '{state: "open", issue: "demo-co/solis-oracle#22"}'; note lost '{state: "open", issue: "demo-co/river-oracle#21"}'; sleep 3
for i in shut far lost; do echo "$i $(of $i)"; done > "$out/shut"
# ── what a note wishes ──
book '.notes = {}'; note p '{state: "proposed", title: "Kettle", repo: "demo-co/solis-oracle", body: "It drips", wish: "approve"}'; gone p; of p > "$out/yes"; sleep 1.5; heard 1 > "$out/told"
: > "$out/asked"; note linked '{state: "open", issue: "demo-co/solis-oracle#7"}'; sleep 1.2; grep -c 'q=is:issue is:open repo:.*solis' "$out/asked" > "$out/atonce"
: > "$out/asked"
note u '{state: "open", issue: "demo-co/solis-oracle#12", wish: "undo"}'; note j '{state: "open", issue: "demo-co/solis-oracle#14", joined: true, wish: "undo"}'; note o '{state: "open", issue: "demo-co/solis-oracle#7", wish: "undo"}'
note f '{state: "open", issue: "demo-co/solis-oracle#13", wish: "undo"}'; note x '{state: "open", issue: "demo-co/solis-oracle#12 --reason completed", wish: "undo"}'; note t '{state: "open", wish: "undo"}'
for i in u j o f x t; do gone $i; echo "$i $(of $i)"; done > "$out/undone"; grep '\[close\]' "$out/asked" > "$out/closed"
# ── when gh does not answer ──
touch "$out/out"; sleep 5.5; jq -c '[(.issues | length), .trouble]' "$data/issues.json" > "$out/signed"; rm "$out/out"; mv "$out/gh" "$out/gh.away"; sleep 5.5; jq -c '[(.issues | length), .trouble]' "$data/issues.json" > "$out/missing"
mv "$out/gh.away" "$out/gh"; sleep 5.5; jq -c '[(.issues | length), .trouble]' "$data/issues.json" > "$out/back"

check "the open issues are asked for, with a mark on the one that a pull request names" issues '^\[\["demo-co/solis-oracle#12",true\],\["demo-co/solis-oracle#7",null\]\]$'
check "a repository that is not on GitHub is passed over" issues '^null$'
check "without a reader nobody is told" nobody '^end$' 'notes'
check "nor one that asks something itself" busy '^end$' 'notes'
check "two notes are one message, and it says who sends it" two '^\[studio: Oracle One\] 2 notes wait for you: `desk note list`'
check "a new one waits until nothing more is written" soon '2 notes' '3 notes'
check "and then the reader hears of it" three '3 notes wait'
[ "$(grep -c . "$out/three")" = 2 ] && echo once > "$out/count"; check "each of them once" count once
check "in one place only: on this Mac, not in a worktree or at another computer" else '^end$' 'notes'
check "what is in a note is never sent" told . 'kettle|Kettle|copper|\(id\)'
check "after a start of the app it is not told again" anew '^end$' 'notes'
check "but later, when they still wait" again '3 notes wait'
[ "$(grep -c . "$out/answered")" = 2 ] && echo news > "$out/news"; check "an answer is news for it" news news
check "a yes goes to the reader, by the number of the note" told 'yes to note p: open the issue'
[ "$(grep -c 'note p' "$out/told")" = 1 ] && echo once > "$out/yesses"; check "once" yesses once
check "and the note is being read" yes '^\["reading",null,null,null\]$'
check "a new issue on a note has GitHub asked at once" atonce '^[1-9]'
check "an issue that was closed on GitHub is done" shut '^shut \["done"' && check "one that is only not in the list stays" shut '^far \["open"' && check "also when the repository does not answer" shut '^lost \["open"'
check "undo closes the issue that was opened for a note" closed '^\[issue\]\[close\]\[12\]\[--repo\]\[demo-co/solis-oracle\]\[--reason\]\[not planned\]$'
check "and leaves a task" undone '^u \["open",null,null,null\]$'
check "one it was only added to stays open" undone '^j \["open",null,null,null\]$' && check "also one that is older than the note" undone '^o \["open",null,null,null\]$'
check "none of these is closed" closed . 'close\]\[(14|7)\]'
check "an issue that cannot be closed stays, with the reason" undone '^f \["open","demo-co/solis-oracle#13",null,"The issue could not be closed: .*permissions'
check "what is no number of an issue never reaches gh" undone '^x \["open","demo-co/solis-oracle#12 --reason completed",null,"The issue could not' && check "in no form" closed . 'completed'
check "a task without an issue stays a task" undone '^t \["open",null,null,null\]$'
check "signed out: it says so, and keeps what it knew" signed '^\[2,"gh is signed out'
check "no gh: the same" missing '^\[2,"gh is not on this Mac"\]$'
check "and it comes back by itself" back '^\[2,null\]$'
echo "$n failed, $out"
exit "$n"
