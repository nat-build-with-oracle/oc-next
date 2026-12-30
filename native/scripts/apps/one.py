# In the place of Oracle One, for scripts/apps.sh and for pictures: it answers `look`, `press`, `off` and `card` on a socket with apps that nobody has made, in every state one can be in
# (on, off, waits, a newer one waits, takes too much, came with the app). So the pages are checked without the engine, and always with the same numbers.
#   python3 -I one.py made FOLDER                       the same apps as folders of plugins (page.ts), for the real Oracle One: --plugins FOLDER --grants all
#   python3 -I one.py SOCKET th|en [new|many|few|odd] [LOG]     new: what somebody finds who has just begun; few: what fits in one bar; many: everything
import hashlib, json, os, socket, sys, time

made_to = sys.argv[2] if sys.argv[1] == "made" else None
path, lang, kind = sys.argv[1], "en" if made_to else sys.argv[2], (sys.argv + ["many"])[3] if len(sys.argv) > 3 else "many"
log = open(sys.argv[4], "a", buffering=1) if len(sys.argv) > 4 else None
th, now = lang == "th", int(time.time())
def L(a, b): return a if th else b
def total(x): return hashlib.sha256(json.dumps(x, sort_keys=True).encode()).hexdigest()[:12]
def w(a, b): return {"th": a, "en": b}

def app(id, name, about, icon, colour, by=None, **more):
    a = {"id": id, "name": name, "about": about, "icon": icon, "colour": colour, "places": ["tile"], "rev": 1, "state": "on", "version": 1, "tools": 2, "wants": []}
    if by: a["maker"] = "demo-co/" + by + "-oracle"
    a.update(more)
    return a
ours = [app("deploys", w("ปล่อยงาน", "Deploys"), w("งานไหนขึ้นแล้ว งานไหนล้ม", "What went out, and what failed"), "shippingbox", "olive", places=["tile", "page"], isOurs=True, badge=1),
  app("plan-left", w("โควตาที่เหลือ", "What is left"), w("5 ชั่วโมงนี้ และสัปดาห์นี้ เหลือเท่าไร", "Of these five hours, and of this week"), "gauge.with.dots.needle.50percent", "purple", isOurs=True),
  app("one-thing", w("ทีละเรื่อง", "One thing"), w("25 นาที กับเรื่องเดียว", "25 minutes for one thing"), "target", "red", isOurs=True, state="off", wants=["tasks"]),
  app("who-waits", w("รอนานสุด", "Waits longest"), w("ใครรอคุณอยู่ ตั้งแต่เมื่อไร", "Who waits for you, and since when"), "hourglass", "slate", isOurs=True, state="off", wants=["agents"])]
made = [app("sun", w("แดด", "Sun"), w("วันนี้แดดเท่าไร", "How much sun there is today"), "sun.max", "gold", "solis", places=["tile", "page"], version=2, **{"next": 3}),
  app("bills", w("บิล", "Bills"), w("ต้องจ่ายอะไร เมื่อไร", "What is to pay, and when"), "banknote", "teal", "kettle", places=["tile", "page"]),
  app("rain", w("ฝนในสวน", "Rain"), w("ฝนตกในสวนเท่าไร", "How much rain fell in the garden"), "cloud.rain", "blue", "river", places=["tile", "page"]),
  app("collar", w("ปลอกคอแมว", "Cat’s collar"), w("แมวอยู่ไหน แบตเหลือเท่าไร", "Where the cat is, and its battery"), "cat", "pink", "petkeeper", heavy={"times": 40, "by": "demo-co/petkeeper-oracle", "calls": 2900}),
  app("timber", w("ราคาไม้", "Timber"), w("ราคาไม้ของสัปดาห์", "What timber costs this week"), "chart.line.uptrend.xyaxis", "copper", "ember", places=["page"]),
  app("week", w("สัปดาห์นี้", "My week"), w("เจ็ดวันนี้ทำอะไรไปแล้ว", "What was done in these seven days"), "calendar", "red", "compass", places=["tile"]),
  app("kiln", w("เตาอบ", "Kiln"), w("ร้อนเท่าไรแล้ว", "How hot it is by now"), "flame", "copper", "lantern", state="waits"),
  app("water", w("รดน้ำสวน", "Water the garden"), w("รดครั้งล่าสุดเมื่อไร", "When it was watered last"), "drop", "teal", "river", state="off"),
  app("odd", w("นับก้าว", "Steps"), w("วันนี้เดินเท่าไร", "How far one walked today"), "figure.walk.no-such-sign", "green", "tide", state="off", stopped="trap")]
# (whoever made them is nobody that Oracle Desk knows; one came as a file; and one is off while a newer one waits)
odd = [app("chores", w("งานบ้าน", "Chores"), w("ใครล้างจาน", "Who washes up"), "sink", "green", "stranger"), app("notes", w("สมุด", "Notebook"), w("หน้าแรก", "Its first page"), "book", "green", "solis", file="Kettle"),
  app("water", w("รดน้ำสวน", "Water the garden"), w("รดครั้งล่าสุดเมื่อไร", "When it was watered last"), "drop", "teal", "river", state="off", **{"next": 2})]
