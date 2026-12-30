// Deploys: agents say how a deploy went, the person sees what is out and what failed, and presses it away
import { J, K, read } from "./json"
export function alloc(n: i32): usize { return heap.alloc(n) }
export function call(p: usize, n: i32): u64 {
  const b = String.UTF8.encode(answer(read(String.UTF8.decodeUnsafe(p, n))).text())
  return (u64(changetype<usize>(b)) << 32) | b.byteLength
}

/// all but one of them
function without(known: J, app: string): J {
  const left = J.list()
  for (let i = 0; i < known.all.length; i++) if (known.all[i].at("app").s != app) left.all.push(known.all[i])
  return left
}

function answer(q: J): J {
  const call = q.at("call").s, th = q.at("lang").s == "th", known = q.at("store").k == K.List ? q.at("store") : J.list()
  if (call == "tool" && q.at("tool").s == "list") return J.obj().set("out", known)
  if (call == "tool") {
    const x = q.at("input"), app = x.at("app").s.trim()
    if (app == "") return J.obj().put("no", "which app?")
    const all = without(known, app)
    all.all.unshift(J.obj().put("app", app).put("state", x.at("state").s).put("about", x.at("about").s).set("since", q.at("now")))
    while (all.all.length > 30) all.all.pop()
    return J.obj().set("out", J.obj().set("known", J.num(all.all.length))).set("store", all)
  }
  if (call == "press") return J.obj().set("store", without(known, q.at("value").s))
  if (known.all.length == 0) return J.obj().set("view", new J())   // nothing to show: no tile
  const rows = J.list()
  for (let i = 0; i < known.all.length; i++) {
    const d = known.all[i], s = d.at("state").s, bad = s == "failed", ok = s == "ok"
    const r = J.obj().put("title", d.at("app").s).set("since", d.at("since"))
    r.put("icon", bad ? "xmark.octagon" : ok ? "checkmark.circle" : "arrow.triangle.2.circlepath").put("ink", bad ? "danger" : ok ? "done" : "works")
    if (d.at("about").s != "") r.put("sub", d.at("about").s)
    if (bad || ok) r.set("button", J.obj().put("words", th ? "เห็นแล้ว" : "Seen").put("press", "forget").put("value", d.at("app").s))
    rows.all.push(r)
  }
  return J.obj().set("view", J.obj().set("parts", J.list([J.obj().put("part", "rows").set("all", rows)])))
}
