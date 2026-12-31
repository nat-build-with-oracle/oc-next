#!/usr/bin/env python3
# A server that waits for calls, for scripts/sleep.sh: server.py NAME [deaf] [PORT]. Its number and its port go into ~/serves.NAME. deaf: it does not go when it is asked to
import os, signal, socket, sys
name, more = sys.argv[1], sys.argv[2:]
if "deaf" in more: signal.signal(signal.SIGTERM, signal.SIG_IGN)
s = socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1); s.bind(("127.0.0.1", next((int(a) for a in more if a.isdigit()), 0))); s.listen()
with open(os.path.expanduser("~/serves.") + name, "w") as f: f.write(f"{os.getpid()} {s.getsockname()[1]}\n")
signal.alarm(900)
while True: s.accept()[0].close()
