// Waits longest: the oracle that has waited longest for the person, and since when. A press on its face opens it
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

function answer(q: J): J {
  const call = q.at("call").s, th = q.at("lang").s == "th"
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
  const parts = J.list()
  if (waits.length == 0) parts.all.push(J.obj().put("part", "text").put("look", "title").put("text", th ? "ไม่มีใครรอคุณ" : "Nobody waits for you"))
  else {
    // (where nobody knows since when, it is how many)
    const w = waits[0], big = J.obj().put("part", "big").put("ink", "needs"), more = waits.length - 1
    if (w.at("since").k == K.Num) {
      big.set("since", w.at("since"))
      if (more) big.put("about", th ? "อีก " + more.toString() + " ตัวก็รอ" : more == 1 ? "1 more waits" : more.toString() + " more wait")
    } else big.set("value", J.num(waits.length)).put("unit", th ? "รอคุณ" : more ? "wait" : "waits")
    parts.all.push(big)
    parts.all.push(J.obj().put("part", "faces").set("all", J.list([J.obj().set("agent", w.at("id")).put("ink", "needs").set("sub", w.at("computer"))])))
  }
  parts.all.push(J.obj().put("part", "numbers").set("all", J.list([figure(are("working"), th ? "กำลังทำ" : "at work").put("ink", "works"), figure(are("finished"), th ? "เสร็จแล้ว" : "finished")])))
  return J.obj().set("view", J.obj().set("parts", parts))
}
