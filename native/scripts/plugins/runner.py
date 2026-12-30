"""Speaks to a runner directly, over its pipe, as the app does: runner.py PROGRAM FOLDER-OF-ODD-ONES"""
import json, os, resource, struct, subprocess, sys

exe, odd = sys.argv[1:3]
limits = {"steps": 50_000_000, "time": 2000, "clock": 4000, "memory": 64 << 20, "answer": 65536}
def runner(): return subprocess.Popen([exe, "plugin-runner"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
def frame(b): return struct.pack("<I", len(b)) + b
def ask(p, wasm=b"", question=b"{}", **more):
    p.stdin.write(frame(json.dumps({"limits": limits, "look": False, **more}).encode()) + frame(wasm) + frame(question)); p.stdin.flush()
    def one():
        h = p.stdout.read(4)
        return p.stdout.read(struct.unpack("<I", h)[0]) if len(h) == 4 else None
    return one(), one()

p = runner()
print(ask(p, peek="/etc/hosts")[1].decode())
p.stdin.close(); print("gone: ended with", p.wait(5))
p = runner()
with open(os.path.join(odd, "locals", "plugin.wasm"), "rb") as f: ask(p, f.read())
print(f"locals: ended with {p.wait(10)}, at most {resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss >> 20} MB")
