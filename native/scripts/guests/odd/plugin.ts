// for scripts/guests.sh: hands its guest the last thing it was told to do, and keeps what the guest says
import { J, K, read } from "./json"
export function alloc(n: i32): usize { return heap.alloc(n) }
export function call(p: usize, n: i32): u64 {
  const b = String.UTF8.encode(answer(read(String.UTF8.decodeUnsafe(p, n))).text())
  return (u64(changetype<usize>(b)) << 32) | b.byteLength
}
function answer(q: J): J {
  const kept = q.at("store").k == K.Obj ? q.at("store") : J.obj()
  if (q.at("call").s == "press") {
    if (q.at("press").s == "say") kept.put("said", kept.at("said").s + q.at("value").s + "; "); else kept.set("do", q.at("value"))
    return J.obj().set("store", kept)
  }
  const text = J.obj().put("part", "text").put("text", "the plain form")
  const given = J.obj().put("do", kept.at("do").s), agents = q.at("agents")
  if (agents.k == K.List && agents.all.length > 0) given.put("agent", agents.all[0].at("id").s)
  return J.obj().set("guest", given).set("presses", J.list([J.str("do"), J.str("say")])).set("view", J.obj().set("parts", J.list([text])))
}
