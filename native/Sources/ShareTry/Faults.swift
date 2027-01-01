import Foundation
@testable import OracleCore
@testable import OracleShare

/// What broke this ground once (1 Jan 2027). Each of these failed before it was mended
@MainActor func faults() async throws {
  part("what broke it once")
  let clock = Clock()
  func two(_ x: Talk) throws -> (ShareHost, ShareFriend) { let g = ShareHost(chat: "S", letters: "S", colour: "#5B6472", host: "Nat", friend: "Kim", world: x.world()), k = ShareFriend(g.link); _ = k.answered(g.types(try meet(g, k))!.word); return (g, k) }
  do {
    let x = Talk(clock); x.say("user", "a"); x.tail.begins(after: x.wire); let (g, k) = try two(x), p = try join(g, k); clock.goes(100)
    k.suggest("yes"); x.say("user", ShareWords.marked(g.suggestions[0].text, by: "Kim")!); await g.look(); let sent = g.suggestions.isEmpty && k.mine.isEmpty
    k.suggest("yes"); await g.look()
    check("the same words a second time are not taken for the first ones, that were sent long ago", sent && g.suggestions.map(\.text) == ["yes"] && k.mine.map(\.fate) == ["waits"]); _ = p
  }
  do {
    let x = Talk(clock); x.say("user", "a"); x.tail.begins(after: x.wire); let (g, k) = try two(x); var (p, q) = try join(g, k); await g.look()
    let long = String(repeating: "คำตอบ \"ยาว\"\n", count: 1200); for i in 0..<30 { x.say("user", "ask \(i)"); x.say("assistant", "\(i) " + long) }
    x.say("user", "a very long one"); x.say("assistant", String(repeating: "ยาวมาก ", count: 30_000)); await g.look()
    check("a megabyte at once comes in portions, and the line holds", !k.isAway && k.rows.count == 62 && Set(k.rows.map(\.n)).count == 62 && k.rows.last!.text.utf8.count > 30_000, "\(k.rows.count) rows, away \(k.isAway)")
    // the line breaks in the middle of the portions: nothing is lost, nothing comes twice
    let had = k.rows.count; for i in 0..<20 { x.say("user", "more \(i)"); x.say("assistant", "m\(i) " + long) }
    var n = 0; p.peeks = { [p] _ in n += 1; if n == 9 { p.isOpen = false } }; await g.look(); let half = k.rows.count - had
    q.close(); g.broke(p); (p, q) = try join(g, k); await g.look()
    check("  and it breaks in the middle of them: the rest comes, nothing is missing", half > 0 && half < 40 && k.rows.map(\.n) == Array(1...102) && k.rows.last?.text.hasPrefix("m19") == true, "\(half) before, \(k.rows.count) after")
  }
  do {
    // the friend's side says its entry twice, because the Mac came back just then: the answer to the first one is not taken for one to the second
    let x = Talk(clock); x.say("user", "a"); x.tail.begins(after: x.wire); let (g, k) = try two(x), (a, b) = Pipe.pair(); var said: [Data] = [], back: [Data] = []
    // (each hears what the other has sent only after they have spoken themselves, as over a server that is far away)
    b.hears = { back.append($0) }; a.hears = { said.append($0) }; a.gone = { g.broke(a) }; b.gone = { k.broke(b) }
    func goes() { while !said.isEmpty || !back.isEmpty { let s = said; said = []; for d in s { if !(d.first == 5 && d.count == 49 && g.enters(d, on: a)) { g.heard(d, on: a) } }; let r = back; back = []; for d in r { k.heard(d, on: b) } } }
    try k.enters(b); try k.enters(b); goes(); k.suggest("hello"); goes()
    check("two entries one after the other: the two understand each other", a.isOpen && b.isOpen && !k.isAway && g.suggestions.count == 1)
  }
}
