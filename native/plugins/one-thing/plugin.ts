// One thing: an open note of the person and 25 minutes for it; without the notes the 25 minutes alone. Only the person's own press begins it. It does not ring: at the end the ring is empty, and it says so
import { J, K, read } from "./json"
export function alloc(n: i32): usize { return heap.alloc(n) }
export function call(p: usize, n: i32): u64 {
  const b = String.UTF8.encode(answer(read(String.UTF8.decodeUnsafe(p, n))).text())
  return (u64(changetype<usize>(b)) << 32) | b.byteLength
}

const long: f64 = 25 * 60
let th = false, q = new J()
function say(t: string, e: string): string { return th ? t : e }
function text(s: string, look: string = "title"): J { return J.obj().put("part", "text").put("look", look).put("text", s.length > 90 ? s.substr(0, 89) + "…" : s) }
function button(words: string, press: string, isFirst: bool = false): J { return J.obj().put("words", words).put("press", press).put("look", isFirst ? "primary" : "quiet") }
function buttons(all: J[]): J { return J.obj().put("part", "buttons").set("all", J.list(all)) }
function day(t: f64): i32 { return <i32>Math.floor((t + q.at("zone").n * 60) / 86400) }

/// what was done on each day: { "20816": 3 }, only of the last two weeks
function done(kept: J): J {
  const days = J.obj(), was = kept.at("days"), today = day(q.at("now").n), until = kept.at("until").n
  for (let i = 0; i < was.names.length; i++) if (<i32>parseInt(was.names[i]) > today - 14) days.set(was.names[i], was.all[i])
  // (one that came to its end counts on the day it did)
  if (until > 0 && until <= q.at("now").n && day(until) > today - 14) { const d = day(until).toString(); days.set(d, J.num(days.at(d).n + 1)) }
  return days
}
function squares(kept: J): J[] {
  const days = done(kept), today = day(q.at("now").n), all = J.list()
  if (days.names.length == 0) return []
  for (let i = 13; i >= 0; i--) all.all.push(J.obj().set("value", J.num(days.at((today - i).toString()).n)))
  return [J.obj().put("part", "chart").put("look", "squares").put("ink", "accent").set("top", J.num(4)).set("all", all)]
}

function answer(input: J): J {
  q = input
  th = q.at("lang").s == "th"
  const kept = q.at("store"), now = q.at("now").n, may = q.at("tasks").k == K.List, tasks = may ? q.at("tasks").all : [], until = kept.at("until").n
  // the one that was picked, for as long as it is open
  let at = 0
  for (let i = 0; i < tasks.length; i++) if (tasks[i].at("id").s == kept.at("pick").s) at = i
  if (q.at("call").s == "press") {
    const p = q.at("press").s, next = J.obj().set("days", done(kept)).set("pick", kept.at("pick"))
    if (p == "next" && tasks.length) next.set("pick", tasks[(at + 1) % tasks.length].at("id"))
    if (p == "start" && tasks.length) next.set("pick", tasks[at].at("id")).set("text", tasks[at].at("text"))
    if (p == "start" && (tasks.length || !may)) next.set("from", J.num(now)).set("until", J.num(now + long))
    return J.obj().set("store", next)
  }
  let parts: J[]
  if (until > now && q.at("size").s == "small") {                  // there is no room for a ring and a button
    parts = [J.obj().put("part", "big").set("until", kept.at("until")).put("ink", "accent"), buttons([button(say("หยุด", "Stop"), "stop")])]
  } else if (until > now) {
    parts = [J.obj().put("part", "ring").set("all", J.list([J.obj().set("from", kept.at("from")).set("until", kept.at("until")).put("ink", "accent")]))]
    if (kept.at("text").s != "") parts.push(text(kept.at("text").s))
    parts.push(buttons([button(say("หยุด", "Stop"), "stop")]))
  } else if (until > 0) {
    parts = [text(say("ครบ 25 นาทีแล้ว", "25 minutes are over")), buttons([button(say("ต่ออีก 25", "25 more"), "start", true), button(say("พอแล้ว", "Enough"), "stop")])]
    if (kept.at("text").s != "") parts.push(text(kept.at("text").s, "small"))
  } else if (!may) {                                               // it sees no note, and is a good clock all the same
    parts = [text(say("25 นาที กับเรื่องเดียว", "25 minutes for one thing")), buttons([button(say("เริ่ม 25 นาที", "25 min"), "start", true)]), text(say("กดแผ่นนี้ ให้มันหยิบโน้ตของคุณ", "Press the tile to let it take a note"), "small")]
  } else if (tasks.length == 0) {
    parts = [text(say("ไม่มีโน้ตค้างอยู่", "No note is open"))]
  } else {
    const b = [button(say("เริ่ม 25 นาที", "25 min"), "start", true)]
    if (tasks.length > 1) b.push(button(say("อันอื่น", "Another"), "next"))
    parts = [text(tasks[at].at("text").s), buttons(b)]
  }
  return J.obj().set("view", J.obj().set("parts", J.list(parts.concat(squares(kept)))))
}
