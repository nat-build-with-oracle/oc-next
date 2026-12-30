// What is left: of the week, and of the five hours. The status line of Claude Code hands over its rate_limits as they are: used_percentage is what is used, so left is 100 less it
import { J, K, read } from "./json"
export function alloc(n: i32): usize { return heap.alloc(n) }
export function call(p: usize, n: i32): u64 {
  const b = String.UTF8.encode(answer(read(String.UTF8.decodeUnsafe(p, n))).text())
  return (u64(changetype<usize>(b)) << 32) | b.byteLength
}

let th = false, q = new J()
function say(t: string, e: string): string { return th ? t : e }
/// "09:00", and "Sat 09:00" when that is more than twenty hours away
function when(t: f64): string {
  const at = t + q.at("zone").n * 60, m = <i32>Math.floor(at / 60) % 1440
  const clock = (m / 60).toString().padStart(2, "0") + ":" + (m % 60).toString().padStart(2, "0")
  return t - q.at("now").n < 72000 ? clock : say("อา. จ. อ. พ. พฤ. ศ. ส.", "Sun Mon Tue Wed Thu Fri Sat").split(" ")[<i32>((Math.floor(at / 86400) + 4) % 7)] + " " + clock
}

/// No window is longer than this: one that ends later was said wrongly (in milliseconds, for example), is not taken, and what is kept of such a one counts for nothing
const mostWeek: f64 = 8 * 86400, mostFive: f64 = 6 * 3600
function sane(w: J, most: f64): J { return w.at("until").n > q.at("now").n + most ? new J() : w }
/// Many sessions tell it, each what it heard with its last answer. In the same window what is used only grows, so the largest one is the newest; and a window that is over tells nothing
function newer(was: J, x: J, most: f64): J {
  const u = x.at("used_percentage"), now = q.at("now").n
  if (u.k != K.Num) return was
  let until: f64 = x.at("resets_at").k == K.Num ? x.at("resets_at").n : x.at("resets_in").k == K.Num ? now + x.at("resets_in").n * 60 : 0
  if (until && (until <= now || until > now + most)) return was
  const used = Math.round(min(100, max(0, u.n))), old = was.at("until").n
  if (was.k == K.Obj && old > now && until) {
    if (until < old - 300) return was
    if (until < old + 300) { if (used <= was.at("used").n) return was; until = old }
  }
  return J.obj().set("used", J.num(used)).set("until", J.num(until))
}
/// nil when nobody knows it, or its time is over: then nobody knows what the new one is like
function isOpen(w: J): bool { return w.k == K.Obj && (w.at("until").n == 0 || w.at("until").n > q.at("now").n) }
function ring(w: J, ink: string, short: string, about: string): J {
  const left = 100 - w.at("used").n, p = (<i32>left).toString() + "%"
  const r = J.obj().set("value", J.num(left)).set("of", J.num(100)).put("show", p).put("short", short).put("about", about).put("ink", left < 10 ? "needs" : ink)
  if (w.at("until").n > 0) r.put("sub", (w.at("until").n - q.at("now").n < 72000 ? say("เริ่มใหม่ ", "new at ") : say("เริ่มใหม่ ", "new on ")) + when(w.at("until").n))
  return r
}

function answer(input: J): J {
  q = input
  th = q.at("lang").s == "th"
  const call = q.at("call").s, kept = q.at("store"), week = sane(kept.at("week"), mostWeek), five = sane(kept.at("five"), mostFive)
  if (call == "tool" && q.at("tool").s == "set") {
    const w = newer(week, q.at("input").at("seven_day"), mostWeek), f = newer(five, q.at("input").at("five_hour"), mostFive)
    if (w.k != K.Obj && f.k != K.Obj) return J.obj().put("no", "neither five_hour nor seven_day has a used_percentage and an end that can be (resets_at: seconds since 1970)")
    const a = J.obj().set("out", J.obj().set("ok", J.num(1))), said = 100 - w.at("used").n, left = 100 - f.at("used").n
    if (f.k == K.Obj && left <= 20 && f !== five) a.put("say", say("5 ชม. นี้เหลือ ", "Only ") + (<i32>left).toString() + say("%", "% of the 5 hours is left"))
    else if (w.k == K.Obj && said <= 20 && w !== week) a.put("say", say("สัปดาห์นี้เหลือ ", "Only ") + (<i32>said).toString() + say("%", "% of the week is left"))
    return a.set("store", J.obj().set("week", w).set("five", f))
  }
  if (call == "tool") {
    const out = J.obj()
    if (isOpen(week)) out.set("week", J.num(100 - week.at("used").n)).set("week_until", week.at("until"))
    if (isOpen(five)) out.set("five_hours", J.num(100 - five.at("used").n)).set("five_hours_until", five.at("until"))
    return out.all.length ? J.obj().set("out", out) : J.obj().put("no", "nobody has said it yet")
  }
  const all = J.list()
  if (isOpen(week)) all.all.push(ring(week, "done", say("สัปดาห์", "week"), say("ของสัปดาห์นี้", "of this week")))
  if (isOpen(five)) all.all.push(ring(five, "works", say("5 ชม.", "5 hours"), say("ของ 5 ชม.", "of 5 hours")))
  return J.obj().set("view", all.all.length ? J.obj().set("parts", J.list([J.obj().put("part", "ring").set("all", all)])) : new J())
}
