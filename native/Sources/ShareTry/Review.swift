import AppKit
@testable import OracleCore
@testable import OracleKit
@testable import OracleShare

/// Made-up computers whose answers can fail, and that count how often a transcript is read
final class Counting: Shell, @unchecked Sendable {
  private let inner = DemoShell(english: true), lock = NSLock()
  private var n = 0
  /// only the last line of a transcript is told, as when much has come after the place; the long look further up does not come back; no computer answers
  var isShort = false, isSlow = false, isAway = false
  var reads: Int { get { lock.withLock { n } } set { lock.withLock { n = newValue } } }
  func run(_ script: String, in a: Account, wait: Double, feed: Data?) async throws -> Data {
    let isTalk = script.contains("my ($s, $had, $max, $back)")
    if isTalk { reads += 1 }
    if isAway || isTalk && isSlow && script.contains(" 60000000 ") { throw PurrError(status: 0, message: "no route") }
    let d = try await inner.run(script, in: a, wait: wait, feed: feed)
    guard isTalk, isShort else { return d }
    let l = String(decoding: d, as: UTF8.self).split(separator: "\n").map(String.init); return l.count > 2 ? Data(([l[0], "@@CUT"] + l.suffix(1)).joined(separator: "\n").utf8) : d
  }
}

//   OC_NEXT_SHARE=… ShareTry --review      what a second reader found (REVIEW of 1 Jan 2027). Each failed before it was mended
@MainActor func reviews() {
  func until(_ secs: Double = 15, _ f: @MainActor () -> Bool) async -> Bool { let t = Date.now + secs; while !f() { if t < .now { return false }; try? await Task.sleep(for: .milliseconds(20)) }; return true }
  func world(_ s: Counting) -> (Reach, ShareKeeper) {
    let home = FileManager.default.temporaryDirectory.appending(path: "share-review-\(UUID().uuidString)"); try? FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    let r = Reach(shell: s, file: nil, notes: home, places: DemoShell.places, every: 1), k = ShareKeeper(r); Task { do { for try await _ in r.events() {} } catch {} }; return (r, k)
  }
  func ask(_ c: String, _ at: String?, _ f: String = "Kim") -> ShareAsk { ShareAsk(chat: c, title: "T", letters: "T", colour: "#5B6472", host: "Nat", friend: f, suggests: true, at: at) }
  func code(_ v: ShareVisit) -> String? { if case .door(let c?) = v.stand { c } else { nil } }
  Task {
    do {
      part("what a second reader found")
      // the words everybody reads, in every chat
      let long = String(repeating: "รายงานการผลิตไฟฟ้า ", count: 8), said = String(Markdown.inline("[\(long)](https://github.com/a/b)").characters)
      check("a link with many words gets nothing added", !said.contains("(") && String(Markdown.inline("[https://mybank.com \(long)](https://evil.example)").characters).contains("("), String(said.suffix(20)))
      let wide = "|" + (0..<80).map { "c\($0)|" }.joined() + "\n|" + String(repeating: "-|", count: 80) + "\n|" + String(repeating: "x|", count: 80), high = "|a|b|\n|-|-|\n" + (0..<2500).map { "|\($0)|y|" }.joined(separator: "\n")
      if case .table(let head, _, _)? = Markdown.blocks(wide).first, case .table(_, _, let rows)? = Markdown.blocks(high).first { check("a table of one's own is whole", head.count == 80 && rows.count == 2500, "\(head.count) columns, \(rows.count) rows") } else { check("a table of one's own is whole", false) }
      // every look read and scrubbed all of it again
      var big: [WireMessage] = []; func more(_ n: Int) { big.append(WireMessage(role: n % 2 == 0 ? "user" : "assistant", uuid: "u\(n)", blocks: [WireBlock(type: "text", text: "number \(n) " + String(repeating: "คำตอบที่ยาวพอสมควร and some words in between ", count: 14))])) }
      for n in 0..<1500 { more(n) }; var b = ShareTail(); _ = b.begins(at: "u0", in: big); let scrub = ShareScrub(names: ["studio", "nat"]); var t = ContinuousClock.now; let all = b.rows(scrub); let first = ContinuousClock.now - t
      more(1500); more(1501); _ = b.takes(big); t = .now; let next = b.rows(scrub); let second = ContinuousClock.now - t
      check("a look at a long chat costs what is new in it", all.count == 1500 && next.count == 1502 && next.last?.row.text.hasPrefix("number 1501") == true && second * 10 < first, "\(first), then \(second)")

      let one = Counting(), (reach, keeper) = world(one); func id(_ n: Int) -> String? { reach.told().herd.all.first { $0.value.session.hasSuffix(String(format: "%012d", n)) }?.key }
      @MainActor func now(_ s: ShareNow) -> ShareNow? { keeper.shares.first { $0.id == s.id } }
      _ = await until(20) { id(1) != nil && id(8) != nil }; let c = id(1)!
      // a link that nobody has opened, on an oracle at work
      let w = try await keeper.share(ask(id(8)!, nil)); one.reads = 0; try await Task.sleep(for: .seconds(12)); check("a link that nobody has opened, on an oracle at work: it is hardly read", one.reads <= 3, "\(one.reads) times in 12 s")
      let kn = ShareVisit(ShareLink(w.link)!); kn.asks(); _ = await until { code(kn) != nil }; let t0 = Date.now; check("  and a knock is told within a second", await until(1.2) { now(w)?.stand == .knocks }, String(format: "%.2f s", -t0.timeIntervalSinceNow)); try await keeper.does(ShareDeed(.stops, w.id)); kn.goesBehind()
      // the words of one friend are not the person's, and not another friend's
      let s = try await keeper.share(ask(c, try await keeper.start(of: c).at)), v = ShareVisit(ShareLink(s.link)!); v.asks(); _ = await until { code(v) != nil }; try await keeper.does(ShareDeed(.types, s.id, code(v))); _ = await until { !v.friend.isAway }
      _ = v.suggests("KIM-SAYS delete the old one"); _ = await until { now(s)?.words.isEmpty == false }; try await keeper.does(ShareDeed(.sends, s.id, now(s)!.words[0].id)); _ = await until { v.friend.rows.contains { $0.by == .guest } }; try await Task.sleep(for: .seconds(2.5))
      let at = try await keeper.start(of: c); check("the next share does not begin with a friend's words", !at.text.contains("KIM-SAYS") && at.at != nil, at.text)
      let a = try await keeper.share(ask(c, at.at, "Ann")), ann = ShareVisit(ShareLink(a.link)!); ann.asks(); _ = await until { code(ann) != nil }; try await keeper.does(ShareDeed(.types, a.id, code(ann))); _ = await until { !ann.friend.rows.isEmpty }; try await Task.sleep(for: .seconds(1))
      check("a second friend does not read the first one's words as their own", !ann.friend.rows.contains { $0.by == .guest || $0.text.contains("KIM-SAYS") } && v.friend.rows.contains { $0.by == .guest }, "\(ann.friend.rows.map(\.by.rawValue))"); try await keeper.does(ShareDeed(.stops, a.id))
      // the place lies further up, and the long look for it does not come back
      one.isShort = true; one.isSlow = true; try await reach.type("something new", into: c); _ = await until(8) { now(s)?.stand == .over }; let still = now(s)?.stand; one.isSlow = false; one.isShort = false; try await Task.sleep(for: .seconds(1)); try await reach.type("and it goes on", into: c)
      check("a look that did not come back says nothing: the share goes on", still != .over, "\(now(s)?.why ?? "")"); check("  and nothing is lost by it", await until(45) { v.friend.rows.contains { $0.text == "and it goes on" } && v.friend.rows.contains { $0.text == "something new" } })
      // that computer does not answer for a while: a Mac that wakes before its network does
      one.isAway = true; let gone = await until(14) { now(s)?.stand == .over }; one.isAway = false
      check("a computer that does not answer for some seconds: nobody says that the chat is gone", !gone, now(s)?.why ?? "")
      let far = Counting(), (r2, k2) = world(far); func away() -> Body? { r2.told().herd.all.values.first { !$0.account.isHere && $0.agent == "claude" && !$0.pane.isEmpty } }
      _ = await until(20) { away() != nil }; let f = try await k2.share(ask(away()!.id, nil)); try await Task.sleep(for: .seconds(3)); far.isAway = true; Reach.patience = 500; let lost = await until(16) { k2.shares.first?.stand == .over }, wasGone = away() == nil; far.isAway = false; Reach.patience = 600_000; let isBack = await until(40) { away() != nil }
      check("  nor when this Mac has slept so long that nobody stands in its list any more", !lost && wasGone && isBack && k2.shares.first?.stand != .over, "\(k2.shares.first?.why ?? "") gone \(wasGone) back \(isBack)"); try? await k2.does(ShareDeed(.stops, f.id))
      try? await keeper.does(ShareDeed(.stops, s.id))
      // a line between the two that is still being tried when it ends
      for how in ["left", "moved", "stopped"] {
        weak var web: ShareDirect?; var n = 0; ShareLines.straight = { n += 1; if n == 1 { let d = ShareDirect(); web = d; return d }; return nil }
        let g = ShareHosting(ShareHost(chat: "S", letters: "S", colour: "#5B6472", host: "Nat", friend: "Kim", world: .init(page: { ([], .free) }))), v = ShareVisit(ShareLink(g.host.link.address)!); v.asks()
        _ = await until { code(v) != nil }; _ = await g.types(code(v) ?? ""); _ = await until { !v.friend.isAway }; try await Task.sleep(for: .seconds(2)); let was = web != nil
        if how == "left" { v.leaves(); _ = await until(5) { g.host.state == .over("left") } }; g.stop(how); let isGone = await until(6) { web == nil }; check("a line that was still tried goes with the share: \(how)", was && isGone)
      }
    } catch { check("nothing went wrong on the way", false, "\(error)") }
    print("\n\(good) ok, \(bad) failed"); exit(Int32(bad))
  }
  NSApplication.shared.setActivationPolicy(.prohibited); NSApplication.shared.run()
}
