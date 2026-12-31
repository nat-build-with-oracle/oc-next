#!/usr/bin/env python3
# Stands in for Claude Code in scripts/sleep.sh: a prompt between two rules, a transcript, and what the real one (2.1.358) does when one leaves it or comes back. Nobody's
# account, no model. What it hears goes into ~/heard.
#   LONG works until Esc · BACK leaves something running in the background · ASK asks something · STUBBORN does not go · SERVE NAME [deaf] [inside|tool] starts server.py
# In its folder: .trust (it asks whether it may trust the files there), .long (it offers a summary when it is resumed); ~/slow: so many seconds until its prompt is there
import json, os, select, subprocess, sys, termios, time, tty, uuid, signal
home, args = os.path.expanduser("~"), sys.argv[1:]
def heard(line):
    with open(home + "/heard", "a") as f: f.write(line.replace("\n", "\\n") + "\n")
def value(name): return args[args.index(name) + 1] if name in args and args.index(name) + 1 < len(args) else None
cwd, sid = os.getcwd(), value("--resume")
folder = home + "/.claude/projects/" + "".join(c if c.isalnum() else "-" for c in cwd); talk = f"{folder}/{sid}.jsonl"
heard(f"START {json.dumps(args)} in {cwd}")
if sid and not os.path.exists(talk): print(f"No conversation found with session ID: {sid}"); sys.exit(1)
if not sid: sid = str(uuid.uuid4()); talk = f"{folder}/{sid}.jsonl"
os.makedirs(folder, exist_ok=True); os.makedirs(home + "/.claude/sessions", exist_ok=True)
pid = f"{home}/.claude/sessions/{os.getpid()}.json"
said, field, kept, state, behind, menu, queue, stubborn = [], "", "", "idle", 0, None, [], False
if os.path.exists(talk): said = [(json.loads(l)["type"], json.loads(l)["message"]["content"]) for l in open(talk)]
old = termios.tcgetattr(0); tty.setraw(0)
def out(s): sys.stdout.write(s.replace("\n", "\r\n")); sys.stdout.flush()
def leave(code=0):
    termios.tcsetattr(0, termios.TCSADRAIN, old); out("\nResume this session with:\nclaude --resume " + sid + "\n")
    if os.path.exists(pid): os.unlink(pid)
    heard(f"END {sid}"); os._exit(code)
def write(who, words):
    said.append((who, words))
    with open(talk, "a") as f: f.write(json.dumps({"type": who, "uuid": str(uuid.uuid4()), "sessionId": sid, "cwd": cwd, "timestamp": time.strftime("%Y-%m-%dT%H:%M:%S.000Z", time.gmtime()), "message": {"role": who, "content": words if who == "user" else [{"type": "text", "text": words}]}}, separators=(",", ":")) + "\n")
def draw():
    w = os.get_terminal_size().columns; rule = "\x1b[0m\x1b[38;2;136;136;136m" + "─" * w + "\x1b[0m\n"
    s = "\x1b[2J\x1b[H\x1b]0;✳ " + os.path.basename(cwd) + "\x07 Claude Code v2.1.358\n\n"
    for who, words in said[-6:]: s += ("❯ " if who == "user" else "⏺ ") + (words if isinstance(words, str) else words[0]["text"]) + "\n"
    if menu:
        s += "─" * w + "\n" + "".join(" " + l + "\n" for l in menu["head"]) + "\n" + "".join(f" {'❯' if i == menu['at'] else ' '} {menu['mark'](i)}{c}\n" for i, c in enumerate(menu["all"])) + "\n " + menu["keys"] + "\n"
        return out(s)
    if state == "working": s += "\n● Warping… (2s · ↓ 20 tokens)\n"
    # (over its field stands what it tells: that a draft is put aside, Ctrl+S)
    s += ("draft stashed".rjust(w - 2) if kept else "") + "\n" + rule
    # (a word that does not fit goes on in the next row, as in the real one)
    rows = []
    for l in field.split("\n"):
        row = ""
        for word in l.split(" "):
            if row and len(row) + 1 + len(word) > w - 3: rows.append(row); row = word
            else: row = word if not row else row + " " + word
        rows.append(row)
    s += "❯\xa0" + ("\n  ".join(rows) + "\x1b[0m\x1b[7m \x1b[0m" if field else "\x1b[0m\x1b[7mT\x1b[0m\x1b[2mry \"fix lint errors\"\x1b[0m") + "\n" + rule
    s += "  \x1b[38;2;255;107;128m⏵⏵ bypass permissions on\x1b[0m" + (f" · {behind} shell" if behind else " (shift+tab to cycle)") + (" · esc to interrupt" if state == "working" else "") + (" · ↓ to manage" if behind else "")
    out(s)
def ask(head, all, then, keys="enter to confirm · esc to cancel", at=0, numbers=False):
    global menu; menu = {"head": head, "all": all, "then": then, "keys": keys, "at": at, "mark": (lambda i: f"{i + 1}. ") if numbers else (lambda i: "")}
