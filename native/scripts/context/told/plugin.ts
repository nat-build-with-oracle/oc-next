// For scripts/context.sh: it shows everything it is told, keeps one press for each oracle, and offers words in every way there is
import { J, K, read } from "./json"
export function alloc(n: i32): usize { return heap.alloc(n) }
export function call(p: usize, n: i32): u64 {
  const b = String.UTF8.encode(answer(read(String.UTF8.decodeUnsafe(p, n))).text())
  return (u64(changetype<usize>(b)) << 32) | b.byteLength
}
function answer(q: J): J {
  if (q.at("call").s == "tool") return J.obj().put("out", "heard").set("store", J.obj().set("n", J.num(q.at("store").at("n").n + 1)))
  const o = q.at("oracle"), own = q.at("own").at("n").n
  if (q.at("call").s == "press") return J.obj().set("own", J.obj().set("n", J.num(own + 1))).set("do", J.list([J.obj().set("remind", J.obj().set("in", J.num(600)))]))
  if (q.at("size").s == "row") return J.obj().set("view", J.obj().put("value", o.at("name").s + " " + J.num(own).text()).put("ink", "done"))
  const names: string[] = []
  for (let i = 0; i < q.names.length; i++) names.push(q.names[i])
  names.sort()
  let long = ""
  for (let i = 0; i < 60; i++) long += "ten letters"
  return J.obj().set("view", J.obj().set("parts", J.list([
    J.obj().put("part", "text").put("text", "TOLD " + names.join(" ")),
    J.obj().put("part", "text").put("text", "ORACLE " + o.text()),
    J.obj().put("part", "text").put("text", "OWN " + J.num(own).text()),
    J.obj().put("part", "say").set("all", J.list([J.str("Two lines:\n  the second one, “quoted” $(not run)"), J.str(long), J.str("!ls ~")])),
    J.obj().put("part", "buttons").set("all", J.list([J.obj().put("words", "Count here").put("press", "count")]))])))
}