apps = {"odd": ours + odd, "new": ours, "many": ours[:2] + made + ours[2:], "few": ours[:2] + made[:2] + ours[2:]}[kind]
paid = set()

def say(*x):
    if log: log.write(" ".join(str(i) for i in x) + "\n")
def bills():
    all = [("b1", "bolt", L("ค่าไฟ", "Electricity"), L("บ้าน", "home"), 2, 2140), ("b2", "wifi", L("อินเทอร์เน็ต", "Internet"), "studio", 6, 790), ("b3", "server.rack", L("เซิร์ฟเวอร์", "Server"), "attic", 9, 1250), ("b4", "globe", L("ชื่อโดเมน", "Domain names"), L("3 ชื่อ", "3 of them"), 14, 900), ("b5", "drop", L("ค่าน้ำ", "Water"), L("สวน", "garden"), 20, 1400)]
    all = [b for b in all if b[0] not in paid]
    lines = [{"icon": i, "ink": "needs" if d < 3 else None, "cells": [n, f, {"until": now + d * 86400 + 60, "ink": "needs" if d < 3 else None}, m], "button": {"words": L("จ่ายแล้ว", "Paid"), "press": "paid", "value": k}} for k, i, n, f, d, m in all]
    months = [5100, 4800, 5600, 6900, 7400, 6200, 5800, 5900, 5500, 6100, 5400, 3200]
    return {"head": {"value": "{:,}".format(sum(b[5] for b in all)), "about": L("บาท ต้องจ่าย", "baht to pay"), "sub": L("อันแรกอีก %d วัน" % all[0][4], "the first in %d days" % all[0][4])}, "parts": [
      {"part": "section", "title": L("ต้องจ่าย", "To pay"), "count": len(all)}, {"part": "table", "columns": [L("บิล", "Bill"), L("ของ", "For"), L("ภายใน", "Due in"), L("บาท", "Baht")], "sort": 2, "all": lines},
      {"part": "section", "title": L("จ่ายไปแล้ว รายเดือน", "Paid, month by month"), "half": True}, {"part": "chart", "look": "bars", "ink": "done", "now": 11, "all": [{"value": v, "about": "JFMAMJJASOND"[i]} for i, v in enumerate(months)]},
      {"part": "section", "title": L("ปีนี้", "This year"), "half": True}, {"part": "numbers", "all": [{"value": "67,900", "about": L("บาท จ่ายแล้ว", "baht paid")}, {"value": "5,660", "about": L("ต่อเดือน", "a month")}]}, {"part": "text", "look": "small", "text": L("ค่าไฟมากที่สุด: 22,400", "Electricity most of all: 22,400")}]}
def deploys():
    out = [("mail", L("ทดสอบไม่ผ่าน 2 ข้อ", "2 tests failed"), 3, 2, False), ("web", L("หน้าแรกใหม่", "New front page"), 4, 26, True), ("api", "3.9", 2, 190, True), ("manual", L("คู่มือเตาอบ ภาษาไทย", "The oven, in Thai"), 1, 310, True), ("shop", "4.1", 4, 430, True), ("garden", L("แผนรดน้ำ", "The plan for watering"), 2, 560, True), ("poster", "2.0", 3, 700, True)]
    if "mail" in paid: out = out[1:]
    return {"head": {"value": "9", "about": L("ขึ้นแล้ววันนี้", "went out today"), "sub": L("ล้ม 1", "1 failed"), "ink": "danger"}, "parts": [
      {"part": "section", "title": L("กำลังไป", "On its way"), "note": L("shop 4.2 · 6 นาที", "shop 4.2 · 6 min")}, {"part": "steps", "all": [{"title": L("สร้าง", "Build"), "state": "done"}, {"title": L("ทดสอบ", "Tests"), "state": "now"}, {"title": L("ส่งขึ้น", "Upload"), "state": "next"}, {"title": L("ใช้จริง", "Live"), "state": "next"}]},
      {"part": "section", "title": L("14 วันล่าสุด", "The last 14 days"), "half": True}, {"part": "chart", "look": "bars", "ink": "done", "now": 13, "all": [{"value": v, "about": {0: L("16 ธ.ค.", "16 Dec"), 13: L("วันนี้", "today")}.get(i)} for i, v in enumerate([3, 5, 2, 0, 6, 4, 7, 3, 5, 0, 8, 6, 4, 9])]},
      {"part": "section", "title": L("7 วันนี้", "These 7 days"), "half": True}, {"part": "numbers", "all": [{"value": "35", "about": L("ขึ้นแล้ว", "went out")}, {"value": "2", "about": L("ล้ม", "failed"), "ink": "danger"}, {"value": L("3 นาที", "3 min"), "about": L("ต่อครั้ง", "each")}]},
      {"part": "section", "title": L("ที่ขึ้นไปแล้ว", "What went out")}, {"part": "table", "columns": [L("แอป", "App"), L("อะไร", "What"), L("ใช้เวลา", "Took"), L("เมื่อ", "Ago")], "sort": 3, "all": [{"icon": "checkmark.circle" if ok else "xmark.octagon", "ink": "done" if ok else "danger", "cells": [a, b, L("%d นาที" % t, "%d min" % t), {"since": now - 60 * m - 5}],
        "button": None if ok else {"words": L("เห็นแล้ว", "Seen"), "press": "paid", "value": a}} for a, b, t, m, ok in out]}]}
