import AppKit
@testable import OracleCore
import OracleKit
@testable import OracleShare

// One side of a share as a process of its own, for scripts/share.sh and for the views of the other side. The chat is made up, everything between the two is real: doors, server, WebKit.
//   ShareTry --host [--pace 0.02]      OC_NEXT_SHARE names the server
// prints  LINK address · TYPED (the figures; every line stands with its time on standard error) · KNOCKS n · HERE direct|server · AWAY · CUTOFF · REACHES (the server) · SUGGESTS id words · RESTS · OVER why
// takes   say WORDS (the person) · answer WORDS (the oracle) · many N · long KB · code 123456 · send ID|last · drop ID|last · pause · goon · free · stop · vanish (the app is killed)

/// every line on standard output, and with its time on standard error
@MainActor func tell(_ s: String) { print(s); FileHandle.standardError.write(Data(String(format: "%.3f %@\n", Date.now.timeIntervalSince1970, s).utf8)) }
/// tells what is new of something, once
@MainActor final class Last { private var was: [String: String] = [:]; func tells(_ what: String, _ now: String, _ f: (String) -> String?) { if was[what] != now { let first = was[what] == nil; was[what] = now; if let s = f(now), !(first && now.isEmpty) { tell(s) } } } }
func argument(_ n: String) -> String? { let a = CommandLine.arguments; return a.firstIndex(of: n).flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil } }
/// WebKit wants the loop of an app. No window, nothing in the Dock
@MainActor func runs(_ hears: @escaping @MainActor (String) async -> Void, _ looks: @escaping @MainActor () async -> Void) {
  if ProcessInfo.processInfo.environment["OC_NEXT_NODIRECT"] == nil { ShareLines.straight = { ShareDirect() } }
  ShareLines.pace = argument("--pace").flatMap(Double.init) ?? 1
  NSApplication.shared.setActivationPolicy(.prohibited)
  // (one after the other, as they were typed)
  let (lines, says) = AsyncStream<String>.makeStream()
  Thread.detachNewThread { while let l = readLine() { says.yield(l) } }
  Task { for await l in lines { await hears(l) } }
  Task { while true { await looks(); try? await Task.sleep(for: .milliseconds(40)) } }
  NSApplication.shared.run()
}
extension String { var oneLine: String { replacing("\\", with: "\\\\").replacing("\n", with: "\\n") } }

@MainActor func hosts() {
  // (in fast motion the clock of this side goes as fast as its waiting)
  let t0 = Date.now, clock = Clock(); clock.now = t0; func ticks() { clock.now = t0 + -t0.timeIntervalSinceNow / ShareLines.pace }
  let t = Talk(clock); t.say("user", "PRIVATE: before"); t.say("assistant", "PRIVATE ANSWER"); t.tail.begins(after: t.wire)
  let h = ShareHost(chat: "Solis", letters: "So", colour: "#5B6472", host: "Nat", friend: argument("--name") ?? "Kim", world: t.world()), g = ShareHosting(h), last = Last()
  var free = false, told: Set<String> = [], looked = Date.distantPast
  func one(_ s: String) -> String { s == "last" ? h.suggestions.last?.id ?? "" : s }
  func sends(_ id: String) { if let s = h.suggestions.first(where: { $0.id == id }), let w = ShareWords.marked(s.text, by: h.friend) { t.say("user", w) } }
  tell("LINK \(h.link.address)")
  runs({ l in
    let p = l.split(separator: " ", maxSplits: 1).map(String.init), w = p.count > 1 ? p[1].replacing("\\n", with: "\n") : ""
    h.sees()
    switch p.first {
    case "say": t.say("user", w)
    case "answer": t.say("assistant", w)
    case "many": for i in 1...(Int(w) ?? 1) { t.say(i % 2 == 1 ? "user" : "assistant", "number \(i) " + String(repeating: "คำตอบที่ยาวพอสมควร ", count: 8)) }
    case "long": t.say("assistant", "long " + String(repeating: "0123456789 คำ ", count: (Int(w) ?? 1) * 1024 / 18))
    case "code": tell("TYPED"); if await !g.types(w) { tell("NOBODY") }
    case "send": sends(one(w))
    case "drop": h.drops(one(w))
    case "pause": h.pause()
    case "goon": t.tail.begins(after: t.wire, gap: (1, clock.now.timeIntervalSince1970 * 1000)); h.goesOn()
    case "free": free = true; h.isFree = true
    case "stop": g.stop()
    case "vanish": _exit(9)
    default: tell("WHAT \(l)")
    }
  }, {
    ticks(); h.tick()
    if looked.timeIntervalSinceNow < -0.3 { looked = .now; await h.look() }
    if free { for s in h.suggestions { sends(s.id) } }
    last.tells("knocks", h.state == .waits ? "\(h.waiting)" : "", { $0.isEmpty ? nil : "KNOCKS \($0)" })
    last.tells("here", !h.isThere ? "" : h.isDirect ? "direct" : "server", { $0.isEmpty ? "AWAY" : "HERE \($0)" })
    last.tells("cut", g.isCutOff ? "1" : "", { $0.isEmpty ? "REACHES" : "CUTOFF" })
    for s in h.suggestions where told.insert(s.id).inserted { tell("SUGGESTS \(s.id) \(s.text.oneLine)") }
    last.tells("rests", h.state == .rests ? "1" : "", { $0.isEmpty ? nil : "RESTS" })
    if case .over(let why) = h.state { last.tells("over", why, { "OVER \($0)" }); g.stop(why); try? await Task.sleep(for: .milliseconds(600)); exit(0) }
  })
}
