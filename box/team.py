#!/usr/bin/env python3
"""oracle-box-team CHARTER [--check]: makes everybody in a team charter at home in this box (as oracle).
Who is here already stays as they are, so it can run again after a change. Nobody is ever taken away. --check only reads the charter.
--start (the box starts): herdr brings the panes back; where no Claude Code came with one, it is started again.
oracle-box-team --who: the folders in which a Claude Code really runs, from the processes and not from herdr's list."""
import json, os, pathlib, re, subprocess, sys, time
import yaml

def die(why): sys.exit(f"charter: {why}")
def herdr(*a):
    r = subprocess.run(["herdr", *a], capture_output=True, text=True)
    if r.returncode: sys.exit(f"herdr {a[0]} {a[1]}: {(r.stderr or r.stdout).strip()}")
    return json.loads(r.stdout) if r.stdout.lstrip().startswith("{") else {}

def running():
    """the folders with a living Claude Code"""
    out = set()
    for p in pathlib.Path("/proc").glob("[0-9]*"):
        try:
            if (p / "comm").read_text().strip() == "claude" or os.path.basename((p / "cmdline").read_bytes().split(b"\0")[0]) == b"claude": out.add(os.readlink(p / "cwd"))
        except OSError: pass
    return out

def read(path):
    try: c = yaml.safe_load(open(path))
    except yaml.YAMLError as e: die(f"this is no YAML: {e}")
    if not isinstance(c, dict): die("it is empty")
    word = re.compile(r"[A-Za-z0-9][A-Za-z0-9_.-]*").fullmatch
    owner, _, team = str(c.get("repo") or "").partition("/")
    if not word(owner) or not word(team): die("repo: OWNER/NAME is missing")
    members = c.get("members")
    if not isinstance(members, list) or not members: die("members: is missing")
    names = []
    for m in members:
        n = m.get("name") if isinstance(m, dict) else None
        if not isinstance(n, str) or not word(n): die(f"a member needs a name of letters, digits, - and _: {m}")
        if n in names: die(f"{n} is in it twice")
        names.append(n)
    lead = c.get("lead") or die("lead: NAME is missing")
    if lead not in names: die(f"the lead {lead} is no member")
    members.sort(key=lambda m: m["name"] != lead)      # the lead first, the others as written
    return c, owner, lead, members

def words(c, lead, me, members):
    out = [f"# {me['name']}", "", f"You are an oracle in the team **{c.get('name', 'team')}**, in a box of its own (a container). Your home is this folder."]
    if c.get("purpose"): out += ["", f"The team: {c['purpose']}"]
    out += ["", f"Your part: {str(me.get('role') or 'not written yet').rstrip('.')}." + (" You lead the team." if me["name"] == lead else f" The lead is {lead}.")]
    others = [m for m in members if m is not me]
    if others:
        out += ["", "The others, each in the folder beside yours:", ""] + [f"- {m['name']}: {m.get('role') or 'no part written'}" for m in others]
        out += ["", "To write to one: `herdr agent list` shows their panes, `herdr agent prompt PANE \"your words\"` sends. Say who you are."]
    if c.get("rules"): out += ["", "Rules:", ""] + [f"- {r}" for r in c["rules"]]
    return "\n".join(out) + "\n"

def main():
    if sys.argv[1:] == ["--who"]: print("\n".join(sorted(running()))); return
    args = [a for a in sys.argv[1:] if a not in ("--check", "--start")]
    if len(args) != 1: sys.exit(__doc__)
    c, owner, lead, members = read(args[0])
    if "--check" in sys.argv:
        for m in members: print(f"MEMBER {owner}/{m['name']}")
        return
    root = pathlib.Path.home() / "Code/github.com" / owner
    here = {}
    for p in herdr("pane", "list")["result"]["panes"]: here.setdefault(p.get("cwd"), p["pane_id"])
    new = [m for m in members if str(root / m["name"]) not in here]
    trust = []
    for m in new:
        d = root / m["name"]
        if not d.exists(): trust.append(str(d))          # made here, a moment ago: Claude Code need not ask. Any other folder it asks about
        d.mkdir(parents=True, exist_ok=True)
        if not (d / ".git").exists(): subprocess.run(["git", "-C", str(d), "init", "-q", "-b", "main"], check=True)
        if not (d / "CLAUDE.md").exists(): (d / "CLAUDE.md").write_text(words(c, lead, m, members))
    f = pathlib.Path.home() / ".claude.json"
    s = json.loads(f.read_text()) if f.exists() and f.stat().st_size else {}
    s["hasCompletedOnboarding"] = True
    for d in trust: s.setdefault("projects", {}).setdefault(d, {})["hasTrustDialogAccepted"] = True
    t = f.with_name(".claude.json.new"); t.write_text(json.dumps(s, indent=2)); t.replace(f)
    for m in new:
        pane = herdr("workspace", "create", "--cwd", str(root / m["name"]), "--label", m["name"])["result"]["root_pane"]["pane_id"]
        subprocess.run(["herdr", "pane", "wait-output", pane, "--regex", "[$#] *$", "--timeout", "15000"], capture_output=True)
        herdr("pane", "run", pane, "claude" if str(root / m["name"]) in trust else "claude --continue || claude")
        print(f"NEW {owner}/{m['name']} ({pane})", flush=True)
        time.sleep(1)
    old = [m for m in members if m not in new]
    if "--start" in sys.argv and old:
        for _ in range(12):      # (herdr starts them again itself, when there is a conversation to go on with)
            time.sleep(1); alive = running()
            if all(str(root / m["name"]) in alive for m in old): break
        for m in old:
            d = str(root / m["name"])
            if d not in alive: herdr("pane", "run", here[d], "claude --continue || claude"); print(f"AGAIN {owner}/{m['name']} ({here[d]})", flush=True)
    for m in old: print(f"HERE {owner}/{m['name']}")

main()
