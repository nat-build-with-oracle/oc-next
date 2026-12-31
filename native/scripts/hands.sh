#!/bin/bash
# Proves the yes that comes from an iPad (OracleCore/Plugins/PluginFar.swift): a made-up Oracle One opens its door, and a device made of curl and openssl asks to be allowed, says yes, and then
# tries what it must not get. Not in here: the finger, the face and the chip, which only a real device has. Nothing of the person's is touched.
#   EXE=.build-release/release/OracleDesk scripts/hands.sh        OUT=folder keeps the pictures        Ends with the number of failures.
set -uo pipefail
cd "$(dirname "$0")/.."
exec python3 -I - "${EXE:-.build-release/release/OracleDesk}" "${OUT:-}" "${PORT:-4867}" <<'PY'
import base64, hashlib, hmac, json, os, shutil, socket, subprocess, sys, tempfile, time, urllib.request, urllib.error
exe, keep, port = os.path.abspath(sys.argv[1]), sys.argv[2], sys.argv[3]
one = os.path.join(os.path.dirname(exe), "OracleOne")
o = tempfile.mkdtemp(); data = f"{o}/data"; os.makedirs(f"{data}/canvas"); os.makedirs(f"{o}/github.com/demo-co/river-oracle")
env = dict(os.environ, OC_NEXT_DATA=data, OC_NEXT_ONE_SOCK=f"{o}/one.sock"); url = f"http://127.0.0.1:{port}"; bad = 0; n = 0
def ok(what, is_, got=""):
    global bad
    print("ok   " if is_ else "FAIL ", what, "" if is_ else f"  ({str(got)[:300]})", flush=True); bad += not is_
do = f"{o}/do"; open(do, "w").close()
app = subprocess.Popen([one, "--lang", "en", "--size", "1240x820", "--limit", "100", "--plugins", "none", "--door", port, "--do", f"wait=1;follow={do}"], env=env, stdout=open(f"{o}/one", "w"), stderr=subprocess.STDOUT)
def does(*w):
    global n; n += 1
    open(do, "a").write("\n".join(w) + f"\nnote=step{n}\n")
    for _ in range(200):
        if f"NOTE step{n}\n" in open(f"{o}/one").read(): break
        time.sleep(.05)
    last = open(f"{o}/one").read()
    if "NOT FOUND" in last.split(f"NOTE step{n-1}\n")[-1]: ok("the app found " + " ".join(w), False, last[-200:])
word = None
def far(q, path="/one/plugins"):
    global word
    if not word:
        for _ in range(150):
            try: word = json.load(urllib.request.urlopen(f"{url}/one/door?n=1", timeout=3))["word"]; break
            except OSError: time.sleep(.1)
    b = json.dumps(q); s = hashlib.sha256(b.encode()).hexdigest()
    m = hmac.new(b"stage", f"ask\n{word}\nPOST\n{path}\n{s}".encode(), hashlib.sha256).hexdigest()
    r = urllib.request.Request(url + path, b.encode(), {"X-Door-Body": s, "Authorization": f"Door {word} {m}"})
    try: return json.load(urllib.request.urlopen(r, timeout=20))
    except urllib.error.HTTPError as e: return json.load(e)
def here(q):
    s = socket.socket(socket.AF_UNIX); s.settimeout(20); s.connect(f"{o}/one.sock"); s.sendall(json.dumps(q).encode() + b"\n"); d = b""
    while not d.endswith(b"\n"):
        x = s.recv(65536)
        if not x: break
        d += x
    return json.loads(d)
ssl = lambda *a, i=None: subprocess.run(["/usr/bin/openssl", *a], input=i, capture_output=True, check=True).stdout
class Pad:
    def __init__(s, name):
        s.pem = f"{o}/{name}.pem"; open(s.pem, "wb").write(ssl("ecparam", "-name", "prime256v1", "-genkey", "-noout")); s.name = name
        s.der = ssl("ec", "-in", s.pem, "-pubout", "-outform", "DER"); s.key = base64.b64encode(s.der).decode(); s.id = hashlib.sha256(s.der).hexdigest()[:16]
    def code(s, w): h = hashlib.sha256(w.encode() + s.der).digest(); c = f"{int.from_bytes(h[:4], 'big') % 1000000:06d}"; return c[:3] + " " + c[3:]
    def bind(s): return far({"do": "bind", "key": s.key, "name": s.name})
    def bound(s): return far({"do": "bound", "hand": s.id}).get("state")
    def offer(s, id): return far({"do": "offer", "id": id, "hand": s.id, "lang": "en"})
    def sign(s, w, id, h, g): return base64.b64encode(ssl("dgst", "-sha256", "-sign", s.pem, i="\n".join(["oc-next yes 1", w, id, h] + sorted(g)).encode())).decode()
    def say(s, x, g=(), sign=None, **more): return far({"do": "say", "id": x["id"], "hand": s.id, "hash": x["hash"], "word": x["word"], "granted": list(g), "sign": sign or s.sign(x["word"], x["id"], x["hash"], g), **more})
def put(name, tool=None):
    d = f"{o}/v/{name}"
    if not os.path.isdir(d): shutil.copytree(f"scripts/plugins/{name}", d); shutil.copy("plugins/deploys/json.ts", d)
    if tool: j = open(f"{d}/plugin.json").read(); assert tool[0] in j; open(f"{d}/plugin.json", "w").write(j.replace(*tool))
    for w in (["build"], ["add"]): r = subprocess.run([exe, "tell", "plugin", *w, d], env=env, cwd=f"{o}/github.com/demo-co/river-oracle", capture_output=True, text=True)
    return r.stdout + r.stderr
