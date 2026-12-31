"""A made-up account for scripts/battery.sh: 80 sessions of Claude Code in three herdr sessions, ten of them at work all the time.
world.py HOME SECONDS [N,N]: makes their transcripts and what herdr says of them, then writes on for so long: a step every 16 s for each one at work
(6 to 7 kB, as real ones do), and every 25 s one of them ends and another begins. The same at every run. Those whose numbers
are named after it stay as they are: nobody of them ends or begins. Nobody in here exists."""
import json, os, random, sys, time

home, lasts = sys.argv[1], float(sys.argv[2])
stays = {int(n) for n in sys.argv[3].split(",")} if len(sys.argv) > 3 else set()
dice = random.Random(7)
began = time.time()
teams = ["home", "studio", "river"]


class Session:
    def __init__(self, n):
        self.n, self.id, self.steps = n, f"00000000-0000-4000-8000-{n:012d}", 0
        self.cwd = f"/home/kim/Code/github.com/demo-co/lamp{n % 44}-oracle" + (f"/wt/fix-{n}" if n % 4 == 0 else "")
        self.status = "working" if n % 8 == 1 else "blocked" if n == 42 else "done" if n % 3 == 0 else "idle"
        folder = f"{home}/.claude/projects/{self.cwd.replace('/', '-').replace('.', '-')}"
        os.makedirs(folder, exist_ok=True)
        self.path, self.next = f"{folder}/{self.id}.jsonl", dice.expovariate(1 / 16)

    def line(self, kind, tail, at, content):
        t = time.strftime("%Y-%m-%dT%H:%M:%S", time.gmtime(at)) + f".{int(at * 1000) % 1000:03d}Z"
        return json.dumps(dict(type=kind, uuid=f"{self.n}-{self.steps}{tail}", timestamp=t, message=dict(role=kind, content=content)), separators=(",", ":")) + "\n"

    def asks(self, at):
        self.steps += 1
        return self.line("user", "", at, f"Please count the lamps of row {self.steps} once more.")

    def step(self, at):
        """a tool and what came of it; every fifth time words"""
        self.steps += 1
        if self.steps % 5 == 0:
            return self.line("assistant", "", at, [dict(type="text", text=f"Step {self.steps}: the harbour lamps are counted, now the ones by the gate.")])
        use = dict(type="tool_use", id=f"{self.n}-{self.steps}u", name="Bash", input=dict(command=f"count-lamps --row {self.steps}", description=f"Count row {self.steps}"))
        back = dict(type="tool_result", tool_use_id=use["id"], content=f"lamp {self.steps} is lit, " * dice.randint(120, 480))
        return self.line("assistant", "t", at, [use]) + self.line("user", "r", at, [back])

    def write(self, s, at=None):
        with open(self.path, "a") as f:
            f.write(s)
        if at:
            os.utime(self.path, (at, at))


def tell(all):
    """what `herdr --session TEAM agent list` prints (battery.sh puts a herdr there that reads it)"""
    for t in range(3):
        rows = [dict(pane_id=f"w{s.n}:p1", agent="claude", agent_status=s.status, cwd=s.cwd, terminal_title_stripped=f"Counting the lamps of quay {s.n}", agent_session=dict(kind="id", value=s.id)) for s in all if s.n % 3 == t]
        with open(f"{home}/{teams[t]}.part", "w") as f:
            f.write(json.dumps(dict(result=dict(agents=rows)), separators=(",", ":")) + "\n")
        os.replace(f"{home}/{teams[t]}.part", f"{home}/{teams[t]}.json")


# (an account that works for a year has some two thousand of these folders, and a look at it must not search them all)
for n in range(1900):
    os.makedirs(f"{home}/.claude/projects/-home-kim-Code-github-com-demo-co-old-{n}", exist_ok=True)
all = [Session(n) for n in range(1, 81)]
for s in all:
    # those at work have more than is ever read of one (4 MB)
    many, at = (1000, began - 5) if s.status == "working" else (30, began - s.n * 700)
    s.write("".join([s.asks(at - 9000)] + [s.step(at - 8000 + 8 * i) for i in range(many - 20)] + [s.asks(at - 100)] + [s.step(at - 80 + 4 * i) for i in range(20)]), at)
busy = [s for s in all if s.status == "working"]
for s in busy: s.status = "done"
tell(all)
open(f"{home}/ready", "w").close()
while not os.path.exists(f"{home}/go") and time.time() - began < 200: time.sleep(0.2)
late = time.time() - began
for s in busy: s.status, s.next = "working", s.next + late; s.write(s.asks(time.time()))
tell(all)
turn = 25 + late
while (now := time.time() - began) < lasts:
    for s in all:
        if s.status == "working":
            while s.next < now:
                s.write(s.step(began + s.next))
                s.next += dice.expovariate(1 / 16)
    if turn < now:
        turn += 25
        a, b = dice.choice([s for s in all if s.status == "working" and s.n not in stays]), dice.choice([s for s in all if s.status in ("idle", "done") and s.n not in stays])
        a.status, b.status, b.next = "done", "working", now + 3
        b.write(b.asks(time.time()))
        tell(all)
    time.sleep(0.25)
