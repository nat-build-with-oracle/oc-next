// Remind me: this one, in ten minutes, in an hour, when it has finished. It only wishes for it. The app keeps the list and has the clock, and nothing runs here while nobody looks.
import { J, K, read } from "./json"
export function alloc(n: i32): usize { return heap.alloc(n) }
export function call(p: usize, n: i32): u64 {
  const b = String.UTF8.encode(answer(read(String.UTF8.decodeUnsafe(p, n))).text())
  return (u64(changetype<usize>(b)) << 32) | b.byteLength
}

/// "10:41" of the person's day
function clock(t: f64, q: J): string {
  const m = <i32>(Math.floor(t / 60 + q.at("zone").n) % 1440)
  return (m / 60).toString().padStart(2, "0") + ":" + (m % 60).toString().padStart(2, "0")
}
function answer(q: J): J {
  const th = q.at("lang").s == "th", now = q.at("now").n, set = q.at("remind"), isSet = set.k == K.Obj, at = set.at("at"), isTime = at.k == K.Num, isDue = set.at("due").b
  if (q.at("call").s == "press") {
    const what = q.at("press").s, wish = J.obj()
    if (what == "in") wish.set("in", J.num(parseFloat(q.at("value").s)))
    else if (what == "finished") wish.put("when", "finished")
    return J.obj().set("do", J.list([J.obj().set("remind", what == "none" ? new J() : wish)]))
  }
  const then = isDue ? (th ? "ถึงเวลาแล้ว" : "now") : isTime ? clock(at.n, q) : th ? "เมื่อเสร็จ" : "when done"
  if (q.at("size").s == "row") return J.obj().set("view", isSet ? J.obj().put("value", then).put("ink", isDue ? "accent" : "second") : new J())
  // (not allowed: the words of the app say so when something is pressed)
  const rows: J[] = [
    line(th ? "อีก 10 นาที" : "In 10 minutes", "clock", clock(now + 600, q), "in", "600"),
    line(th ? "อีก 1 ชั่วโมง" : "In an hour", "clock", clock(now + 3600, q), "in", "3600"),
    line(th ? "เมื่อทำเสร็จ" : "When it has finished", "checkmark.circle", "", "finished", "")]
  if (isSet) rows.push(line(th ? "เอาออก" : "Take it away", "bell.slash", "", "none", ""))
  const words = !isSet ? (th ? "ถึงเวลาแล้วมันจะมายืนหน้าสุด พร้อมกระดิ่ง" : "It then stands first at work, with a bell.")
    : isDue ? (th ? "ถึงเวลาที่คุณขอไว้แล้ว" : "It is time: you asked for it.")
    : isTime ? (th ? "ตั้งไว้ " + then : "It is set for " + then + ".") : th ? "จะเตือนเมื่อมันทำเสร็จ" : "You will see it when it has finished."
  return J.obj().set("view", J.obj().set("parts", J.list([J.obj().put("part", "rows").set("all", J.list(rows)), J.obj().put("part", "text").put("look", "small").put("text", words)])))
}
function line(title: string, icon: string, value: string, press: string, v: string): J {
  const r = J.obj().put("title", title).put("icon", icon).set("button", J.obj().put("press", press).put("value", v))
  return value == "" ? r : r.put("value", value)
}
