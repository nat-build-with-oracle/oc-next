// Bud: a new oracle out of the one whose menu is open. It only writes the line (/bud NAME); the app's own button sends it, and nothing of that is heard here. First comes the line that only
// shows what would be made, and the one that makes it stands there after one more press. So it cannot know whether the first was sent and read: the words on that press ask for it.
import { J, K, read } from "./json"
export function alloc(n: i32): usize { return heap.alloc(n) }
export function call(p: usize, n: i32): u64 {
  const b = String.UTF8.encode(answer(read(String.UTF8.decodeUnsafe(p, n))).text())
  return (u64(changetype<usize>(b)) << 32) | b.byteLength
}

/// So long a name stays, seconds; and so long the line that makes it: whoever comes back later begins with the one that only shows
const NAMED: f64 = 7200, MAKES: f64 = 180, LEAST = 2, MOST = 30

/// as it can be: small letters, a hyphen for a space, and without the -oracle that the skill puts behind it
function tidy(s: string): string {
  let t = s.trim().toLowerCase().split(" ").filter((w: string) => w.length > 0).join("-")
  return t.length > 7 && t.endsWith("-oracle") ? t.substring(0, t.length - 7) : t
}
/// of a long one only the beginning is said again
function short(s: string): string { return s.length > 40 ? s.substring(0, 40) + "…" : s }
function isLetter(c: i32): bool { return c >= 97 && c <= 122 }
/// why it cannot be a name; "" when it can. own: the one it would come out of, "" when nobody says
function wrong(n: string, own: string, th: bool): string {
  for (let i = 0; i < n.length; i++) { const c = n.charCodeAt(i); if (!isLetter(c) && !(c >= 48 && c <= 57) && c != 45) return th ? "ใช้ได้แค่ a-z ตัวเลข และขีด - เพราะจะเป็นชื่อ repo ด้วย" : "Only a-z, digits and - can be in it, because its repository is called that, too" }
  if (n.length == 0 || !isLetter(n.charCodeAt(0))) return th ? "ต้องขึ้นต้นด้วย a-z" : "It has to begin with a letter"
  if (n.endsWith("-") || n.includes("--")) return th ? "ขีด - ต้องอยู่ระหว่างตัวอักษร ทีละขีด" : "A - stands between letters, one at a time"
  if (n.length < LEAST || n.length > MOST) return th ? "ต้องยาว 2 ถึง 30 ตัวอักษร" : "It has to have 2 to 30 letters"
  if (own.length > 0 && n == tidy(own)) return th ? "ตัวนี้ชื่อนี้อยู่แล้ว" : "This one is called that already"
  return ""
}
/// what is kept for this one alone; for all of them where it may not know whose menu this is
function keep(q: J, v: J): J { return J.obj().set(q.at("oracle").k == K.Obj ? "own" : "store", v) }

function answer(q: J): J {
  const th = q.at("lang").s == "th", now = q.at("now").n, who = q.at("oracle"), knows = who.k == K.Obj, kept = knows ? q.at("own") : q.at("store")
  const isFresh = kept.at("at").k == K.Num && now - kept.at("at").n < NAMED, name = isFresh ? kept.at("name").s : "", bad = isFresh ? kept.at("bad").s : ""
  if (q.at("call").s == "press") {
    const what = q.at("press").s
    if (what == "name") {
      const typed = q.at("value").s, n = tidy(typed), isBad = wrong(n, who.at("name").s, th).length > 0
      return keep(q, J.obj().set("at", q.at("now")).put(isBad ? "bad" : "name", isBad ? typed : n))
    }
    if (name.length == 0) return J.obj()
    const next = J.obj().set("at", q.at("now")).put("name", name)
    return keep(q, what == "make" ? next.set("make", q.at("now")) : next)
  }
  // it has no word at the right of its line
  if (q.at("size").s == "row") return J.obj().set("view", new J())
  const parts: J[] = [], buttons: J[] = []
  if (name.length == 0) {
    if (bad.length > 0) { parts.push(text(th ? "“" + short(bad) + "” เป็นชื่อไม่ได้" : "“" + short(bad) + "” cannot be a name", "body").put("ink", "danger")); parts.push(text(wrong(tidy(bad), who.at("name").s, th), "small")) }
    else parts.push(text(knows ? (th ? "oracle ตัวใหม่ แตกหน่อจาก " + who.at("name").s : "A new oracle out of " + who.at("name").s) : th ? "oracle ตัวใหม่ แตกหน่อจากตัวนี้" : "A new oracle out of this one", "small"))
    buttons.push(asks(bad.length > 0 ? (th ? "ตั้งชื่อใหม่" : "Another name") : th ? "ตั้งชื่อ" : "Give it a name"))
  } else if (kept.at("make").k == K.Num && now - kept.at("make").n < MAKES) {
    parts.push(text(th ? "ทำจริง: ได้ oracle ตัวใหม่ชื่อ " + name + " พร้อม repo ของมัน" : "This makes it: a new oracle called " + name + ", with a repository of its own", "small"))
    parts.push(say("/bud " + name))
    buttons.push(press(th ? "กลับไปดูก่อน" : "Back to looking first", "look"))
  } else {
    parts.push(text(th ? "ดูก่อนว่าจะได้อะไร ยังไม่มีอะไรถูกสร้าง" : "It only shows what would be made", "small"))
    parts.push(say("/bud " + name + " --dry-run"))
    buttons.push(press(th ? "ดูแล้ว ทำจริง…" : "Seen it, make it…", "make"))
    buttons.push(asks(th ? "ชื่ออื่น" : "Another name"))
  }
  parts.push(J.obj().put("part", "buttons").set("all", J.list(buttons)))
  return J.obj().set("view", J.obj().set("parts", J.list(parts)))
}
function text(words: string, look: string): J { return J.obj().put("part", "text").put("look", look).put("text", words) }
function say(line: string): J { return J.obj().put("part", "say").set("all", J.list([J.str(line)])) }
function press(words: string, what: string): J { return J.obj().put("words", words).put("press", what) }
function asks(words: string): J { return press(words, "name").put("ask", "words") }
