// Sun on the roof: an oracle that reads the inverter tells what each hour made. The program adds it up, compares it with yesterday at the same hour, and draws the day
import { J, K, read } from "./json"
export function alloc(n: i32): usize { return heap.alloc(n) }
export function call(p: usize, n: i32): u64 {
  const b = String.UTF8.encode(answer(read(String.UTF8.decodeUnsafe(p, n))).text())
  return (u64(changetype<usize>(b)) << 32) | b.byteLength
}

/// 18.4 as "18.4", 0.0 as "0"
function said(n: f64): string { const t = Math.round(n * 10), whole = <i64>Math.floor(Math.abs(t) / 10), rest = <i64>(Math.abs(t) % 10); return whole.toString() + (rest ? "." + rest.toString() : "") }
/// only numbers that can be true, and not more hours than a day has
function hours(x: J): J { const all = J.list(); for (let i = 0; i < min(x.all.length, 24); i++) all.all.push(J.num(max(0, x.all[i].n))); return all }
function sum(x: J, most: i32): f64 { let s: f64 = 0; for (let i = 0; i < min(x.all.length, most); i++) s += x.all[i].n; return s }

function answer(q: J): J {
  const th = q.at("lang").s == "th", kept = q.at("store"), today = <i32>Math.floor((q.at("now").n + q.at("zone").n * 60) / 86400)
  if (q.at("call").s == "tool") {
    const x = q.at("input"), h = hours(x.at("hours")), day = today - <i32>max(0, x.at("ago").n), first = x.at("first").k == K.Num ? x.at("first").n : 6
    if (h.all.length == 0) return J.obj().put("no", "hours: at least one")
    const store = J.obj()
    // (two weeks are enough to compare with)
    for (let i = 0; i < kept.names.length; i++) if (<i32>parseInt(kept.names[i]) > today - 14) store.set(kept.names[i], kept.all[i])
    store.set(day.toString(), J.obj().set("hours", h).set("expected", hours(x.at("expected"))).set("first", J.num(first)))
    let best = 0
    for (let i = 0; i < h.all.length; i++) if (h.all[i].n > h.all[best].n) best = i
    const a = J.obj().set("out", J.obj().set("kwh", J.num(Math.round(sum(h, 24) * 10) / 10))).set("store", store)
    return day == today && best < h.all.length - 1 ? a.put("say", (th ? "ชั่วโมงที่ดีสุดวันนี้: " : "Best hour today: ") + (first + best).toString().split(".")[0] + ":00") : a
  }
  const d = kept.at(today.toString()), h = d.at("hours"), n = h.all.length
  if (n == 0) return J.obj().set("view", new J())
  const big = J.obj().put("part", "big").put("value", said(sum(h, 24))).put("unit", "kWh").put("about", th ? "วันนี้" : "so far today"), was = kept.at((today - 1).toString())
  if (was.k == K.Obj) {
    const more = Math.round((sum(h, 24) - sum(was.at("hours"), n)) * 10) / 10
    big.put("change", (more < 0 ? "−" : "+") + said(more) + (th ? " จากเมื่อวาน" : " on yesterday")).set("good", good(more >= 0))
  }
  const all = J.list(), rest = d.at("expected"), first = <i32>d.at("first").n, whole = n + rest.all.length
  let top: f64 = 0.5
  for (let i = 0; i < whole; i++) {
    const v = i < n ? h.all[i] : rest.all[i - n], hour = (first + i).toString()
    top = max(top, v.n)
    all.all.push(J.obj().set("value", v).put("about", i == n - 1 ? hour + ":00" : hour))
  }
  if (whole < 2) return J.obj().set("view", J.obj().set("parts", J.list([big])))
  return J.obj().set("view", J.obj().set("parts", J.list([big, J.obj().put("part", "chart").put("look", "bars").put("ink", "works").set("low", J.num(0)).set("top", J.num(top)).set("now", J.num(n - 1)).set("all", all)])))
}
function good(b: bool): J { const j = new J(); j.k = K.Bool; j.b = b; return j }
