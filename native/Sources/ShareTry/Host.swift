import AppKit
import Foundation
import OracleKit
@testable import OracleCore
@testable import OracleShare

/// `ShareTry --host`: somebody who shares a made-up chat, for the checks of the friend's side (scripts/shareroom.sh). It is the real ShareHosting over a made-up transcript; what a person would press comes as lines on its standard input:
///   say WORDS · answer WORDS          the person, and the oracle (\n is a new line)
///   steps N · files N WORDS · other   it did so many things for the next answer; the person says it with so many files; it is asked by another oracle, and answers that one
///   mood works|asks|done|free|asleep
///   types 482107                      the figures that the friend reads out
///   send · drop · free [off]          the friend's first suggestion goes on, or does not; or all of them do, without a press
///   pause · goeson [MINUTES]          nothing new goes out; and from the next words on it does again
///   stop [stopped|moved|time]
///   rows N · flood MB                 a host who is no friend: so many short rows, so much text
///   vanish                            it is gone without a word, like a Mac whose battery is empty
/// It prints LINK (and BARE, the same without the card), STAND whenever that is another one, SUGGESTS for each new word of the friend's, FIGURES yes|no.
///   --name Nat  --chat Solis  --friend Kim  --lang th|en  --watch (they may not write)  --next (nothing of before, not even the last words)  --direct (a line from device to device is tried)  --link SECONDS (so long the link is good)
@MainActor enum Host {
  /// what was said before, and must never leave this process: the friend's side is searched for it
  static let before = "BEFORE-THE-FRIEND-CAME"
  private static var lines: [String] = [], isClosed = false
  /// text that no transcript holds: a host who is no friend need not read what he sends
  private static var flood: [(id: String, row: ShareRow)] = []
  private static func given(_ n: String) -> String? { let a = CommandLine.arguments; return a.firstIndex(of: "--" + n).flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil } }
  private static func has(_ n: String) -> Bool { CommandLine.arguments.contains("--" + n) }

  static func run() async -> Never {
    if has("direct") { NSApplication.shared.setActivationPolicy(.prohibited); ShareLines.straight = { ShareDirect() } }
    let isThai = given("lang") != "en", clock = Clock(), t = Talk(clock); clock.now = .now
    t.say("user", "\(before): the price for the customer"); t.say("assistant", "\(before): 48,000")
    if has("next") { t.tail.begins(after: t.wire) } else {
      let first = t.say("user", isThai ? "ทำพยากรณ์แดดของพรุ่งนี้หน่อย" : "Please make the forecast for tomorrow")
      t.say("assistant", "", blocks: (1...7).map { WireBlock(type: "tool_use", id: "t\($0)", name: "Bash", input: .object(["command": .string("cat \(before)")])) })
      t.say("user", "", blocks: (1...7).map { WireBlock(type: "tool_result", text: before, toolUseId: "t\($0)") })
      t.say("assistant", isThai ? "พรุ่งนี้แดดแรงช่วง 10 ถึง 14 น. ได้ราว **31 หน่วย** ตอนบ่ายอาจมีเมฆ" : "Tomorrow the sun is strong from 10 to 14, about **31 units**. Clouds may come in the afternoon")
      _ = t.tail.begins(at: first, in: t.wire)
    }
    var limits = ShareHost.Limits(); if let s = given("link").flatMap(Double.init) { limits.link = s }
    let name = given("chat") ?? "Solis"
    let h = ShareHost(chat: name, letters: String(name.prefix(2)), colour: "#5B6472", host: given("name") ?? "Nat", friend: given("friend") ?? (isThai ? "แอน" : "Ann"), suggests: !has("watch"), limits: limits, world: .init(page: { await t.world().page().map { ($0.rows + flood, $0.mood) } })), g = ShareHosting(h)
    print("LINK \(h.link.address)"); print("BARE \(ShareLines.site)/join/#v1.\(h.link.fragment.split(separator: ".")[1])")
    Thread.detachNewThread { while let l = readLine() { DispatchQueue.main.async { MainActor.assumeIsolated { lines.append(l) } } }; DispatchQueue.main.async { MainActor.assumeIsolated { isClosed = true } } }
    var was = "", heard: Set<String> = []
    while true {
      clock.now = .now; h.tick()
      if !lines.isEmpty { await does(lines.removeFirst(), t, h, g) } else if isClosed { exit(0) }
      await h.look()
      for s in h.suggestions { if heard.insert(s.id).inserted { print("SUGGESTS \(s.text.replacing("\n", with: "\\n"))") }; if h.isFree { sends(s, t, h) } }
      let now = switch h.state { case .waits: h.waiting > 0 ? "knocks \(h.waiting)" : "waits"; case .shared: h.isThere ? "here \(h.isDirect ? "direct" : "relay")" : "away"; case .rests: "rests"; case .over(let why): "over \(why)" }
      if now != was { was = now; print("STAND \(now)") }
      try? await Task.sleep(for: .milliseconds(60))
    }
  }
  private static func sends(_ s: ShareHost.Suggestion, _ t: Talk, _ h: ShareHost) { t.say("user", ShareWords.marked(s.text, by: h.friend) ?? "") }
  private static func does(_ line: String, _ t: Talk, _ h: ShareHost, _ g: ShareHosting) async {
    let p = line.split(separator: " ", maxSplits: 1).map(String.init), v = (p.count > 1 ? p[1] : "").replacing("\\n", with: "\n"), n = Int(v.prefix { $0.isNumber }) ?? 0
    switch p.first {
    case "say": t.say("user", v); t.mood = .works
    case "answer": t.say("assistant", v); t.mood = .done
    case "steps": t.say("assistant", "", blocks: (0..<n).map { WireBlock(type: "tool_use", id: "s\($0) \(t.n)", name: "Bash") }); t.mood = .works
    case "files": t.say("user", "", blocks: [WireBlock(type: "text", text: v.drop { $0 != " " }.trimmingCharacters(in: .whitespaces))] + (0..<n).map { _ in WireBlock(type: "image") }); t.mood = .works
    case "other": t.say("user", "[garden: Homekeeper Oracle, w4:p1] \(before)"); t.say("assistant", "\(before) for another one")
    case "mood": t.mood = ShareMood(rawValue: v) ?? .free
    case "types": print("FIGURES \(await g.types(v) ? "yes" : "no")")
    case "send": if let s = h.suggestions.first { sends(s, t, h) } else { print("NOBODY suggests") }
    case "drop": if let s = h.suggestions.first { h.drops(s.id) } else { print("NOBODY suggests") }
    case "free": h.isFree = v != "off"
    case "pause": h.pause(); t.say("user", "\(before): said in the pause")
    case "goeson": t.tail.begins(after: t.wire, gap: (max(1, n), Date.now.timeIntervalSince1970 * 1000)); h.goesOn()
    case "stop": g.stop(v.isEmpty ? "stopped" : v)
    case "rows": for i in 0..<n { t.say(i % 2 == 0 ? "user" : "assistant", "row \(i)") }
    // (rows as long as one may be, two at a time)
    case "flood":
      while flood.count * 88_500 < n * 1_000_000 { for _ in 0..<2 { flood.append(("f\(flood.count)", ShareRow(by: .oracle, text: String(repeating: "flood of words ", count: 5900)))) }; await h.look(); try? await Task.sleep(for: .milliseconds(5)) }
      print("FLOODED \(h.told.bytes)")
    case "unflood": flood = []
    case "vanish": _exit(0)
    default: print("NOTHING called \(line)")
    }
  }
}
