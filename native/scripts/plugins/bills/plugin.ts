// For the checks and the pictures of the card: one with a page, a tile, a number on its icon, and a sample
import { J, K, read } from "./json"
export function alloc(n: i32): usize { return heap.alloc(n) }
export function call(p: usize, n: i32): u64 {
  const b = String.UTF8.encode(answer(read(String.UTF8.decodeUnsafe(p, n))).text())
  return (u64(changetype<usize>(b)) << 32) | b.byteLength
}
function without(all: J, bill: string): J { const l = J.list(); for (let i = 0; i < all.all.length; i++) if (all.all[i].at("bill").s != bill) l.all.push(all.all[i]); return l }
function comma(n: f64): string { const s = (<i64>n).toString(); return s.length > 3 ? s.slice(0, -3) + "," + s.slice(-3) : s }
function kept(all: J): J { return J.obj().set("out", J.obj().set("bills", J.num(all.all.length))).set("store", all).set("badge", J.num(all.all.length)) }
function part(name: string): J { return J.obj().put("part", name) }

function answer(q: J): J {
  const call = q.at("call").s, th = q.at("lang").s == "th", all = q.at("store").k == K.List ? q.at("store") : J.list(), now = q.at("now").n
  if (call == "press") return J.obj().set("store", without(all, q.at("value").s))
  if (call == "tool") {
    const x = q.at("input"), left = without(all, x.at("bill").s)
    if (q.at("tool").s == "add") left.all.unshift(x.set("until", J.num(now + x.at("days").n * 86400 + 3600)))
    return kept(left)
  }
  if (all.all.length == 0) return J.obj().set("view", new J())
  const first = all.all.slice(0).sort((a, b) => a.at("until").n < b.at("until").n ? -1 : 1)
  let sum: f64 = 0; const lines = J.list()
  for (let i = 0; i < first.length; i++) {
    const b = first[i], due = J.obj().set("until", b.at("until")), soon = b.at("until").n < now + 3 * 86400
    if (soon) due.put("ink", "needs")
    sum += b.at("baht").n
    lines.all.push(J.obj().put("icon", b.at("icon").s == "" ? "doc" : b.at("icon").s).put("ink", soon ? "needs" : "second").set("cells", J.list([b.at("bill"), J.str(b.at("for").s), due, b.at("baht")])).set("button", J.obj().put("words", th ? "จ่ายแล้ว" : "Paid").put("press", "paid").set("value", b.at("bill"))))
  }
  const about = th ? "บาทต้องจ่าย" : "baht to pay", days = <i32>((first[0].at("until").n - now) / 86400), sub = th ? "อันแรกอีก " + days.toString() + " วัน" : "the first in " + days.toString() + " days"
  if (q.at("place").s == "tile") return J.obj().set("view", J.obj().set("parts", J.list([part("big").put("value", comma(sum)).put("about", about), part("text").put("text", sub).put("look", "small").put("ink", "needs")])))
  const columns = th ? ["บิล", "ของ", "ภายใน", "บาท"] : ["Bill", "For", "Due in", "Baht"], names = J.list()
  for (let i = 0; i < 4; i++) names.all.push(J.str(columns[i]))
  return J.obj().set("view", J.obj().set("head", J.obj().put("value", comma(sum)).put("about", about).put("sub", sub).put("ink", "needs")).set("parts", J.list([
    part("section").put("title", th ? "ต้องจ่าย" : "To pay").set("count", J.num(first.length)), part("table").set("columns", names).set("sort", J.num(2)).set("all", lines)])))
}