def timber():
    names = ["Teak", "Oak", "Pine", "Ash", "Beech", "Maple", "Cedar", "Walnut", "Birch", "Larch"]
    return {"parts": [{"part": "table", "columns": [L("ไม้", "Wood"), L("จากที่ไหน ยาวกว่าที่มีที่ให้เขียน", "Where it comes from, in words"), L("หนา", "Thick"), L("ยาว", "Long"), L("เหลือ", "Left"), L("บาท", "Baht")], "all": [{"cells": ["%s %d" % (names[i % 10], i), "a yard by the river, the third gate on the left side", 12 + i % 7, 240 + i, (i * 37) % 90, 100 + (i * 7919) % 5000]} for i in range(200)]}]}
def page(id):
    if id == "bills": return {"parts": bills()}
    if id == "deploys": return {"parts": deploys()}
    if id == "timber": return {"parts": timber()}
    if id == "rain": return {}
    if id == "sun": return {"parts": {"head": {"since": now - 60 * 192, "about": L("มีแดดแล้ว", "of sun by now"), "sub": L("ถึง 17:50", "until 17:50")}, "parts": [{"part": "rows", "all": [{"title": L("หลังคาบ้าน", "The roof of the house"), "icon": "house", "value": "18.4 kWh"}, {"title": L("โรงรถ", "The garage"), "icon": "car", "value": "3.1 kWh", "ink": "works"}]}, {"part": "text", "text": L("พรุ่งนี้มีเมฆ", "Clouds tomorrow")}]}}
    return {}
def tile(id): return {"parts": {"parts": [{"part": "numbers", "all": [{"value": "12", "about": id}]}]}}
def seen(id, place): return {"rev": 1, "who": [], **(page(id) if place == "page" else tile(id))}

def answer(q):
    do, a = q.get("do"), next((a for a in apps if a["id"] == q.get("id")), None)
    if do == "look":
        views, wants = [], " ".join(sorted(x["id"] + "/" + x["place"] for x in q.get("wants") or []))
        if wants != answer.wants: answer.wants = wants; say("wants", wants or "nothing")
        for x in q.get("wants") or []:
            if any(a["id"] == x["id"] and (a["state"] == "on" or a.get("isOurs")) for a in apps):
                s = seen(x["id"], x["place"])
                if total(s) != x.get("sum"): views.append({**{k: x[k] for k in ("id", "place", "size") if k in x}, "sum": total(s), "seen": s}); say("view", x["id"], x["place"])
        sum = total(apps)
        return {"sum": sum, "views": views, **({} if q.get("sum") == sum else {"all": apps}), **({"card": answer.card} if time.time() < answer.until else {})}
    say(do, q.get("id"), json.dumps(q.get("at")), q.get("press") or "", q.get("value") or "")
    if do == "gone" and a: apps.remove(a); return {"ok": True}
    if do == "off" and a: a["state"] = "off"; a.pop("heavy", None); return {"ok": True}
    if do == "press" and a: paid.add(q.get("value")); return {"written": [], "notDone": [], "seen": seen(a["id"], q["place"])}
    if do == "card": answer.card, answer.until = q["id"], time.time() + 2; return {"up": True}
    return {"error": "I do not know that"}
if made_to:
    for a in made + [dict(ours[0], id="ships")]:
        view = {"tile": tile(a["id"])["parts"], **({"page": deploys() if a["id"] == "ships" else page(a["id"]).get("parts")} if "page" in a["places"] else {})}
        if a["id"] == "timber": view["page"]["parts"][0]["all"] = view["page"]["parts"][0]["all"][:60]
        icon = a["icon"] if "no-such" not in a["icon"] else "figure.walk"
        tool = {"name": "show", "about": "Say what it shows", "input": {"type": "object"}}
        os.makedirs(os.path.join(made_to, a["id"]), exist_ok=True)
        json.dump({"api": 1, "name": a["name"], "about": a["about"], "icon": icon, "colour": a["colour"], "places": a["places"], "tools": [tool], "sample": [] if a["id"] == "rain" else [{"tool": "show", "input": view}]}, open(os.path.join(made_to, a["id"], "plugin.json"), "w"), ensure_ascii=False)
    sys.exit()
answer.card, answer.until, answer.wants = None, 0, None

if os.path.exists(path): os.unlink(path)
s = socket.socket(socket.AF_UNIX); s.bind(path); s.listen(16)
while True:
    c, _ = s.accept(); d = b""
    while not d.endswith(b"\n"):
        x = c.recv(65536)
        if not x: break
        d += x
    try: c.sendall(json.dumps(answer(json.loads(d))).encode() + b"\n")
    except Exception as e: say("ERROR", repr(e))
    c.close()
