import AppKit
@testable import OracleCore
import OracleKit
@testable import OracleShare

// One side of a share as a process of its own, for scripts/share.sh and for the views of the other side. The chat is made up, everything between the two is real: doors, server, WebKit.
//   ShareTry --host [--pace 0.02] [--name Kim] [--watch] [--lang th|en]      OC_NEXT_SHARE names the server. --name: the friend's. --watch: they may not write. --lang: some words were said before in that language, and the friend sees the last of them
// prints  LINK address · BARE the same without its card · TYPED (the figures; every line stands with its time on standard error) · KNOCKS n · HERE direct|server · AWAY · CUTOFF · REACHES (the server) · SUGGESTS id words · RESTS · OVER why
// takes   say WORDS (the person) · answer WORDS (the oracle) · many N · long KB · code 123456 · send ID|last · drop ID|last · pause · goon · free · stop · vanish (the app is killed)
//         steps N (so many things done for the next answer) · files N WORDS · other (another oracle asks, and is answered) · mood works|asks|done|free|asleep · stop moved|time · goon MINUTES · free off · send, drop (the first)
//         rows N · flood MB · unflood: a host who is no friend, with so many short rows, so much text
/// what must never leave this process: the friend's side is searched for it (scripts/shareroom.sh)
let secret = "BEFORE-THE-FRIEND-CAME"

/// every line on standard output, and with its time on standard error
@MainActor func tell(_ s: String) { print(s); FileHandle.standardError.write(Data(String(format: "%.3f %@\n", Date.now.timeIntervalSince1970, s).utf8)) }
/// tells what is new of something, once
@MainActor final class Last { private var was: [String: String] = [:]; func tells(_ what: String, _ now: String, _ f: (String) -> String?) { if was[what] != now { let first = was[what] == nil; was[what] = now; if let s = f(now), !(first && now.isEmpty) { tell(s) } } } }
func argument(_ n: String) -> String? { let a = CommandLine.arguments; return a.firstIndex(of: n).flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil } }
/// WebKit wants the loop of an app. No window, nothing in the Dock
@MainActor func runs(_ hears: @escaping @MainActor (String) async -> Void, _ looks: @escaping @MainActor () async -> Void, first: (@MainActor () -> Void)? = nil) {
  if ProcessInfo.processInfo.environment["OC_NEXT_NODIRECT"] == nil { ShareLines.straight = { ShareDirect() } }
  ShareLines.pace = argument("--pace").flatMap(Double.init) ?? 1
  NSApplication.shared.setActivationPolicy(.prohibited)
  // (one after the other, as they were typed)
  let (lines, says) = AsyncStream<String>.makeStream()
  Thread.detachNewThread { while let l = readLine() { says.yield(l) } }
  Task { for await l in lines { await hears(l) } }
  Task { while true { await looks(); try? await Task.sleep(for: .milliseconds(40)) } }
  first?(); NSApplication.shared.run()
}
extension String { var oneLine: String { replacing("\\", with: "\\\\").replacing("\n", with: "\\n") } }

