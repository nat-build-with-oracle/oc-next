// The kitten on the screen: which pose, a few words, and whom they are about. Where it stands and how it walks is the app's own work (MascotMind.swift, MascotStage.swift)
import { J, K, read } from "./json"
export function alloc(n: i32): usize { return heap.alloc(n) }
export function call(p: usize, n: i32): u64 {
  const b = String.UTF8.encode(answer(read(String.UTF8.decodeUnsafe(p, n))).text())
  return (u64(changetype<usize>(b)) << 32) | b.byteLength
}

/// `since` is missing when the app does not know it: such a one stands last
function begin(a: J): f64 { return a.at("since").k == K.Num ? a.at("since").n : Infinity }

function answer(q: J): J {
  if (q.at("call").s != "view") return J.obj()
  if (q.at("agents").k != K.List) return J.obj().set("view", new J())   // not granted: it has nothing to say, and stays away
  const th = q.at("lang").s == "th", all = q.at("agents").all, m = J.obj().put("part", "mascot")
  const waits = all.filter((a) => a.at("state").s == "waiting").sort((a, b) => begin(a) < begin(b) ? -1 : begin(a) > begin(b) ? 1 : 0)
  if (waits.length > 0) {
    // (48 letters is all that a bubble holds: of a long name the beginning)
    const w = waits[0], more = waits.length - 1, name = w.at("name").s.slice(0, 24)
    const say = th ? name + " รอคุณอยู่" + (more ? " อีก " + more.toString() + " ตัวด้วย" : "") : name + " waits for you" + (more ? ", and " + more.toString() + " more" : "")
    m.put("pose", "calls").put("say", say).set("agent", w.at("id"))
  } else m.put("pose", all.some((a) => a.at("state").s == "working") ? "works" : "sleeps")
  return J.obj().set("view", J.obj().set("parts", J.list([m])))
}
