import Foundation

/// part of `OracleDiscord rules`: the buffer by itself, in a file of its own that goes away again
enum BufferCheck {
  static func run() -> Int32 {
    var failed: Int32 = 0
    func check(_ what: String, _ ok: Bool, _ more: Any? = nil) { print("\(ok ? "ok   " : "FAIL ") \(what)\(ok ? "" : "   \(more ?? "")")"); if !ok { failed += 1 } }
    let f = FileManager.default.temporaryDirectory.appending(path: "oc-buffer-\(UUID().uuidString).sqlite")
    defer { for e in ["", "-wal", "-shm"] { try? FileManager.default.removeItem(atPath: f.path + e) } }
    func mail(_ id: String, at: Double = 100) -> Mail { Mail(bot: "fern", id: id, chat: "a", text: "words of \(id)", who: "Mali", room: "", at: at, moved: at) }
    do {
      let b = try Buffer(f)
      func ids(_ s: Stand) throws -> [String] { try b.mails("fern", [s]).map(\.id) }
      for id in ["1000", "999", "1001"] { try b.add(mail(id)) }
      check("in the order of their numbers, also where one has a digit more", try ids(.waits) == ["999", "1000", "1001"], try ids(.waits))
      _ = try b.give([mail("999")], as: "AAAAAA", at: 101); try b.add(mail("999", at: 102))
      check("the gateway gives one again that is on its way: it stays as it is", try ids(.given) == ["999"] && ids(.waits) == ["1000", "1001"], try ids(.waits))
      try b.back("AAAAAA", at: 103); _ = try b.give([mail("999")], as: "BBBBBB", at: 104)
      check("it went out twice: an answer to the first number finds it", try b.piece("AAAAAA").map(\.id) == ["999"] && b.piece("BBBBBB").map(\.id) == ["999"])
      try b.move("AAAAAA", to: .answered, at: 105); try b.move("BBBBBB", to: .heard, quiet: true, at: 106); try b.add(mail("999", at: 107))
      check("answered stays answered, whatever is seen or given later", try ids(.answered) == ["999"], try b.piece("BBBBBB"))
      try b.tidy(100 + 8 * 86400)
      check("after a week what is through is gone, and what waits is not", try ids(.answered) == [] && ids(.waits) == ["1000", "1001"], try ids(.waits))
      try b.drop("fern", "1000", at: 108)
      check("one that was taken out meanwhile does not go along", try b.give([mail("1000"), mail("1001")], as: "CCCCCC", at: 109).map(\.id) == ["1001"])
    } catch { check("the buffer: \(error)", false) }
    return failed + MoreCheck.run()
  }
}

/// what the other checks of the rules let pass, found by breaking the app on purpose
enum MoreCheck {
  static func run() -> Int32 {
    var failed: Int32 = 0
    func check(_ what: String, _ ok: Bool, _ more: Any? = nil) { print("\(ok ? "ok   " : "FAIL ") \(what)\(ok ? "" : "   \(more ?? "")")"); if !ok { failed += 1 } }
    func mail(_ n: Int, _ text: String = "hello", at: Double = 0, moved: Double = 0) -> Mail { Mail(bot: "fern", id: "\(n)", chat: "a", text: text, who: "Mali", room: "", at: at, moved: moved) }
    let long = String(repeating: "x", count: 3000), free = Doing.free(since: 0), three = [mail(1, long), mail(2, long), mail(3)]
    check("a short one does not pass a long one before it", Dispatcher.decide(three, isOpen: false, free, Rule(), now: 100) == .go([three[0]]))
    check("at a limit: until then, whether it may be woken or not", Dispatcher.decide([mail(1)], isOpen: false, .limit(until: 500, isTold: true), Rule(), now: 100) == .wait(.limit(until: 500, isTold: true), until: 500))
    check("24 hours from when it came, not from when it last went on", Dispatcher.expired([mail(1, at: 0, moved: 80_000)], Rule(), now: 86_401).count == 1)
    check("letters that a model reads and nobody sees are taken out", Letter.clean("a\u{E0041}b\u{200F}c\u{2066}d\u{FEFF}e") == "abcde", Letter.clean("a\u{E0041}b\u{200F}c\u{2066}d\u{FEFF}e").debugDescription)
    check("a name of 200 letters is cut", Letter.name(String(repeating: "n", count: 200)).count == 40)
    let day = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000)).timeIntervalSince1970
    func hm(_ s: String) -> DateComponents? { Glance.limit("You've hit your limit · resets " + s, said: day + 3600, now: day + 3600).map { Calendar.current.dateComponents([.hour, .minute], from: Date(timeIntervalSince1970: $0.until)) } }
    check("a limit until 6:30pm, 12pm and 12am", hm("6:30pm")?.minute == 30 && hm("12pm")?.hour == 12 && hm("12am")?.hour == 0, [hm("6:30pm"), hm("12pm"), hm("12am")])
    check("the words of an answer are kept from the shell", Letter.words([mail(1)], piece: "K3F7Q2", command: "/x/discord").contains("- <<'K3F7Q2' then"))
    return failed
  }
}
