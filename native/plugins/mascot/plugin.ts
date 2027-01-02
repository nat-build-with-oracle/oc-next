// The kittens on the screen: one that calls for whoever waits, one for each that works, or one that sleeps. Where it stands and how it moves is the app's own work (MascotMind.swift, MascotStage.swift)
import { J, K, read } from "./json"
export function alloc(n: i32): usize { return heap.alloc(n) }
export function call(p: usize, n: i32): u64 {
  const b = String.UTF8.encode(answer(read(String.UTF8.decodeUnsafe(p, n))).text())
  return (u64(changetype<usize>(b)) << 32) | b.byteLength
}

/// `since` is missing when the app does not know it: such a one stands last
function begin(a: J): f64 { return a.at("since").k == K.Num ? a.at("since").n : Infinity }
function since(a: J): f64 { return a.at("since").k == K.Num ? a.at("since").n : 0 }

function answer(q: J): J {
  if (q.at("call").s != "view") return J.obj()
  if (q.at("agents").k != K.List) return J.obj().set("view", new J())   // not granted: it has nothing to say, and stays away
  const th = q.at("lang").s == "th", all = q.at("agents").all, m = J.obj().put("part", "mascot"), parts: J[] = []
  const waits = all.filter((a) => a.at("state").s == "waiting").sort((a, b) => begin(a) < begin(b) ? -1 : begin(a) > begin(b) ? 1 : 0)
  if (waits.length > 0) {
    // (48 letters is all that a bubble holds: of a long name the beginning)
    const w = waits[0], more = waits.length - 1, name = w.at("name").s.slice(0, 24)
    const say = th ? name + " รอคุณอยู่" + (more ? " อีก " + more.toString() + " ตัวด้วย" : "") : name + " waits for you" + (more ? ", and " + more.toString() + " more" : "")
    m.put("pose", "calls").put("say", say).set("agent", w.at("id"))
    parts.push(m)
  }
  // one for each that works, three in all: those that began last. An oracle at work in several places has one
  const busy = all.filter((a) => a.at("state").s == "working").sort((a, b) => since(a) > since(b) ? -1 : since(a) < since(b) ? 1 : 0)
  const has: string[] = waits.length > 0 ? [waits[0].at("name").s] : []
  for (let i = 0; i < busy.length && parts.length < 3; i++) {
    const name = busy[i].at("name").s
    if (has.includes(name)) continue
    has.push(name)
    parts.push(J.obj().put("part", "mascot").put("pose", "works").set("agent", busy[i].at("id")))
  }
  if (parts.length == 0) parts.push(m.put("pose", "sleeps"))
  return J.obj().set("view", J.obj().set("parts", J.list(parts)))
}
