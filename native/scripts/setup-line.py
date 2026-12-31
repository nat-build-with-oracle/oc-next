#!/usr/bin/env python3
"""Does step 1 of the set-up page do what it says? Types what the built page (site/pub) tells a stranger to type, word for word, into a new login shell in an empty home, and looks whether
herdr opens; then once more in a second shell, as one does the day after.

  python3 site/build.py && python3 native/scripts/setup-line.py      PICS= a folder for what the terminal got

It downloads herdr from herdr.dev, about 10 seconds. The home is one of its own under /tmp, with a herdr server of its own that is stopped at the end; nothing of yours is touched."""
import fcntl, html, os, pathlib, pty, re, select, shutil, signal, struct, subprocess, sys, tempfile, termios, time

ROOT = pathlib.Path(__file__).resolve().parents[2]
n = bad = 0


def check(what, ok, why=""):
    global n, bad
    n += 1
    bad += not ok
    print(("ok   " if ok else "NOT  ") + what + ("" if ok or not why else f"\n     {why}"), flush=True)


def typed(page):
    """everything of step 1 that stands there as something to type, in its order"""
    step = page.split('id="setup"', 1)[1].split("<ol>", 1)[1].split("</li>", 1)[0]
    return [html.unescape(c) for c in re.findall(r"<code>(.*?)</code>", step, re.S)]


class Terminal:
    """a new window of the Terminal app: a login zsh, and nothing of whoever runs this"""

    def __init__(self, home):
        env = dict(HOME=str(home), USER=os.environ.get("USER", "nobody"), SHELL="/bin/zsh", TERM="xterm-256color", LANG="en_US.UTF-8", PATH="/usr/bin:/bin:/usr/sbin:/sbin")
        self.got, (self.pid, self.fd) = b"", pty.fork()
        if self.pid == 0:
            os.chdir(home)
            os.execve("/bin/zsh", ["-zsh"], env)
        fcntl.ioctl(self.fd, termios.TIOCSWINSZ, struct.pack("HHHH", 36, 120, 0, 0))

    def until(self, there, limit):
        end = time.time() + limit
        while time.time() < end:
            if select.select([self.fd], [], [], 0.1)[0]:
                try:
                    self.got += os.read(self.fd, 65536)
                except OSError:
                    break
            if there():
                return True
        return there()

    def idle(self):
        """the shell itself has the terminal again: it waits for the next line"""
        return os.tcgetpgrp(self.fd) == self.pid

    def type(self, line):
        os.write(self.fd, line.encode() + b"\r")

    def close(self):
        os.close(self.fd)
        os.kill(self.pid, signal.SIGKILL)
        os.waitpid(self.pid, 0)


pages = {lang: typed((ROOT / "site/pub" / path / "index.html").read_text()) for lang, path in (("English", ""), ("Thai", "th"))}
lines = pages["English"]
print("step 1 says: " + "  |  ".join(lines))
check("English and Thai say the same to type", lines == pages["Thai"], str(pages["Thai"]))
was = subprocess.run(["git", "-C", str(ROOT), "hash-object", "site/pub/index.html", "site/pub/th/index.html"], capture_output=True, text=True).stdout
subprocess.run([sys.executable, str(ROOT / "site/build.py")], check=True, stdout=subprocess.DEVNULL)
check("the built pages are those of site/build.py", was == subprocess.run(["git", "-C", str(ROOT), "hash-object", "site/pub/index.html", "site/pub/th/index.html"], capture_output=True, text=True).stdout)

box = pathlib.Path(tempfile.mkdtemp(prefix="oc-line.", dir="/tmp"))
home, herdr = box / "home", box / "home/.local/bin/herdr"
home.mkdir()
plain = dict(HOME=str(home), PATH="/usr/bin:/bin:/usr/sbin:/sbin")
opens = lambda t: lambda: b"\x1b[?1049h" in t.got and not t.idle()  # (a window over the whole terminal, and it stays)
try:
    for which, todo in (("", lines), (" in a second terminal, later", lines[-1:])):
        t = Terminal(home)
        t.until(lambda: b"\x1b[?2004h" in t.got, 10)
        for i, line in enumerate(todo):
            last, start = i == len(todo) - 1, time.time()
            t.type(line)
            if not last:
                t.until(lambda: False, 1)  # (it has begun)
                check(f"line {i + 1} comes to its end", t.until(t.idle, 180))
                print(f"     {time.time() - start:.1f} s")
                check("it brings the command herdr", herdr.exists(), "in .local/bin: " + (", ".join(sorted(p.name for p in herdr.parent.glob("*"))) or "nothing"))
            else:
                ok = t.until(opens(t), 15)
                t.until(lambda: False, 3)
                said = re.sub(rb"\x1b\[[0-9;?]*[a-zA-Z]", b"", t.got).decode(errors="replace")
                check("the last line opens herdr" + which, ok and opens(t)(), next((x.strip() for x in said.splitlines() if "not found" in x and "herdr" in x), said[-200:]))
        if herdr.exists():
            r = subprocess.run([str(herdr), "workspace", "list"], env=plain, capture_output=True, text=True, stdin=subprocess.DEVNULL)
            check("and herdr answers in that home" + which, r.returncode == 0 and '"workspaces"' in r.stdout, r.stdout + r.stderr)
        if os.environ.get("PICS"):
            pathlib.Path(os.environ["PICS"], f"terminal{'-later' if which else ''}.raw").write_bytes(t.got)
        t.close()
finally:
    if herdr.exists():
        subprocess.run([str(herdr), "server", "stop"], env=plain, capture_output=True, stdin=subprocess.DEVNULL)
    shutil.rmtree(box, ignore_errors=True)
print(f"{n} checks, {bad} failed")
sys.exit(bad > 0)