def kept(id): return json.load(open(f"{data}/plugins/state.json"))["plugins"][id]
def tree(f): does("wait=.3", f"tree={o}/{f}"); return open(f"{o}/{f}").read()
try:
    far({"do": "look", "wants": []})
    for _ in range(100):
        try: here({"do": "list"}); break
        except OSError: time.sleep(.1)
    put("ships"); put("queue"); ipad, thief = Pad("Demo iPad"), Pad("Thief")
    ok("two apps wait", not kept("ships")["isOn"] and not kept("queue")["isOn"])
    # not allowed yet
    ok("a device nobody allowed is offered nothing", "may not say yes" in ipad.offer("ships").get("error", ""))
    fake = {"id": "ships", "hash": kept("ships")["now"]["hash"], "word": "0" * 64}
    ok("  and its yes counts for nothing", "error" in ipad.say(fake) and not kept("ships")["isOn"])
    ok("an agent on the Mac cannot ask by its socket", all("I know" in here({"do": w, "key": ipad.key, "hand": ipad.id, "id": "ships"}).get("error", "") for w in ("bind", "bound", "offer", "say")))
    # once, at the Mac
    b = ipad.bind(); ok("it asks to be allowed", b.get("state") == "asks" and b.get("word"), b)
    does("wait=1.2"); t = tree("card"); ok("the Mac shows its name and the same six figures", "Demo iPad" in t and ipad.code(b["word"]) in t, t[-900:])
    if keep: does(f"hand={keep}/hand-mac.png")
    ok("another device waits meanwhile", "another device" in thief.bind().get("error", ""))
    ok("asked twice it is the same card", ipad.bind().get("word") == b["word"]); ok("nothing is allowed before the press", ipad.bound() == "asks" and "error" in ipad.offer("ships"))
    does("press=Do not allow", "wait=.3"); ok("Do not allow: it may not", ipad.bound() == "no", ipad.bound()); ok("  and cannot ask again at once", "error" in ipad.bind())
    print("     (a minute goes by, as it has to)", flush=True); time.sleep(61)
    b = ipad.bind(); does("wait=1.2", "press=Allow", "wait=.3"); ok("Allow: it may", ipad.bound() == "yes", ipad.bound())
    ok("its key stands in no file but the seal", ipad.key not in open(f"{data}/plugins/state.json").read())
    # the yes
    x = ipad.offer("queue"); ok("it is told what the app asks for, in the Mac's words", len(x.get("asks", [])) == 2 and all(a["words"] and not a["isOn"] for a in x["asks"]), x)
    wants = [a["want"] for a in x["asks"]]
    ok("a yes signed by another key", "error" in ipad.say(x, sign=thief.sign(x["word"], x["id"], x["hash"], [])) and not kept("queue")["isOn"])
    x = ipad.offer("queue"); ok("more ticked than was signed", "error" in ipad.say(x, wants, sign=ipad.sign(x["word"], x["id"], x["hash"], wants[:1])) and not kept("queue")["isOn"])
    x = ipad.offer("queue"); ok("a yes for one app does not open another", "error" in ipad.say(dict(x, id="ships"), sign=ipad.sign(x["word"], "ships", x["hash"], [])) and not kept("ships")["isOn"])
    x = ipad.offer("queue"); r = ipad.say(x, wants[:1]); ok("signed right it is on, with what was ticked and no more", r.get("ok") is True and kept("queue")["isOn"] and kept("queue")["granted"] == wants[:1], (r, kept("queue")))
    far({"do": "off", "id": "queue"}); ok("the same yes a second time", "too late" in ipad.say(x, wants[:1]).get("error", "") and not kept("queue")["isOn"])
    # another version between the reading and the finger
    x = ipad.offer("ships"); put("ships", ("Say how a deploy went", "Say how it went")); r = ipad.say(x); ok("another version came meanwhile: the yes is not for that one", "another version" in r.get("error", "") and not kept("ships")["isOn"], r)
    x = ipad.offer("ships"); ok("read again and signed again it is on", ipad.say(x).get("ok") is True and kept("ships")["isOn"]); ok("then nothing of it waits", "nothing" in ipad.offer("ships").get("error", ""))
    # one with Swift for the Mac
    subprocess.run([exe, "tell", "plugin", "add", os.path.abspath("plugins/orbit")], env=env, cwd=f"{o}/github.com/demo-co/river-oracle", capture_output=True)
    ok("one that brings a program for the Mac only the Mac says yes to", "only the Mac" in ipad.offer("orbit").get("error", ""), ipad.offer("orbit"))
    # taken back
    # what the system wrote about the app comes in by the same door
    r = far({"timeStampEnd": "2026-12-31 17:00:00", "crashDiagnostics": []}, "/one/diary"); ok("a report about the app is kept on the Mac", r.get("ok") is True and len(os.listdir(f"{data}/diary")) == 1, r)
    ok("what is no report is not", "error" in far([1, 2], "/one/diary") and len(os.listdir(f"{data}/diary")) == 1)
    print("     " + ("pictures in " + keep if keep else "no pictures"))
finally:
    open(do, "a").write("quit\n")
    try: app.wait(5)
    except subprocess.TimeoutExpired: app.terminate()
print(f"{bad} failures   ({o})"); sys.exit(min(bad, 99))
PY
