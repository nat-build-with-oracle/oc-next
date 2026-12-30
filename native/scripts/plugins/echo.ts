// For the checks: gives back all it was told, keeps it, and wishes for notes
import { J, read } from "./json"
export function alloc(n: i32): usize { return heap.alloc(n) }
export function call(p: usize, n: i32): u64 {
  const b = String.UTF8.encode(answer(read(String.UTF8.decodeUnsafe(p, n))).text())
  return (u64(changetype<usize>(b)) << 32) | b.byteLength
}
function answer(q: J): J {
  const call = q.at("call").s
  if (call == "tool" && q.at("tool").s == "crash") { const none: i32[] = []; return J.num(none[q.at("now").n as i32]) }
  // (n million rounds of nothing)
  if (call == "tool" && q.at("tool").s == "work") { const n = <i32>q.at("input").at("n").n * 1000000; let x = 1; for (let i = 0; i < n; i++) x = x * 31 + i; return J.obj().set("out", J.num(x)) }
  if (call == "tool") return q.at("tool").s == "keep" ? J.obj().set("out", J.str("kept")).set("store", q) : J.obj().set("out", q)
  if (call == "press") {
    const all = J.list([J.obj().put("note", "pressed " + q.at("press").s + " " + q.at("value").s), J.obj().put("open", "https://example.com")])
    for (let i = 0; i < 5; i++) all.all.push(J.obj().put("note", "more"))
    return J.obj().set("do", all).set("store", J.obj().set("press", q.at("press")).set("value", q.at("value")))
  }
  const buttons = J.list([J.obj().put("words", "Go").put("press", "go"), J.obj().put("words", "Five").put("press", "more").set("value", J.num(5)), J.obj().put("words", "At").put("press", "at").put("ask", "time"), J.obj().put("words", "Say").put("press", "say").put("value", q.at("lang").s)])
  return J.obj().set("view", J.obj().set("parts", J.list([J.obj().put("part", "text").put("text", "clock " + q.at("clock").s + " zone " + q.at("zone").text()), J.obj().put("part", "buttons").set("all", buttons)])))
}
