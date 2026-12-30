// On its way: whoever deploys says at each step how it goes. The tile has the newest one and its way; the page has all of them, and there one presses away what one has seen
import { J, K, read } from "./json"
export function alloc(n: i32): usize { return heap.alloc(n) }
export function call(p: usize, n: i32): u64 {
  const b = String.UTF8.encode(answer(read(String.UTF8.decodeUnsafe(p, n))).text())
  return (u64(changetype<usize>(b)) << 32) | b.byteLength
}

let th = false, q = new J()
function say(t: string, e: string): string { return th ? t : e }
function cut(s: string, most: i32): string { return s.length <= most ? s : s.substr(0, most - 1).trim() + "…" }
/// all but one of them
function without(known: J, app: string): J {
  const left = J.list()
  for (let i = 0; i < known.all.length; i++) if (known.all[i].at("app").s != app) left.all.push(known.all[i])
  return left
}
function find(known: J, app: string): J { for (let i = 0; i < known.all.length; i++) if (known.all[i].at("app").s == app) return known.all[i]; return new J() }
function failed(known: J): i32 { let n = 0; for (let i = 0; i < known.all.length; i++) if (known.all[i].at("state").s == "failed") n++; return n }
/// "13:20", and "Fri 13:20" when that is not today
function when(t: f64): string {
  const zone = q.at("zone").n * 60, at = t + zone, m = <i32>Math.floor(at / 60) % 1440, day = Math.floor(at / 86400)
  const clock = (m / 60).toString().padStart(2, "0") + ":" + (m % 60).toString().padStart(2, "0")
  if (day == Math.floor((q.at("now").n + zone) / 86400)) return clock
  return say("อา. จ. อ. พ. พฤ. ศ. ส.", "Sun Mon Tue Wed Thu Fri Sat").split(" ")[<i32>((day + 4) % 7)] + " " + clock
}

/// its way. Whoever deploys names the steps once; without any we know only that it began, that it goes on, and that it is live at the end
function way(d: J): J {
  const s = d.at("state").s, steps = d.at("steps").all, at = d.at("step").s, all = J.list(), names: string[] = []
  let now = 1
  if (steps.length > 1) {
    now = 0
    for (let i = 0; i < steps.length; i++) { names.push(steps[i].s); if (steps[i].s == at) now = i }
  } else { names.push(say("เริ่ม", "Start")); names.push(at != "" ? at : say("กำลังปล่อย", "On its way")); names.push(say("ใช้จริง", "Live")) }
  for (let i = 0; i < names.length; i++) all.all.push(J.obj().put("title", cut(names[i], 14)).put("state", s == "ok" || i < now ? "done" : i > now ? "next" : s == "failed" ? "no" : "now"))
  const t = when(d.at("since").n), about = d.at("about").s
  const sub = s == "ok" ? say("ใช้จริง ", "live ") + t : s == "failed" ? (about != "" ? cut(about, 28) : say("ล้ม ", "failed ") + t) : say("เริ่ม ", "since ") + when(d.at("began").k == K.Num ? d.at("began").n : d.at("since").n)
  return J.obj().put("part", "steps").put("title", cut(d.at("app").s, 28)).put("sub", sub).set("all", all)
}
function icon(o: J, s: string): J { return o.put("icon", s == "failed" ? "xmark.octagon" : s == "ok" ? "checkmark.circle" : "arrow.triangle.2.circlepath").put("ink", s == "failed" ? "danger" : s == "ok" ? "done" : "works") }

