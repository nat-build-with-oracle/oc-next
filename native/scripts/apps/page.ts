// One program for every app that one.py makes up: it shows what it was told. So a page can be looked at through the real Oracle One and its door, on a device too
import { J, K, read } from "./json"
export function alloc(n: i32): usize { return heap.alloc(n) }
export function call(p: usize, n: i32): u64 {
  const b = String.UTF8.encode(answer(read(String.UTF8.decodeUnsafe(p, n))).text())
  return (u64(changetype<usize>(b)) << 32) | b.byteLength
}
function answer(q: J): J {
  const what = q.at("call").s, store = q.at("store")
  if (what == "tool") return J.obj().put("out", "shown").set("store", q.at("input"))
  if (what == "press") return J.obj()
  return J.obj().set("view", store.k == K.Obj ? store.at(q.at("place").s) : new J())
}
