#!/bin/bash
# The Leaderboard in Oracle Desk: who had how many turns on a day, how long they took, and what each said last. After a release build:   scripts/ranks.sh
# First the reader (Turns.swift) on made-up transcripts, then the page on made-up computers, without a mouse. EXE= another binary. About 20 seconds
set -uo pipefail
cd "$(dirname "$0")/.."
exe="${EXE:-.build-release/release/OracleDesk}"; [ -x "$exe" ] || exe=.build/release/OracleDesk; out="$(mktemp -d)"; n=0; bad=0
check() { n=$((n + 1)); if grep -qE -- "$3" "$out/$2" && { [ -z "${4:-}" ] || ! grep -qE -- "$4" "$out/$2"; }; then echo "ok   $1"; else echo "NOT  $1"; head -8 "$out/$2"; bad=$((bad + 1)); fi; }

# ── the reader, as it goes over the line: a day of 24 hours in the middle of three ──
python3 - "$out" <<'P'
import json, os, re, subprocess, sys, time
out = sys.argv[1]; home = out + "/home"; day = 1798650000; here = "Sources/OracleCore/Reach/"
turns = open(here + "Turns.swift").read(); parts = re.findall(r'#"""\n(.*?)\n    """#', turns, re.S)[:2]
talks = re.search(r'static let talks = #"""\n(.*?)\n  """#', open(here + "Scripts.swift").read(), re.S)[1]
script = parts[0] + "\n" + talks + "\n" + parts[1]
iso = lambda t: time.strftime("%Y-%m-%dT%H:%M:%S", time.gmtime(t)) + ".000Z"
said = lambda t, s, **k: {"type": "assistant", "timestamp": iso(t), "message": {"content": [{"type": "text", "text": s}]}, **k}
over = lambda t, s: {"type": "system", "subtype": "turn_duration", "durationMs": s * 1000, "timestamp": iso(t)}
esc = lambda t: {"type": "user", "timestamp": iso(t), "message": {"content": [{"type": "text", "text": "[Request interrupted by user]"}]}}
quote = lambda t: {"type": "user", "timestamp": iso(t), "message": {"content": json.dumps(over(t, 9999))}}
filler = [said(day - 80000 + i, "old " + "x" * 9000) for i in range(900)]
all = {
  1: [said(day - 500, "before"), over(day - 400, 60), said(day + 100, "one"), over(day + 160, 60), quote(day + 170), said(day + 200, "ไทย \"two\""), over(day + 300, 100), said(day + 90000, "after"), over(day + 90010, 10)],
  2: [said(day - 600, "a"), said(day + 300, "over the first midnight"), over(day + 600, 1200)],
  3: [said(day + 86000, "over the second"), said(day + 86500, "x"), over(day + 87000, 1000)],
  4: [said(day + 100, "stopped"), esc(day + 220), said(day + 300, "goes on"), said(day + 310, "helper", isSidechain=True), said(day + 320, "limit", isApiErrorMessage=True)],
  7: [said(day + 100, "x"), over(day + 200, 100), over(day + 300, 50), over(day + 400, 350), over(day + 450, 20)],
  5: [said(day - 100, "x"), over(day - 90, 10)],
  6: filler + [over(day - 100, 50), said(day + 10, "behind much"), over(day + 40, 30)],
}
os.makedirs(home + "/.claude/projects/-a"); sid = lambda i: "00000000-0000-4000-8000-%012d" % i
for i, rows in all.items(): open(f"{home}/.claude/projects/-a/{sid(i)}.jsonl", "w").write("".join(json.dumps(r, separators=(",", ":"), ensure_ascii=False) + "\n" for r in rows))
# (Codex keeps its own under the day on which they began, and the id tells it)
cx = "%08x-%04x-7000-8000-000000000001" % (day * 1000 >> 16, day * 1000 & 0xffff); f = home + time.strftime("/.codex/sessions/%Y/%m/%d", time.localtime(day)); os.makedirs(f)
ev = lambda t, **p: {"timestamp": iso(t), "type": "event_msg", "payload": p}
open(f"{f}/rollout-x-{cx}.jsonl", "w").write("".join(json.dumps(r, separators=(",", ":")) + "\n" for r in [ev(day + 10, type="task_started"), ev(day + 50, type="task_complete", last_agent_message="codex says", duration_ms=40000)]))
# (omp writes no end of a turn: it goes from the person's words to the answer that stops. What was said meanwhile begins none, and its own notes are no words of a person)
def omp(at, rows): os.makedirs(os.path.dirname(at), exist_ok=True); open(at, "w").write("".join(json.dumps(r, separators=(",", ":"), ensure_ascii=False) + "\n" for r in [{"type": "session", "version": 3, "id": at[-42:-6], "timestamp": iso(day), "cwd": "/a"}, *rows]))
person = lambda t, s, **k: {"type": "message", "id": "u", "parentId": None, "timestamp": iso(t), "message": {"role": "user", "content": [{"type": "text", "text": s}], **k, "timestamp": t * 1000}}
it = lambda t, s, why: {"type": "message", "id": "a", "parentId": "u", "timestamp": iso(t), "message": {"role": "assistant", "content": [{"type": "text", "text": s}] if s else [], "model": "m", "stopReason": why, "timestamp": t * 1000}}
mp, far = "00000000-0000-7000-8000-00000000000a", "00000000-0000-7000-8000-00000000000b"; where = f"{out}/kept elsewhere/2027_{far}.jsonl"
omp(f"{home}/.omp/agent/sessions/-a/2027-01-01T00-00-00-000Z_{mp}.jsonl", [person(day + 100, "go"), it(day + 110, "looking", "toolUse"), person(day + 120, "and this", steering=True), it(day + 160, "omp says", "stop"), person(day + 200, "more"), it(day + 230, "", "aborted"), person(day + 300, "a note", synthetic=True)])
omp(where, [person(day + 10, "x"), it(day + 30, "from elsewhere", "stop"), person(day + 500, "still")])
r = subprocess.run(["bash", "-c", script + f" {day} {day + 86400} " + " ".join(map(sid, [*all, 9])) + f" {cx} {mp} {far}:{where.encode().hex()}"], env={**os.environ, "HOME": home}, capture_output=True, text=True)
rows = {json.loads(l[8:])["id"]: json.loads(l[8:]) for l in r.stdout.splitlines() if l.startswith("@@TURNS ")}
names = {**{sid(i): str(i) for i in [*all, 9]}, cx: "codex", mp: "omp", far: "far"}
with open(out + "/reader", "w") as o:
  for i, x in rows.items(): o.write(f"{names[i]}: {x['turns']} turns {x['ms'] // 1000} s longest {x['longest'] // 1000}{' open ' + str(x['open'] // 1000 - day) if 'open' in x else ''} | {x.get('say', '')}\n")
  o.write("whole\n" if r.stdout.endswith("@@TURNED\n") else "broken\n"); o.write(r.stderr)
