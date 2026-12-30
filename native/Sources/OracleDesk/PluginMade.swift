/// What `desk plugin new` writes: a whole plugin that works. The same words stand at the end of `desk plugin help`
enum PluginMade {
  static func manifest() -> String { #"""
  { "api": 1,
    "name": { "th": "นับถอยหลัง", "en": "Until then" },
    "about": { "th": "เหลืออีกเท่าไรจะถึงเวลาที่ตั้งไว้", "en": "How long until a time somebody has set" },
    "icon": "timer",
    "colour": "blue",
    "size": "wide",
    "places": ["tile"],
    "tools": [
      { "name": "set", "about": "Count down to a time of the person's day",
        "input": { "type": "object", "required": ["at"], "properties": {
          "at": { "type": "string", "pattern": "^[0-2][0-9]:[0-5][0-9]$", "description": "like 21:30" }, "what": { "type": "string", "description": "what is then" } } } } ],
    "sample": [{ "tool": "set", "input": { "at": "22:45", "what": "The train" } }] }
  """# + "\n" }

  static let program = #"""
  import { J, K, read } from "./json"
  export function alloc(n: i32): usize { return heap.alloc(n) }
  export function call(p: usize, n: i32): u64 {
    const b = String.UTF8.encode(answer(read(String.UTF8.decodeUnsafe(p, n))).text())
    return (u64(changetype<usize>(b)) << 32) | b.byteLength
  }

  // "21:30" of the person's day in seconds since 1970, the next one that comes; and back
  function at(clock: string, q: J): f64 {
    const now = q.at("now").n, zone = q.at("zone").n * 60, day = Math.floor((now + zone) / 86400) * 86400 - zone
    const t = day + parseInt(clock.substr(0, 2)) * 3600 + parseInt(clock.substr(3, 2)) * 60
    return t > now ? t : t + 86400
  }
  function clock(t: f64, q: J): string {
    const m = <i32>(Math.floor(t / 60 + q.at("zone").n) % 1440)
    return (m / 60).toString().padStart(2, "0") + ":" + (m % 60).toString().padStart(2, "0")
  }

  function answer(q: J): J {
    const call = q.at("call").s, th = q.at("lang").s == "th", kept = q.at("store"), isSet = kept.k == K.Obj
    if (call == "tool") {                                           // an agent called "set", the only tool
      const x = q.at("input"), a = x.at("at").s
      if (a.length != 5 || a.charAt(2) != ":" || !(parseInt(a.substr(0, 2)) < 24 && parseInt(a.substr(3, 2)) < 60)) return J.obj().put("no", "at: a time like 21:30")
      const t = J.num(at(a, q)), what = x.at("what").s
      // say: one line that stands beside the face of whoever called, for four seconds
      return J.obj().set("out", J.obj().set("until", t)).set("store", J.obj().set("from", q.at("now")).set("until", t).put("what", what)).put("say", (what == "" ? "" : what + ", ") + a)
    }
    if (call == "press") {                                          // the person pressed "set" and picked a time, or "stop"
      if (q.at("press").s == "stop") return J.obj().set("store", new J())
      return J.obj().set("store", J.obj().set("from", q.at("now")).set("until", J.num(at(q.at("value").s, q))).put("what", kept.at("what").s))
    }
    // the view: the most important first. A small tile shows the first part, a round one its number
    const button = J.obj().put("words", th ? "ตั้งเวลา" : "Set a time").put("press", "set").put("ask", "time")
    if (!isSet) return J.obj().set("view", J.obj().set("parts", J.list([title(th ? "ยังไม่ได้ตั้งเวลา" : "No time is set"), J.obj().put("part", "buttons").set("all", J.list([button.put("look", "primary")]))])))
    button.put("value", clock(kept.at("until").n, q))              // there the clock begins
    const t = kept.at("until"), what = kept.at("what").s, ring = J.obj().set("from", kept.at("from")).set("until", t).put("ink", t.n <= q.at("now").n ? "needs" : "accent")
    return J.obj().set("view", J.obj().set("parts", J.list([
      J.obj().put("part", "ring").set("all", J.list([ring])),       // the host counts it down by itself
      title(what == "" ? (th ? "นับถอยหลัง" : "Until then") : what),
      J.obj().put("part", "text").put("look", "small").put("text", (th ? "ถึง " : "until ") + clock(t.n, q)),
      J.obj().put("part", "buttons").set("all", J.list([button, J.obj().put("words", th ? "หยุด" : "Stop").put("press", "stop")]))])))
  }
  function title(words: string): J { return J.obj().put("part", "text").put("look", "title").put("text", words) }
  """# + "\n"

  static let json = #"""
  // A small JSON reader and writer for AssemblyScript. `desk plugin new` puts it beside the plugin; it is yours to change.
  // read(text) gives a J. j.k: K.Null, K.Bool, K.Num, K.Str, K.List or K.Obj; j.b, j.n, j.s: its value; j.all: what is in a list
  // or an object; j.at("name"): a field, Null when it is not there. J.obj().put("words", "x").set("field", J.num(2)); J.list([…]);
  // J.str("x"), J.bool(true); new J() is null; j.text() is the JSON
  export enum K { Null, Bool, Num, Str, List, Obj }
  export class J {
    k: K = K.Null; b: bool = false; n: f64 = 0; s: string = ""; names: string[] = []; all: J[] = [];
    static str(s: string): J { const j = new J(); j.k = K.Str; j.s = s; return j }
    static num(n: f64): J { const j = new J(); j.k = K.Num; j.n = n; return j }
    static bool(b: bool): J { const j = new J(); j.k = K.Bool; j.b = b; return j }
    static list(a: J[] = []): J { const j = new J(); j.k = K.List; j.all = a; return j }
    static obj(): J { const j = new J(); j.k = K.Obj; return j }
    /// the value of a name; Null when it is not there
    at(name: string): J { const i = this.names.indexOf(name); return i < 0 ? new J() : this.all[i] }
    set(name: string, v: J): J { const i = this.names.indexOf(name); if (i < 0) { this.names.push(name); this.all.push(v) } else this.all[i] = v; return this }
    put(name: string, s: string): J { return this.set(name, J.str(s)) }
    text(): string {
      if (this.k == K.Null) return "null"
      if (this.k == K.Bool) return this.b ? "true" : "false"
      if (this.k == K.Num) return this.n == Math.trunc(this.n) && Math.abs(this.n) < 9e15 ? (<i64>this.n).toString() : this.n.toString()
      if (this.k == K.Str) return quote(this.s)
      let o = this.k == K.List ? "[" : "{"
      for (let i = 0; i < this.all.length; i++) { if (i) o += ","; if (this.k == K.Obj) o += quote(this.names[i]) + ":"; o += this.all[i].text() }
      return o + (this.k == K.List ? "]" : "}")
    }
  }
  function quote(s: string): string {
    const o: string[] = []; let from = 0
    for (let i = 0; i < s.length; i++) { const c = s.charCodeAt(i); if (c != 34 && c != 92 && c > 31) continue; o.push(s.substring(from, i)); from = i + 1; o.push(c == 34 ? '\\"' : c == 92 ? "\\\\" : c == 10 ? "\\n" : " ") }
    o.push(s.substring(from)); return '"' + o.join("") + '"'
  }
  let t = "", i = 0
  function skip(): void { while (i < t.length && t.charCodeAt(i) <= 32) i++ }
  function word(): string {
    // (a piece at a time, and not a letter: nothing is given back in here, so each new string costs all that came before it)
    const o: string[] = []; i++; let from = i
    while (i < t.length && t.charCodeAt(i) != 34) {
      let c = t.charCodeAt(i++)
      if (c == 92) { o.push(t.substring(from, i - 1)); c = t.charCodeAt(i++); if (c == 117) { c = <i32>parseInt(t.substr(i, 4), 16); i += 4 } else c = c == 110 ? 10 : c == 116 ? 9 : c == 114 ? 13 : c == 98 ? 8 : c == 102 ? 12 : c; o.push(String.fromCharCode(c)); from = i }
    }
    o.push(t.substring(from, i++)); return o.join("")
  }
  function value(): J {
    skip(); const c = t.charCodeAt(i), j = new J()
    if (c == 34) return J.str(word())
    if (c == 123 || c == 91) {
      j.k = c == 123 ? K.Obj : K.List; i++; skip()
      while (i < t.length && t.charCodeAt(i) != c + 2) { if (c == 123) { skip(); j.names.push(word()); skip(); i++ } j.all.push(value()); skip(); if (t.charCodeAt(i) == 44) { i++; skip() } }
      i++; return j
    }
    const a = i; while (i < t.length && ",]} \n\t\r".indexOf(t.charAt(i)) < 0) i++
    const w = t.substring(a, i)
    if (w == "true" || w == "false") { j.k = K.Bool; j.b = w == "true" } else if (w != "null") return J.num(parseFloat(w))
    return j
  }
  export function read(s: string): J { t = s; i = 0; return value() }
  """# + "\n"
}