@MainActor func hosts() {
  // (in fast motion the clock of this side goes as fast as its waiting)
  let t0 = Date.now, clock = Clock(); clock.now = t0; func ticks() { clock.now = t0 + -t0.timeIntervalSinceNow / ShareLines.pace }
  let t = Talk(clock), lang = argument("--lang"); t.say("user", "PRIVATE: before, \(secret)"); t.say("assistant", "PRIVATE ANSWER, \(secret)")
  if let lang {
    let first = t.say("user", lang == "th" ? "ทำพยากรณ์แดดของพรุ่งนี้หน่อย" : "Please make the forecast for tomorrow")
    t.say("assistant", "", blocks: (1...7).map { WireBlock(type: "tool_use", id: "t\($0)", name: "Bash", input: .object(["command": .string("cat \(secret)")])) }); t.say("user", "", blocks: (1...7).map { WireBlock(type: "tool_result", text: secret, toolUseId: "t\($0)") })
    t.say("assistant", lang == "th" ? "พรุ่งนี้แดดแรงช่วง 10 ถึง 14 น. ได้ราว **31 หน่วย** ตอนบ่ายอาจมีเมฆ" : "Tomorrow the sun is strong from 10 to 14, about **31 units**. Clouds may come in the afternoon"); _ = t.tail.begins(at: first, in: t.wire)
  } else { t.tail.begins(after: t.wire) }
  // (text that no transcript holds: such a host need not read what he sends)
  var flood: [(id: String, row: ShareRow)] = []; let world = t.world()
  let h = ShareHost(chat: "Solis", letters: "So", colour: "#5B6472", host: "Nat", friend: argument("--name") ?? (lang == nil ? "Kim" : lang == "th" ? "แอน" : "Ann"), suggests: !CommandLine.arguments.contains("--watch"), world: .init(page: { await world.page().map { ($0.rows + flood, $0.mood) } }, now: { clock.now })), g = ShareHosting(h), last = Last()
  var free = false, told: Set<String> = [], looked = Date.distantPast
  func one(_ s: String) -> String { s == "last" ? h.suggestions.last?.id ?? "" : s.isEmpty ? h.suggestions.first?.id ?? "" : s }
  func sends(_ id: String) { if let s = h.suggestions.first(where: { $0.id == id }), let w = ShareWords.marked(s.text, by: h.friend) { t.say("user", w) } }
  tell("LINK \(h.link.address)"); tell("BARE \(h.link.site)/join/#v1.\(h.link.fragment.split(separator: ".")[1])")
  runs({ l in
    let p = l.split(separator: " ", maxSplits: 1).map(String.init), w = p.count > 1 ? p[1].replacing("\\n", with: "\n") : "", n = Int(w.prefix { $0.isNumber }) ?? 0
    h.sees()
    switch p.first {
    case "say": t.say("user", w); t.mood = .works
    case "answer": t.say("assistant", w); t.mood = .done
    case "steps": t.say("assistant", "", blocks: (0..<n).map { WireBlock(type: "tool_use", id: "s\($0) \(t.n)", name: "Bash") }); t.mood = .works
    case "files": t.say("user", "", blocks: [WireBlock(type: "text", text: w.drop { $0 != " " }.trimmingCharacters(in: .whitespaces))] + (0..<n).map { _ in WireBlock(type: "image") }); t.mood = .works
    case "other": t.say("user", "[garden: Homekeeper Oracle, w4:p1] \(secret)"); t.say("assistant", "\(secret) for another one")
    case "mood": t.mood = ShareMood(rawValue: w) ?? .free
    case "rows": for i in 0..<n { t.say(i % 2 == 0 ? "user" : "assistant", "row \(i)") }
    // (rows as long as one may be, two at a time)
    case "flood":
      while flood.count * 88_500 < n * 1_000_000 { for _ in 0..<2 { flood.append(("f\(flood.count)", ShareRow(by: .oracle, text: String(repeating: "flood of words ", count: 5900)))) }; await h.look(); try? await Task.sleep(for: .milliseconds(5)) }
      tell("FLOODED \(h.told.bytes)")
    case "unflood": flood = []
    case "many": for i in 1...(Int(w) ?? 1) { t.say(i % 2 == 1 ? "user" : "assistant", "number \(i) " + String(repeating: "คำตอบที่ยาวพอสมควร ", count: 8)) }
    case "long": t.say("assistant", "long " + String(repeating: "0123456789 คำ ", count: (Int(w) ?? 1) * 1024 / 18))
    case "code": tell("TYPED"); if await !g.types(w) { tell("NOBODY") }
    case "send": sends(one(w))
    case "drop": h.drops(one(w))
    case "pause": h.pause()
    case "goon": t.tail.begins(after: t.wire, gap: (max(1, n), clock.now.timeIntervalSince1970 * 1000)); h.goesOn()
    case "free": free = w != "off"; h.isFree = free
    case "stop": g.stop(w.isEmpty ? "stopped" : w)
    case "vanish": _exit(9)
    default: tell("WHAT \(l)")
    }
  }, {
    ticks(); h.tick()
    if looked.timeIntervalSinceNow < -0.3 { looked = .now; await h.look() }
    if free { for s in h.suggestions { sends(s.id) } }
    last.tells("knocks", h.state == .waits ? "\(h.waiting)" : "", { $0.isEmpty ? nil : "KNOCKS \($0)" })
    last.tells("here", !h.isThere ? "" : h.isDirect ? "direct" : "server", { $0.isEmpty ? "AWAY" : "HERE \($0)" })
    if h.isFull { last.tells("full", "1", { _ in "FULL" }) }
    last.tells("cut", g.isCutOff ? "1" : "", { $0.isEmpty ? "REACHES" : "CUTOFF" })
    for s in h.suggestions where told.insert(s.id).inserted { tell("SUGGESTS \(s.id) \(s.text.oneLine)") }
    last.tells("rests", h.state == .rests ? "1" : "", { $0.isEmpty ? nil : "RESTS" })
    if case .over(let why) = h.state { last.tells("over", why, { "OVER \($0)" }); g.stop(why); try? await Task.sleep(for: .milliseconds(600)); exit(0) }
  })
}