P
check "a day has its own turns alone, and a turn that is only quoted is none" reader '^1: 2 turns 160 s longest 100 [|] ไทย "two"$'
check "one that began before midnight counts where it ends, with the time after it" reader '^2: 1 turns 600 s longest 600 [|]'
check "  and the time before it belongs to the day before" reader '^3: 0 turns 400 s '
check "one that was stopped counts, too; what runs still is told apart; helpers and errors say nothing" reader '^4: 1 turns 120 s longest 120 open 300 [|] goes on$'
check "turns that lie over one another: each minute counts once" reader '^7: 4 turns 370 s longest 350 '
check "whoever did nothing, or has no transcript, is not in it" reader '^whole$' '^(5|9):|broken'
check "the day is found behind much that is older" reader '^6: 1 turns 30 s .* behind much$'
check "Codex counts as well" reader '^codex: 1 turns 40 s longest 40 [|] codex says$' && check "  and omp, from the words to the last answer, and one that was stopped" reader '^omp: 2 turns 90 s longest 60 [|] omp says$'
check "  also where its file lies elsewhere, and at work" reader '^far: 1 turns 20 s longest 20 open 500 [|] from elsewhere$'

# ── the page ──
go() { local name="$1" steps="$2"; shift 2; (env "$@" OC_NEXT_DATA="$out/$name.data" perl -e 'alarm 60; exec @ARGV' "$exe" --lang "${LANG_:-en}" --look "${LOOK:-dark}" --size "${SIZE:-1000x900}" --do "settled;$steps;wait=.1" > "$out/$name" 2>&1) & }
go turns "level=ranks;wait=.5;ranks;lit;tree=$out/turns.tree;shot=$out/turns.png"
go time "level=ranks;wait=.5;ranksby=time;wait=.2;ranks;tree=$out/time.tree"
go before "level=ranks;wait=.5;ranksback=1;wait=.8;ranks;tree=$out/before.tree"
go kept "bar.on=ranks;wait=.2;level=ranks;wait=.2;lit;docked=ranks"
go away "away=ranks;wait=.3;packs"
go press "level=ranks;wait=.5;ranks;press=Rank 1,;wait=1.5;talk"
SIZE=430x900 go narrow "level=ranks;wait=.5;tree=$out/narrow.tree;shot=$out/narrow.png"
LANG_=th LOOK=light go thai "level=ranks;wait=.5;tree=$out/thai.tree;shot=$out/thai.png"
wait
# falling BY: the numbers of this kind never grow from one rank to the next, and the ranks are 1, 2, 3 …
falls() { awk -v by="$1" '/^RANK /{ i = 0; for (f = 1; f <= NF; f++) if ($f == by) { i = $(f - 1); break } if ($2 != ++n || (n > 1 && i > was)) bad = 1; was = i } END { print (n > 5 && !bad) ? "falls" : "does not" }' "$out/$2" > "$out/$2.falls"; }
falls turns turns; falls min time
check "the first has most turns, and so on down" turns.falls '^falls$' && check "  by time the first worked longest" time.falls '^falls$'
check "whoever is at work now counts already" turns '^RANK .* live on '
check "each stands there with what it said last" turns.tree 'Rank 1, [A-Z][a-z]+, [0-9]+ turns, .*, [A-Za-z]{2,}'
check "another day has another order" before '^RANKS Yesterday by turns$' ' live ' && check "  and somebody in it" before '^RANK 5 '
check "a press on somebody opens the chat" press '^WATCH [A-Z]'
check "it stands in the bar only when the person keeps it there" turns '^LIT dots' && check "  kept, it is lit" kept '^LIT ranks' && check "  and it can stand in the Dock" kept '^DOCKED .*ranks'
check "put away, Apps still knows it" away '^PACKS .*ranks away'
check "on a phone the first three stand in the list" narrow.tree 'Rank 1,.*' && check "in Thai as well" thai.tree 'อันดับ 1, '
echo "$n checks, $bad failed; pictures in $out"; [ "$bad" = 0 ]
