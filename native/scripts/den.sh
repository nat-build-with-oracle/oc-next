#!/bin/bash
# Proves that a room sleeps and wakes as one (Sources/OracleCore/Reach/Dens.swift): five who sit in one space of herdr, each in a place of its own size, are let sleep, and woken together they
# sit as they sat, in their own conversations. The real Oracle Desk, the real scripts and the real herdr, in a home and a herdr session made up for this, with a stand-in for Claude Code
# (scripts/sleep/claude.py). Then a room is made in the app out of three who sat alone, and parted again. No oracle, no account and no pane of yours is touched, and nothing is seen.
#   swift build -c release --scratch-path .build-release --product OracleDesk && scripts/den.sh      EXE= another binary; KEEP=1 leaves its home there. About a minute; ends with the number of failures
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-release/release/OracleDesk}"; case "$exe" in /*) ;; *) exe="$PWD/$exe";; esac; out="$(mktemp -d /tmp/oc-den.XXXXXX)" || exit 2; n=0
herdr="$(command -v herdr)" || { echo "herdr is not there" >&2; exit 2; }
export HOME="$out/home" CFFIXED_USER_HOME="$out/home" SHELL=/bin/bash
for v in $(/usr/bin/env | grep -oE '^(HERDR|CLAUDE|ANTHROPIC|XDG)[A-Z_]*'); do unset "$v"; done
r="$HOME/Code/github.com/demo-co"; data="$out/data"; log="$HOME/heard"; mkdir -p "$HOME/.local/bin" "$r" "$data"
ln -s "$herdr" "$HOME/.local/bin/herdr"; cp scripts/sleep/claude.py "$HOME/.local/bin/claude"; chmod +x "$HOME/.local/bin/claude"
export PATH="$HOME/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
echo 'export PATH="$HOME/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin" BASH_SILENCE_DEPRECATION_WARNING=1 PS1="$ "' > "$HOME/.bash_profile"
echo '{"accounts":[],"purrbots":[],"asksHerdr":false}' > "$data/places.json"
h() { herdr --session fern "$@" < /dev/null; }
field() { python3 -I -c 'import json,sys
d=json.load(sys.stdin)
for k in sys.argv[1].split("."): d=d.get(k) if isinstance(d,dict) else None
print("" if d is None else d)' "$1"; }
quit() { herdr session stop fern > /dev/null 2>&1; [ -n "${KEEP:-}" ] && echo "kept: $out" || rm -r "$out" 2> /dev/null; }
trap quit EXIT
(cd "$out" && nohup herdr --session fern server > "$out/herdr.log" 2>&1 &)
for _ in $(seq 60); do h pane list > /dev/null 2>&1 && break; sleep 0.1; done
check() { if grep -Eq -- "$3" "$out/$2" 2> /dev/null && { [ -z "${4:-}" ] || ! grep -Eq -- "$4" "$out/$2"; }; then echo "ok    $1"; else echo "FAIL  $1"; tail -4 "$out/$2" | cut -c1-220; n=$((n + 1)); fi; }
desk() { local f="$1"; OC_NEXT_DATA="$data" OC_NEXT_CONTACTS="$out/none" "$exe" --live --lang en --size 1000x820 --limit 80 --do "settled;$2" > "$out/$f" 2>&1; }

# ── the room: one at the left over another, and at the right three under each other, the first of them as high as both others ──
begin() { mkdir -p "$r/$1-oracle"; h agent start "$1" --kind claude --pane "$2" --timeout 30000 -- --dangerously-skip-permissions | field result.agent.agent_session.value > "$out/$1.id"; [ -s "$out/$1.id" ] || echo "$1 did not start" >&2; }
beside() { mkdir -p "$r/$1-oracle"; h pane split --pane "$2" --direction "$3" --ratio "$4" --cwd "$r/$1-oracle" --no-focus | field result.pane.pane_id; }
mkdir -p "$r/home-oracle" "$r/lamp-oracle"; h workspace create --cwd "$r/home-oracle" --label home > /dev/null
lamp="$(h workspace create --cwd "$r/lamp-oracle" --label "evening lamp" --no-focus | field result.root_pane.pane_id)"
moth="$(beside moth "$lamp" right 0.6)"; fern="$(beside fern "$lamp" down 0.7)"; ivy="$(beside ivy "$moth" down 0.5)"; oak="$(beside oak "$ivy" down 0.4)"
begin lamp "$lamp" & begin moth "$moth" & begin fern "$fern" & begin ivy "$ivy" & begin oak "$oak" & wait
# (one with nothing said in it would come up as a new conversation)
for p in "$lamp" "$moth" "$fern" "$ivy" "$oak"; do h agent prompt "$p" "Good evening" > /dev/null; done; sleep 1.5
# who lies where: NAME SESSION x y width height, and in how many spaces they are
lies() { h agent list > "$out/agents.json"; for w in $(python3 -I -c 'import json,sys
print(" ".join(sorted({a["pane_id"].split(":")[0] for a in json.load(open(sys.argv[1]))["result"]["agents"]})))' "$out/agents.json"); do p="$(python3 -I -c 'import json,sys
print(next(a["pane_id"] for a in json.load(open(sys.argv[1]))["result"]["agents"] if a["pane_id"].startswith(sys.argv[2]+":")))' "$out/agents.json" "$w")"; h pane layout --pane "$p" > "$out/layout.$w.json"
  python3 -I -c 'import json,sys
who={a["pane_id"]: (a["cwd"].split("/")[-1][:-7], (a.get("agent_session") or {}).get("value")) for a in json.load(open(sys.argv[1]))["result"]["agents"]}
for p in json.load(open(sys.argv[2]))["result"]["layout"]["panes"]:
    r=p["rect"]; print(*(who.get(p["pane_id"]) or ("nobody","-")), r["x"], r["y"], r["width"], r["height"])' "$out/agents.json" "$out/layout.$w.json"; done | sort; echo "spaces: $(h workspace list | python3 -I -c 'import json,sys
print(", ".join(w["label"]+" "+str(w["pane_count"]) for w in json.load(sys.stdin)["result"]["workspaces"]))')"; }
lies > "$out/before"; cat "$out/before" | sed 's/^/      /'
check "five sit in one room" before '^spaces: home 1, evening lamp 5$'
s="$(date +%s)"; desk down "room=lamp;wait=1;rooms;roomsleep;wait=8;rooms;wait=.2"
check "the app knows them as one" down '^ROOM evening lamp on .*: Lamp [a-z]+, Moth [a-z]+, Fern [a-z]+, Ivy [a-z]+, Oak [a-z]+$'
check "they sleep, all of them, and the room is still one" down '^ROOM evening lamp on .*: (Lamp|Moth|Fern|Ivy|Oak) asleep, .*asleep, .*asleep, .*asleep, .*asleep$'
lies > "$out/gone"; check "and herdr has forgotten them" gone '^spaces: home 1$' '^(lamp|moth|fern|ivy|oak) '
desk up "rooms;roomwake;wait=2;rooms;wait=.2"
check "another start of the app still knows the room" up '^ROOM evening lamp on .*asleep$'
check "together they are awake again, and it is called as before" up '^ROOM evening lamp on .*: Lamp [a-z]+, Moth [a-z]+, Fern [a-z]+, Ivy [a-z]+, Oak [a-z]+$' 'STAGE|ROOM lamp'
lies > "$out/after"; diff "$out/before" "$out/after" > "$out/diff" && echo same > "$out/same" || { echo other > "$out/same"; cat "$out/diff" | sed 's/^/      /'; }
check "each in its own conversation, at the old place and as large as before, in one space of the old name" same '^same$'

# ── a room that is made in the app, and parted again (Gather.swift): two in spaces of their own, and one in a worktree of its repository ──
alone() { mkdir -p "$r/$1-oracle"; h workspace create --cwd "$r/$1-oracle" --label "$2" --no-focus | field result.root_pane.pane_id; }
git -C "$r/lamp-oracle" init -q; git -C "$r/lamp-oracle" -c user.name=x -c user.email=x@example.com commit -q --allow-empty -m one
reed="$(alone reed "🌾 Reed at night")"; dew="$(alone dew dew)"; tree="$(h worktree create --cwd "$r/lamp-oracle" --branch wick --path "$r/lamp-oracle/wt/wick" --no-focus | field result.root_pane.pane_id)"
start() { h agent start "$1" --kind claude --pane "$2" --timeout 30000 -- --dangerously-skip-permissions | field result.agent.agent_session.value > "$out/$1.id"; }
start reed "$reed" & start dew "$dew" & start wick "$tree" & wait; for p in "$reed" "$dew" "$tree"; do h agent prompt "$p" "Good evening" > /dev/null; done; sleep 1.5
# (a shell beside it keeps the space of one of them open)
h pane split --pane "$dew" --direction down --no-focus > /dev/null
# NAME PID SESSION SPACE of each of them, and the spaces with a mark at those that herdr takes for a checkout
who() { h agent list | python3 -I -c 'import json,sys
for a in sorted(json.load(sys.stdin)["result"]["agents"], key=lambda a: a.get("name") or ""):
    if a.get("name") in ("reed","dew","wick"): print(a["name"], (a.get("agent_session") or {}).get("value"), a["pane_id"])' | while read -r a b c; do echo "$a $(h pane process-info --pane "$c" | python3 -I -c 'import json,sys
print(json.load(sys.stdin)["result"]["process_info"]["foreground_processes"][0]["pid"])') $b $(h workspace get "${c%%:*}" | python3 -I -c 'import json,sys
w=json.load(sys.stdin)["result"]["workspace"]; t=w.get("worktree") or {}
print(w["label"], "(%d)" % w["pane_count"], "tree" if t.get("is_linked_worktree") else "")')"; done; }
who > "$out/apart"; sed 's/^/      /' "$out/apart"
desk make "circles;roomplan;with=Reed,Dew;wait=.2;tree=$out/plan.tree;with=Lamp/wick;called=Night watch;wait=.2;roommake;wait=1;rooms;tree=$out/made.tree"; grep -E '^(CIRCLE|MADE|ROOM|STAGE)' "$out/make" | sed 's/^/      /'
who > "$out/together"; sed 's/^/      /' "$out/together"
check "who can sit together is known, by their session of herdr" make '^CIRCLE .*/fern: .*Reed'
check "three are made a room of that name" make '^MADE Night watch' && check "  the app opens it" made.tree 'Room Night watch'
[ "$(grep -c 'Night watch (3)' "$out/together")" = 3 ] && echo "ok      they sit in one space of herdr" || { echo "FAIL    they sit in one space of herdr"; n=$((n + 1)); }
cut -d' ' -f1-3 "$out/apart" > "$out/a1"; cut -d' ' -f1-3 "$out/together" > "$out/t1"; cmp -s "$out/a1" "$out/t1" && echo "ok      nobody was started anew, and herdr calls each as before" || { echo "FAIL    nobody was started anew, and herdr calls each as before"; diff "$out/a1" "$out/t1"; n=$((n + 1)); }
desk part "roompart=Night watch;wait=.5;rooms"; grep -E '^(PARTED|ROOM|STAGE)' "$out/part" | sed 's/^/      /'
who > "$out/home2"; sed 's/^/      /' "$out/home2"
check "parted, there is no such room any more" part '^PARTED Night watch' 'ROOM Night watch'
cmp -s "$out/apart" "$out/home2" && echo "ok      each is home: in a space called as before, the worktree a worktree, and beside the shell that stayed" || { echo "FAIL    each is home: in a space called as before, the worktree a worktree, and beside the shell that stayed"; diff "$out/apart" "$out/home2"; n=$((n + 1)); }
echo "$(( $(date +%s) - s )) s, $n failed"; exit $n
