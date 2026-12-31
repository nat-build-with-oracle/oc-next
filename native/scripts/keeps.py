#!/usr/bin/env python3
"""keeps.py APP: does a look at the made-up computers leave the person's own settings of Oracle Desk alone? The made-up ones are the same app with the same settings (Missing.swift).
Opens APP --demo as the button does, then once more with its window made another size, and compares every setting before and after. It writes a window frame into the settings of the
account it runs in: an account of its own that has a screen, never one where somebody uses Oracle Desk. About 15 seconds."""
import plistlib, subprocess, sys, time
exe = sys.argv[1] + "/Contents/MacOS/OracleDesk"
name = plistlib.load(open(sys.argv[1] + "/Contents/Info.plist", "rb"))["CFBundleIdentifier"]
key = "NSWindow Frame main"
def kept():
    p = subprocess.run(["defaults", "export", name, "-"], capture_output=True).stdout
    return plistlib.loads(p) if p else {}
old = kept()
if set(old) - {key}: sys.exit("Oracle Desk was used in this account. Not here")
# A frame that fits this screen. (One that was kept on another screen is moved by AppKit whenever the app opens, whoever's it is: that is no fault of the made-up ones)
finder = subprocess.run(["osascript", "-l", "JavaScript", "-e", 'ObjC.import("AppKit"); const f = $.NSScreen.screens.js[0].visibleFrame; [f.origin.x, f.origin.y, f.size.width, f.size.height].join(" ")'], capture_output=True, text=True).stdout.split()
x, y, w, h = (int(float(n)) for n in finder)
frame = f"{x + 60} {y + 40} 800 {min(850, h - 80)} {x} {y} {w} {h} "
print("the person's own window:", frame)
bad = 0
def run(what, args, wait):
    global bad
    subprocess.run(["defaults", "write", name, key, frame], check=True)
    was, out = kept(), subprocess.DEVNULL
    app = subprocess.Popen([exe, "--demo", "--lang", "en"] + args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    try: said, _ = app.communicate(timeout=wait)
    except subprocess.TimeoutExpired: app.terminate(); said, _ = app.communicate(timeout=5)
    time.sleep(1); now = kept()
    other = {k: (was.get(k), now.get(k)) for k in set(was) | set(now) if was.get(k) != now.get(k)}
    print(("NOT  " if other else "ok   ") + what)
    for k, v in sorted(other.items()): print("     changed:", k, str(v)[:150])
    bad += bool(other)
    for k in set(now) - {key}: subprocess.run(["defaults", "delete", name, k])
    return said
run("opened as the button opens it, it changes none of the person's settings", [], 7)
run("its window made another size, the person's own keeps the one it had", ["--do", "settled;size=1010x700;wait=2;size=930x760;wait=2"], 30)
if key not in old: subprocess.run(["defaults", "delete", name, key])
print(f"2 checks, {bad} failed"); sys.exit(bad > 0)