function tile(known: J): J {
  const parts = J.list([way(known.all[0])]), rows = J.list()
  for (let i = 1; i < min(known.all.length, 6); i++) {
    const d = known.all[i], r = icon(J.obj().put("title", d.at("app").s), d.at("state").s).set("since", d.at("since"))
    if (d.at("about").s != "") r.put("sub", d.at("about").s)
    rows.all.push(r)
  }
  if (rows.all.length) parts.all.push(J.obj().put("part", "rows").set("all", rows))
  return J.obj().set("parts", parts)
}
function page(known: J): J {
  const parts = J.list(), rows = J.list(), bad = failed(known)
  let live = 0, goes = 0, told = false                            // told: somebody said more about one that has arrived
  for (let i = 0; i < known.all.length; i++) { const s = known.all[i].at("state").s; if (s == "ok") live++; else if (s == "running") goes++; if (s != "running" && known.all[i].at("about").s != "") told = true }
  if (goes) parts.all.push(J.obj().put("part", "section").put("title", say("ตอนนี้", "Now")).set("count", J.num(goes)))
  for (let i = 0; i < known.all.length; i++) if (known.all[i].at("state").s == "running" && parts.all.length < 9) parts.all.push(way(known.all[i]))
  for (let i = 0; i < known.all.length; i++) {
    const d = known.all[i], s = d.at("state").s
    if (s == "running") continue
    const cells = J.list([d.at("app"), J.str(s == "ok" ? say("ใช้จริง", "live") : say("ล้ม", "failed") + (d.at("step").s == "" ? "" : ": " + d.at("step").s))])
    if (told) cells.all.push(d.at("about"))
    cells.all.push(J.obj().set("since", d.at("since")))
    const l = icon(J.obj(), s).set("cells", cells)
    rows.all.push(l.set("button", J.obj().put("words", say("เห็นแล้ว", "Seen")).put("press", "forget").set("value", d.at("app"))))
  }
  if (rows.all.length) {
    parts.all.push(J.obj().put("part", "section").put("title", say("ถึงแล้ว", "Arrived")).set("count", J.num(rows.all.length)))
    const columns = J.list([J.str(say("งาน", "What")), J.str(say("เป็นอย่างไร", "How it went"))])
    if (told) columns.all.push(J.str(say("รายละเอียด", "More")))
    columns.all.push(J.str(say("เมื่อ", "Ago")))
    parts.all.push(J.obj().put("part", "table").set("columns", columns).set("all", rows))
  }
  const head = J.obj().put("value", (goes ? goes : live).toString()).put("about", goes ? say("กำลังปล่อย", "on its way") : say("ใช้จริงแล้ว", "live"))
  if (bad) head.put("sub", bad.toString() + say(" อันล้ม", " failed")).put("ink", "danger"); else head.put("sub", say("ไม่มีอันไหนล้ม", "nothing failed"))
  return J.obj().set("head", head).set("parts", parts)
}

function answer(input: J): J {
  q = input
  th = q.at("lang").s == "th"
  const call = q.at("call").s, known = q.at("store").k == K.List ? q.at("store") : J.list()
  if (call == "tool" && q.at("tool").s == "list") return J.obj().set("out", known)
  if (call == "tool") {
    const x = q.at("input"), app = cut(x.at("app").s.trim(), 40), s = x.at("state").s, now = q.at("now").n - max(0, x.at("ago").n) * 60
    if (app == "") return J.obj().put("no", "which app?")
    const was = find(known, app), d = J.obj().put("app", app).put("state", s).put("about", cut(x.at("about").s.trim(), 200)), given = x.at("steps").all, steps = J.list()
    for (let i = 0; i < min(given.length, 6); i++) if (given[i].s.trim() != "") steps.all.push(J.str(cut(given[i].s.trim(), 40)))
    d.set("steps", steps.all.length > 1 ? steps : was.at("steps").k == K.List ? was.at("steps") : J.list())
    const step = cut(x.at("step").s.trim(), 40)
    d.put("step", step != "" ? step : s == "failed" ? was.at("step").s : "")
    // (it began when it was first said to run)
    d.set("since", J.num(now)).set("began", was.at("state").s == "running" && was.at("began").k == K.Num ? was.at("began") : J.num(now))
    if (step != "" && d.at("steps").all.length > 1) {
      let isThere = false
      for (let i = 0; i < d.at("steps").all.length; i++) if (d.at("steps").all[i].s == step) isThere = true
      if (!isThere) return J.obj().put("no", "step: \"" + step + "\" is none of its steps; send steps with it once more")
    }
    const all = without(known, app)
    all.all.unshift(d)
    while (all.all.length > 30) all.all.pop()
    const words = app + (s == "ok" ? say(" ใช้จริงแล้ว", " is live") : s == "failed" ? say(" ล้ม", " failed") + (d.at("step").s == "" ? "" : say("ที่ ", " at ") + d.at("step").s) : step == "" ? say(" เริ่มปล่อย", " is on its way") : ": " + step)
    return J.obj().set("out", J.obj().set("known", J.num(all.all.length))).set("store", all).put("say", cut(words, 48)).set("badge", J.num(failed(all)))
  }
  if (call == "press") { const left = without(known, q.at("value").s); return J.obj().set("store", left).set("badge", J.num(failed(left))) }
  if (known.all.length == 0) return J.obj().set("view", new J())   // nothing to show
  return J.obj().set("view", q.at("place").s == "page" ? page(known) : tile(known))
}
