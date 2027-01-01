// Bring: another oracle comes to the one whose menu is open, into a herdr space of its own. It only writes the line (/herdr-bring NAME); the app's own button sends it, and nothing of that is
// heard here. One chooses from those the app knows; one that sleeps is not among them, so there is always a field, too.
import { J, K, read } from "./json"
export function alloc(n: i32): usize { return heap.alloc(n) }
export function call(p: usize, n: i32): u64 {
  const b = String.UTF8.encode(answer(read(String.UTF8.decodeUnsafe(p, n))).text())
  return (u64(changetype<usize>(b)) << 32) | b.byteLength
}

/// so long a choice stays, seconds; so many lines a list can have; and so long a name can be
const WHILE: f64 = 180, MOST = 40, LONGEST = 60

/// the name as the skill is told it: "Garden Gate" is garden-gate
function handle(s: string): string { return s.trim().toLowerCase().split(" ").filter((w: string) => w.length > 0).join("-") }
/// letters, digits and - _ . alone, and one of the first two in front: so nothing in it can be read as an option or as more than a name
function fits(n: string): bool {
  for (let i = 0; i < n.length; i++) { const c = n.charCodeAt(i), isPlain = (c >= 97 && c <= 122) || (c >= 48 && c <= 57); if (!isPlain && (i == 0 || (c != 45 && c != 95 && c != 46))) return false }
  return n.length > 0 && n.length <= LONGEST
}
/// of a long one only the beginning is said again
function short(s: string): string { return s.length > 40 ? s.substring(0, 40) + "…" : s }
/// what is kept for this one alone; for all of them where it may not know whose menu this is
function keep(q: J, v: J): J { return J.obj().set(q.at("oracle").k == K.Obj ? "own" : "store", v) }

class One { constructor(public name: string, public handle: string, public on: string[]) {} }
/// each oracle once, by name, with its computers. The one whose menu this is stays out
function known(q: J): One[] {
  const all = q.at("agents").all, self = handle(q.at("oracle").at("name").s), out: One[] = []
  for (let i = 0; i < all.length; i++) {
    const h = handle(all[i].at("name").s), on = all[i].at("computer").s
    if (!fits(h) || h == self) continue
    let had = -1
    for (let k = 0; k < out.length; k++) if (out[k].handle == h) had = k
    if (had < 0) out.push(new One(all[i].at("name").s, h, [on])); else if (!out[had].on.includes(on)) out[had].on.push(on)
  }
  return out.sort((a, b) => a.handle < b.handle ? -1 : a.handle > b.handle ? 1 : 0)
}

function answer(q: J): J {
  const th = q.at("lang").s == "th", now = q.at("now").n, kept = q.at("oracle").k == K.Obj ? q.at("own") : q.at("store")
  if (q.at("call").s == "press") {
    const what = q.at("press").s, v = q.at("value").s, h = handle(v)
    if (what == "list") return keep(q, new J())
    return keep(q, J.obj().set("at", q.at("now")).put(fits(h) ? "name" : "bad", fits(h) ? h : v))
  }
  // it has no word at the right of its line
  if (q.at("size").s == "row") return J.obj().set("view", new J())
  const isFresh = kept.at("at").k == K.Num && now - kept.at("at").n < WHILE, name = isFresh ? kept.at("name").s : "", bad = isFresh ? kept.at("bad").s : ""
  const parts: J[] = [], buttons: J[] = []
  if (name.length > 0) {
    parts.push(text(th ? "มาอยู่ในที่ของมันเอง พร้อมบทสนทนาเดิม" : "It comes into a space of its own, with its conversation"))
    parts.push(J.obj().put("part", "say").set("all", J.list([J.str("/herdr-bring " + name)])))
    buttons.push(J.obj().put("words", th ? "เลือกตัวอื่น" : "Choose another").put("press", "list"))
  } else {
    const all = known(q), rows: J[] = []
    for (let i = 0; i < all.length && i < MOST; i++) rows.push(J.obj().put("title", all[i].name).put("value", all[i].on[0] + (all[i].on.length > 1 ? " +" + (all[i].on.length - 1).toString() : "")).set("button", J.obj().put("press", "pick").put("value", all[i].handle)))
    if (bad.length > 0) { parts.push(text(th ? "“" + short(bad) + "” เป็นชื่อไม่ได้" : "“" + short(bad) + "” cannot be a name").put("look", "body").put("ink", "danger")); parts.push(text(th ? "ใช้ได้แค่ a-z ตัวเลข และ - _ . โดยขึ้นต้นด้วยตัวอักษรหรือตัวเลข" : "Only a-z, digits and - _ . can be in it, a letter or a digit first")) }
    else parts.push(text(th ? "ให้ใครมาที่นี่" : "Who shall come here?"))
    // (the field stands over the list: under forty lines nobody would find it)
    buttons.push(J.obj().put("words", rows.length > 0 ? (th ? "ตัวอื่น พิมพ์ชื่อ" : "Someone else, by name") : th ? "พิมพ์ชื่อ" : "Write its name").put("press", "name").put("ask", "words"))
    if (rows.length > 0) { parts.push(J.obj().put("part", "buttons").set("all", J.list(buttons))); parts.push(J.obj().put("part", "rows").set("all", J.list(rows))); return view(parts) }
  }
  parts.push(J.obj().put("part", "buttons").set("all", J.list(buttons)))
  return view(parts)
}
function view(parts: J[]): J { return J.obj().set("view", J.obj().set("parts", J.list(parts))) }
function text(words: string): J { return J.obj().put("part", "text").put("look", "small").put("text", words) }