def go(words):
    global state, behind, stubborn
    heard(f"SAID {sid[-4:]} {words}")
    if words == "/exit":
        if stubborn: return
        if behind: return ask(["Background work is running", "The following will stop when you exit:", "shell · Wait long"], ["Exit and stop tasks", "Move to background and exit", "Stay"], lambda n: leave() if n < 2 else None, numbers=True)
        leave()
    write("user", words)
    if "LONG" in words: state = "working"; return
    if "BACK" in words: behind = 1
    if "STUBBORN" in words: stubborn = True
    if words.startswith("SERVE "):
        # (as an agent does it: through a shell, that is gone at once, or stays with it for as long as it is a task in the background. tool: as Claude Code starts its own tools, without one)
        what, env = [sys.executable, home + "/server.py"] + words.split()[1:], {**os.environ, "SERVER_KEY": "sk-ant-secret"}
        how = [] if "tool" in words else ["/bin/bash", "-c", '"$0" "$@"; true' if "inside" in words else 'nohup "$0" "$@" > /dev/null 2>&1 &']
        subprocess.Popen(how + what, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True, env=env)
    if "ASK" in words: return ask(["Which colour do you like?"], ["Red", "Green"], lambda n: write("assistant", "You like " + ["Red", "Green"][n]) if n is not None else None, "↑/↓ to navigate · enter to select · esc to cancel", numbers=True)
    write("assistant", "I heard: " + words)
def begin():
    json.dump({"pid": os.getpid(), "sessionId": sid, "cwd": cwd}, open(pid, "w"))
    subprocess.run(["herdr", "pane", "report-agent-session", os.environ.get("HERDR_PANE_ID", ""), "--source", "herdr:claude", "--agent", "claude", "--agent-session-id", sid], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
signal.signal(signal.SIGHUP, lambda *a: leave())
if os.path.exists(home + "/slow"): out("\x1b[2J\x1b[H Starting\n"); time.sleep(float(open(home + "/slow").read()))
def summary():
    if value("--resume") and os.path.exists(cwd + "/.long"): ask(["This session is 3d old and 412k tokens.", "Resuming the full session uses a lot of your usage limits."], ["Resume from summary (instant, recommended)", "Resume full session as-is", "Don't ask me again"], lambda n: (heard(f"WHOLE {n}"), begin()), numbers=True)
    else: begin()
def trusted(n):
    if n != 1: leave(1)
    os.unlink(cwd + "/.trust"); summary()
def channel(then):
    # (as 2.1.358 asks it at every start, whether the conversation is an old one or not)
    if not os.path.exists(cwd + "/.channel"): return then()
    ask(["WARNING: Loading development channels", "", "--dangerously-load-development-channels is for local channel development only.", "", "Channels: " + open(cwd + "/.channel").read().strip(), ""], ["I am using this for local development", "Exit"], lambda n: (heard(f"CHANNEL {n}"), then()) if n == 0 else leave(1), numbers=True)
if os.path.exists(cwd + "/.trust"): ask(["Trust this folder?", "", cwd], ["No, exit", "Yes, I trust this folder"], trusted)
else: channel(summary)
draw(); buf = b""
while True:
    if not select.select([0], [], [], 0.25)[0]:
        if state == "idle" and queue and not menu: go(queue.pop(0)); draw()
        continue
    buf += os.read(0, 65536)
    if not buf: leave()
    while buf:
        if buf.startswith(b"\x1b[200~"):
            if b"\x1b[201~" not in buf: break
            text, buf = buf[6:].split(b"\x1b[201~", 1); field += text.decode("utf8", "replace").replace("\r", "\n"); continue
        for seq, name in ((b"\x1b[A", "up"), (b"\x1b[B", "down"), (b"\x1bOA", "up"), (b"\x1bOB", "down"), (b"\r", "enter"), (b"\x03", "clear"), (b"\x15", "clear"), (b"\x13", "aside"), (b"\x1b", "esc")):
            if buf.startswith(seq): buf = buf[len(seq):]; key = name; break
        else:
            # (letters that come at once are taken as they are, also with a line break in them)
            n = next((i for i, c in enumerate(buf) if c in b"\r\x1b\x03\x15\x13"), len(buf)); part, buf = buf[:n], buf[n:]
            if not menu: field += part.decode("utf8", "replace")
            continue
        if menu:
            if key in ("up", "down"): menu["at"] = max(0, min(len(menu["all"]) - 1, menu["at"] + (1 if key == "down" else -1)))
            elif key in ("enter", "esc"):
                m, menu = menu, None
                if key == "enter": m["then"](m["at"])
        elif key == "enter" and field.strip():
            words, field = field, ""
            if state == "working" and words != "/exit": queue.append(words)
            else: go(words)
            # (it comes back by itself, but not a shell line or half a command)
            if kept and kept[0] not in "/!": field, kept = kept, ""
        elif key == "clear": field = ""
        elif key == "aside": field, kept = ("", field) if field else (kept, "")
        elif key == "esc" and state == "working": state = "idle"; write("assistant", "Interrupted")
    draw()
