// Orbit: the computers as suns, the oracles round them. guest.swift draws its page on a Mac, out of "guest". Everywhere else, and in its tile, stand the parts: a box for each computer, and
// whoever waits first
import { J, K, read } from "./json"
export function alloc(n: i32): usize { return heap.alloc(n) }
export function call(p: usize, n: i32): u64 {
  const b = String.UTF8.encode(answer(read(String.UTF8.decodeUnsafe(p, n))).text())
  return (u64(changetype<usize>(b)) << 32) | b.byteLength
}

let all: J[] = [], th = false
const states = ["waiting", "working", "finished", "free"], inks = ["needs", "works", "done", "free"]
function say(state: i32): string { return th ? ["รอคุณ", "กำลังทำงาน", "ทำเสร็จแล้ว", "ว่างอยู่"][state] : ["waits for you", "at work", "has finished", "is free"][state] }
function are(state: i32, on: string = ""): J[] { const a: J[] = []; for (let i = 0; i < all.length; i++) if (all[i].at("state").s == states[state] && (on == "" || all[i].at("computer").s == on)) a.push(all[i]); return a }
function count(on: string): i32 { let n = 0; for (let i = 0; i < all.length; i++) if (all[i].at("computer").s == on) n++; return n }
function begin(a: J): f64 { return a.at("since").k == K.Num ? a.at("since").n : Infinity }
function first(a: J, b: J): i32 { return begin(a) < begin(b) ? -1 : begin(a) > begin(b) ? 1 : 0 }
function part(name: string): J { return J.obj().put("part", name) }
function view(parts: J): J { return J.obj().set("view", J.obj().set("parts", parts)) }

function answer(q: J): J {
  th = q.at("lang").s == "th"
  if (q.at("call").s != "view") return J.obj()
  if (q.at("agents").k != K.List) return view(J.list([part("text").put("text", th ? "ยังไม่ได้อนุญาตให้ดูว่ามี oracle ตัวไหน" : "I may not see your oracles yet")]))
  all = q.at("agents").all
  const waits = are(0).sort(first), works = are(1)
  return q.at("place").s == "tile" ? view(tile(waits, works)) : page(waits.length).set("guest", J.obj().set("now", q.at("now")).set("agents", q.at("agents")))
}
/// how many wait, else how many work; and who they are
function tile(waits: J[], works: J[]): J {
  const isAsked = waits.length > 0, n = isAsked ? waits.length : works.length, some = waits.concat(works), faces = J.list()
  const big = part("big").set("value", J.num(n)).put("about", isAsked ? (th ? "รอคุณ" : "waiting for you") : th ? "กำลังทำงาน" : "at work")
  if (n > 0) big.put("ink", isAsked ? "needs" : "works")
  for (let i = 0; i < some.length && i < 8; i++) faces.all.push(J.obj().set("agent", some[i].at("id")).set("sub", some[i].at("computer")).put("ink", i < waits.length ? "needs" : "works"))
  return faces.all.length > 0 ? J.list([big, part("faces").set("all", faces)]) : J.list([big])
}
/// the computer with most of them first
function page(waits: i32): J {
  const suns: string[] = [], parts = J.list()
  for (let i = 0; i < all.length; i++) if (suns.indexOf(all[i].at("computer").s) < 0) suns.push(all[i].at("computer").s)
  suns.sort((a, b) => count(b) != count(a) ? count(b) - count(a) : a < b ? -1 : 1)
  for (let i = 0; i < suns.length && i < 12; i++) {
    const rows = J.list()
    for (let s = 0; s < 4; s++) {
      const some = are(s, suns[i]).sort(first)
      for (let k = 0; k < some.length && rows.all.length < 40; k++) {
        const r = J.obj().set("agent", some[k].at("id")).put("title", say(s)).put("ink", inks[s])
        if (some[k].at("since").k == K.Num) r.set("since", some[k].at("since"))
        rows.all.push(r)
      }
    }
    parts.all.push(part("section").put("title", suns[i]).set("count", J.num(count(suns[i]))).set("half", yes()))
    parts.all.push(part("rows").set("all", rows))
  }
  const n = suns.length, head = J.obj().set("value", J.num(all.length)).put("about", th ? "oracle บน " + n.toString() + " เครื่อง" : (all.length == 1 ? "oracle on " : "oracles on ") + (n == 1 ? "1 computer" : n.toString() + " computers"))
  head.put("sub", waits > 0 ? (th ? waits.toString() + " ตัวรอคุณ" : waits == 1 ? "1 waits for you" : waits.toString() + " wait for you") : th ? "ไม่มีตัวไหนรอคุณ" : "nobody waits for you")
  if (waits > 0) head.put("ink", "needs")
  return J.obj().set("view", J.obj().set("head", head).set("parts", parts))
}
function yes(): J { const j = new J(); j.k = K.Bool; j.b = true; return j }
