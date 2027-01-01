import AppKit
@testable import OracleCore
@testable import OracleShare

//   OC_NEXT_SHARE=… ShareTry --keeper      both sides of a share in one process, over the real server: the keeper of the Mac with made-up computers behind it, and the friend's visit
@MainActor func keeps() {
  let home = FileManager.default.temporaryDirectory.appending(path: "share-keeper-\(getpid())"); try? FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
  let reach = Reach(shell: DemoShell(english: true), file: nil, notes: home, places: DemoShell.places, every: 1), keeper = ShareKeeper(reach)
  func until(_ secs: Double = 15, _ f: () -> Bool) async -> Bool { let t = Date.now + secs; while !f() { if t < .now { return false }; try? await Task.sleep(for: .milliseconds(50)) }; return true }
  let one = "s:00000000-0000-4000-8000-000000000001"
  func id(_ n: Int) -> String? { reach.told().herd.all.first { $0.value.session.hasSuffix(String(format: "%012d", n)) }?.key }
  func ask(_ c: String, _ at: String?, _ friend: String = "Kim") -> ShareAsk { ShareAsk(chat: c, title: "Weekly solar report", letters: "So", colour: "#5B6472", host: "Nat", friend: friend, suggests: true, at: at) }
  func now(_ s: ShareNow) -> ShareNow? { keeper.shares.first { $0.id == s.id } }
  /// somebody comes with the link and is let in
  func comes(_ s: ShareNow) async throws -> ShareVisit { let v = ShareVisit(ShareLink(s.link)!); v.asks(); _ = await until { if case .door(_?) = v.stand { true } else { false } }; if case .door(let c?) = v.stand { try await keeper.does(ShareDeed(.types, s.id, c)) }; _ = await until { !v.friend.isAway }; return v }
  Task {
    do {
      Task { do { for try await _ in reach.events() {} } catch {} }
      guard await until(20, { id(1) != nil && id(8) != nil }), let c = id(1) else { check("the made-up computers are there", false, one); exit(1) }
      let start = try await keeper.start(of: c); check("it may begin with the person's own last words", start.at != nil && start.text == "Fill in the missing days too" && start.more > 0, "\(start.text) +\(start.more)")
      let was = ShareLines.site; ShareLines.site = "http://studio.example"; do { _ = try await keeper.share(ask(c, nil)); check("a wrong server of one's own: refused", false) } catch { check("a wrong server of one's own: refused", (error as? PurrError)?.message == PurrError.oddServer.message && keeper.shares.isEmpty) }; ShareLines.site = was
      let s = try await keeper.share(ask(c, start.at)); check("a link that waits holds nothing awake", !keeper.holds && keeper.isTicking); let v = try await comes(s), f = v.friend; check("  somebody who reads along does", keeper.holds)
      _ = await until { !f.rows.isEmpty }; let first = f.rows.map(\.text).joined(separator: "|")
      check("the friend sees it from there on, and nothing from before", f.rows.first?.text == "Fill in the missing days too" && !first.contains("How much did we make"), "\(f.rows.map(\.by.rawValue))")
      check("  another oracle's words are not there, nor what it was answered", !first.contains("yesterday's numbers") && !first.contains("Homekeeper") && !first.contains("nightly") && f.rows.contains { $0.by == .other })
      // what comes into a chat from all sides
      for w in ["[garden: Homekeeper Oracle, w4:p1] OF-ANOTHER-ORACLE", "Base directory for this skill: /home/kim/x\nOF-A-SKILL", "<system-reminder>\nOF-A-REMINDER\n</system-reminder>", "PANE w1:p3 (nightly) rc=0 in 42s\nOF-A-TERMINAL"] { try await reach.type(w, into: c); try await Task.sleep(for: .seconds(2)) }
      let key = "sk-ant-" + String(repeating: "x1", count: 20)
      try await reach.type("And Friday? \(key) lies on attic.example at 192.168.1.20 in /home/kim/sun", into: c); check("the person's next words come", await until { f.rows.contains { $0.by == .host && $0.text.hasPrefix("And Friday?") } }); try await Task.sleep(for: .seconds(2.5))
      let all = f.rows.map(\.text).joined(separator: "|"), odd = ["OF-ANOTHER", "OF-A-SKILL", "OF-A-REMINDER", "OF-A-TERMINAL", key, "192.168", "/home/kim", "attic.example", "w4:p1", "w1:p1"].filter(all.contains)
      check("  and nothing in it is not theirs: other oracles, a skill, a reminder, a terminal, a key, a computer, an address, a folder", odd.isEmpty, odd.joined(separator: " ")); if !odd.isEmpty { print(all.suffix(700)) }
      _ = v.suggests("Mind the clouds!\n!rm x\n/clear"); check("a suggestion waits for the person", await until { now(s)?.words.count == 1 } && f.mine.first?.fate != "sent")
      try await keeper.does(ShareDeed(.sends, s.id, now(s)!.words[0].id)); check("  sent, it stands there as the friend's, once", await until { f.rows.contains { $0.by == .guest } && now(s)!.words.isEmpty } && f.rows.filter { $0.by == .guest }.map(\.text) == ["Mind the clouds!\n!rm x\n/clear"] && f.mine.isEmpty)
      try await keeper.does(ShareDeed(.frees, s.id, "3600")); _ = v.suggests("freely"); check("everything goes through for an hour: no press", await until { f.rows.contains { $0.text == "freely" } } && f.isFree); try await keeper.does(ShareDeed(.frees, s.id, "0")); check("  and not any more", await until { !f.isFree })
      try await keeper.does(ShareDeed(.frees, s.id, "14400")); check("an hour is an hour, whatever a device asks for", (now(s)?.free ?? 0) - Date.now.timeIntervalSince1970 <= 3600 && now(s)?.free != nil)
      try await keeper.does(ShareDeed(.rests, s.id)); check("  a pause ends it", now(s)?.free == nil && !v.friend.isFree); try await reach.type("SAID-IN-THE-PAUSE", into: c); try await Task.sleep(for: .seconds(3)); try await keeper.does(ShareDeed(.goesOn, s.id)); check("it goes on, and until the chat rests the person is told that it has not begun", now(s)?.opens == true); let t0 = Date.now
      check("  then the friend reads at once that something is missing", await until(6) { f.rows.last?.by == .gap } && now(s)?.opens == nil, String(format: "%.1f s", -t0.timeIntervalSinceNow)); try await reach.type("After the pause", into: c)
      check("a pause: what was said in it stays here", await until { f.rows.contains { $0.text == "After the pause" } } && !f.rows.contains { $0.text.contains("SAID-IN") } && f.rows.contains { $0.by == .gap })
      // two of one chat
      let t = try await keeper.share(ask(c, nil, "Ann")), w = try await comes(t); _ = await until { now(t)?.opens == nil }; try await reach.type("To both", into: c); check("two shares of one chat: the second hears only what comes now", await until { w.friend.rows.contains { $0.text == "To both" } && f.rows.contains { $0.text == "To both" } } && w.friend.rows.first?.text == "To both")
      try await keeper.does(ShareDeed(.stops, t.id)); check("  and its end is not the other's", await until { w.stand == .over(.stopped) } && v.stand == .inside)
      let e = try await keeper.share(ask(id(8)!, nil, "Eve")), y = try await comes(e); check("an oracle at work, shared from the next words on: the person is told that it waits", await until { now(e)?.opens == true && now(e)?.stand == .here && y.friend.mood == .works }, "\(now(e).map { "\($0.stand) \($0.opens == true)" } ?? "-") \(y.friend.mood)"); try await keeper.does(ShareDeed(.stops, e.id)); check("  and not when it is over", now(e)?.opens == nil)
      // it sleeps: a friend's word does not wake it
      try? await Task.sleep(for: .seconds(2)); try await reach.sleep(c, anyway: true); check("the chat sleeps: the friend reads so", await until { f.mood == .asleep }); _ = v.suggests("wake up"); _ = await until { now(s)?.words.isEmpty == false }
      try await keeper.does(ShareDeed(.frees, s.id, "3600")); try await Task.sleep(for: .seconds(2)); var no = ""; do { try await keeper.does(ShareDeed(.sends, s.id, now(s)!.words[0].id)) } catch { no = (error as? PurrError)?.message ?? "" }
      check("  and their word does not wake it, with a press or without", no == PurrError.sleepsNow && reach.told().herd.all[c]?.slept != nil && now(s)?.words.count == 1, no)
      // the hour of trust ends when nobody is there, and with the share
      try await keeper.does(ShareDeed(.frees, s.id, "3600")); v.goesBehind(); let gone = Date.now; let early = await until(45) { now(s)?.free == nil }, late = await until(40) { now(s)?.free == nil }
      check("their line is gone for a minute: the hour of trust ends, and not before", !early && late, String(format: "%.0f s", -gone.timeIntervalSinceNow)); v.comesBack(); _ = await until { !f.isAway }
      let u = try await keeper.share(ask(c, start.at, "Bo")), q = try await comes(u); try await keeper.does(ShareDeed(.frees, u.id, "3600")); keeper.ends(as: "moved", u.id); check("  and with a new session at that place", await until { now(u)?.stand == .over } && now(u)?.free == nil); _ = q
      // the app is closed
      NotificationCenter.default.post(name: NSApplication.willTerminateNotification, object: nil); check("the app is closed: it ends there, too", await until(5) { v.stand == .over(.stopped) } && !keeper.isOn)
      check("nothing is open: no clock runs and the Mac may rest, and what has ended still stands there", await until(3) { !keeper.isTicking } && now(s)?.stand == .over)
      let z = try await keeper.share(ask(c, start.at)); check("  a new one starts the clock again", keeper.isTicking && now(z)?.stand == .waits); try await keeper.does(ShareDeed(.stops, z.id))
    } catch { check("nothing went wrong on the way", false, "\(error)") }
    print("\n\(good) ok, \(bad) failed"); try? FileManager.default.removeItem(at: home); exit(Int32(bad))
  }
  NSApplication.shared.setActivationPolicy(.prohibited); NSApplication.shared.run()
}

