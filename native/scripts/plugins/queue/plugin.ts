// Who waits longest: the oracles that wait for the person. A press on a row opens one, the button writes it down for later
import { J, K, read } from "./json"
export function alloc(n: i32): usize { return heap.alloc(n) }
export function call(p: usize, n: i32): u64 {
  const b = String.UTF8.encode(answer(read(String.UTF8.decodeUnsafe(p, n))).text())
  return (u64(changetype<usize>(b)) << 32) | b.byteLength
}

let all: J[] = []
function are(state: string): i32 { let n = 0; for (let i = 0; i < all.length; i++) if (all[i].at("state").s == state) n++; return n }
/// `since` is missing when the app does not know it: such a one stands last
function begin(a: J): f64 { return a.at("since").k == K.Num ? a.at("since").n : Infinity }
function figure(n: i32, about: string): J { return J.obj().set("value", J.num(n)).put("about", about) }
function tick(n: i32, ink: string): J { return J.obj().set("count", J.num(min(n, 60))).put("ink", ink) }

function answer(q: J): J {
  const call = q.at("call").s, th = q.at("lang").s == "th"
  if (call == "press") return J.obj().set("do", J.list([J.obj().put("note", (th ? "ตอบ " : "Answer ") + q.at("value").s)]))
  if (q.at("agents").k != K.List) {                                // not granted: the list is not there
    const words = th ? "ยังไม่ได้อนุญาตให้ดูว่าใครรอ" : "I may not see who waits yet"
    return call == "tool" ? J.obj().put("no", words) : J.obj().set("view", J.obj().set("parts", J.list([J.obj().put("part", "text").put("text", words)])))
  }
  all = q.at("agents").all
  const waits = all.filter((a) => a.at("state").s == "waiting").sort((a, b) => begin(a) < begin(b) ? -1 : begin(a) > begin(b) ? 1 : 0)
  if (call == "tool") {
    if (waits.length == 0) return J.obj().put("no", "nobody waits")
    const w = waits[0], out = J.obj().set("name", w.at("name")).set("computer", w.at("computer"))
    if (w.at("since").k == K.Num) out.set("minutes", J.num(Math.floor((q.at("now").n - w.at("since").n) / 60)))
    return J.obj().set("out", out)
  }
  if (waits.length == 0) return J.obj().set("view", new J())
  const rows = J.list(), mayNote = !q.at("without").all.some((w) => w.s == "note")
  for (let i = 0; i < waits.length; i++) {
    const a = waits[i], r = J.obj().set("agent", a.at("id"))
    if (a.at("since").k == K.Num) r.set("since", a.at("since"))
    if (mayNote) r.set("button", J.obj().put("words", th ? "จดไว้" : "Note").put("press", "note").set("value", a.at("name")))
    rows.all.push(r)
  }
  return J.obj().set("view", J.obj().set("parts", J.list([
    J.obj().put("part", "numbers").set("all", J.list([figure(waits.length, th ? "รอคุณ" : "waiting for you").put("ink", "needs"), figure(are("working"), th ? "กำลังทำ" : "at work")])),
    J.obj().put("part", "ticks").set("all", J.list([tick(waits.length, "needs"), tick(are("working"), "works"), tick(are("finished"), "done"), tick(are("free"), "free")])),
    J.obj().put("part", "rows").set("all", rows)])))
}