//   OC_NEXT_SHARE=… ShareTry --shares FOLDER      the chat that runs in that folder of THIS home, shared by the keeper (scripts/real/shares.ts, in a throwaway home)
// prints  LINK · KNOCKS · HERE · AWAY · SUGGESTS id words · TROUBLE words · OVER why      takes  code 123456 · send · free · stop
@MainActor func shares(_ folder: String) {
  let home = FileManager.default.temporaryDirectory.appending(path: "share-real-\(getpid())"); try? FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
  var p = Places(); p.asksHerdr = false
  let reach = Reach(shell: RealShell(), file: nil, notes: home, places: p, every: 1, panesOnly: true), keeper = ShareKeeper(reach), last = Last(); var told: Set<String> = [], isTrying = false
  Task { do { for try await _ in reach.events() {} } catch {} }
  func does(_ w: ShareDeed.What, _ s: String? = nil) async { do { try await keeper.does(ShareDeed(w, keeper.shares[0].id, s)) } catch { tell("TROUBLE \((error as? PurrError)?.message ?? "\(error)")") } }
  runs({ l in
    let w = l.split(separator: " ").map(String.init)
    switch w.first { case "code": await does(.types, w[1]); case "send": await does(.sends, keeper.shares[0].words.last?.id); case "free": await does(.frees, "3600"); case "stop": await does(.stops); default: tell("WHAT \(l)") }
  }, {
    guard let s = keeper.shares.first else {
      if !isTrying, let b = reach.told().herd.all.first(where: { $0.value.cwd.contains(folder) }) { isTrying = true; do { tell("LINK \(try await keeper.share(ShareAsk(chat: b.key, title: "Mind", letters: "Mi", colour: "#5B6472", host: "Nat", friend: "Kim", suggests: true, at: nil)).link)") } catch { tell("TROUBLE \(error)"); isTrying = false } }
      return
    }
    last.tells("stand", "\(s.stand)", { ["waits": "KNOCKS 0", "knocks": "KNOCKS 1", "here": "HERE", "away": "AWAY", "over": "OVER \(s.why ?? "")"][$0] })
    for x in s.words where told.insert(x.id).inserted { tell("SUGGESTS \(x.id) \(x.text.oneLine)") }
    if s.stand == .over { try? await Task.sleep(for: .seconds(1)); exit(0) }
  })
}
