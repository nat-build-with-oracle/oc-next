import Foundation
@testable import OracleCore

/// made-up computers that count who looks at them, and put the number of the look before every title
private final class Looked: Shell, @unchecked Sendable {
  private let inner = DemoShell(english: true), lock = NSLock(), tag: String
  private var n: [Account: Int] = [:]
  init(_ tag: String) { self.tag = tag }
  func at(_ a: Account) -> Int { lock.withLock { n[a] ?? 0 } }
  func run(_ script: String, in a: Account, wait: Double, feed: Data?) async throws -> Data {
    guard Scripts.isLook(script) else { return try await inner.run(script, in: a, wait: wait, feed: feed) }
    let k = lock.withLock { n[a, default: 0] += 1; return n[a]! }
    let key = #""terminal_title_stripped":""#
    return Data(String(decoding: try await inner.run(script, in: a, wait: wait, feed: feed), as: UTF8.self).replacing(key, with: "\(key)\(tag)\(k) ").utf8)
  }
}

//   ShareTry --looks      what Oracle Desk takes from Oracle One of its look at another computer, and what it does not (Overheard.swift). No window, a few seconds
func looksAreShared() async -> Never {
  let home = FileManager.default.temporaryDirectory.appending(path: "looks-\(getpid())"), folder = home.appending(path: "looks"), fm = FileManager.default
  try? fm.createDirectory(at: home, withIntermediateDirectories: true)
  let a = Account("kim@attic.example"), here = Account("")
  func world(_ part: Overheard.Part?, _ tag: String) -> (Reach, Looked) { let s = Looked(tag); return (Reach(shell: s, file: nil, notes: home, places: DemoShell.places, looks: part.map { Overheard($0, beside: home) }), s) }
  let (one, oneShell) = world(.tells, "one"), (desk, deskShell) = world(.hears, "desk"), wants = Overheard(.hears, beside: home)
  func says(_ r: Reach) -> String { r.awake(a).first.map { String($0.title.prefix { $0 != " " }) } ?? "nobody" }
  func all() -> [URL] { ((try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []).filter { $0.lastPathComponent != "reader" } }
  func mode(_ u: URL) -> Int { ((try? fm.attributesOfItem(atPath: u.path))?[.posixPermissions] as? NSNumber)?.intValue ?? 0 }

  part("when One writes")
  await one.look(a, isRound: true)
  check("nobody reads: nothing is written", !fm.fileExists(atPath: folder.path))
  wants.wants(); await one.look(here, isRound: true)
  check("its own account is never written down", all().isEmpty)
  await one.look(a, isRound: true)
  check("with a reader the look at another computer is there", all().count == 1)
  guard let f = all().first, let whole = try? Data(contentsOf: f) else { print("\n\(good) ok, \(bad) failed"); exit(1) }
  check("for this account alone: 0600 in a folder 0700", mode(f) == 0o600 && mode(folder) == 0o700, String(mode(f), radix: 8) + " " + String(mode(folder), radix: 8))
  check("its name says nothing of the computer", !f.lastPathComponent.contains("attic"))

  part("what Desk takes")
  await desk.look(a, isRound: true)
  check("a round takes what One heard, and asks nobody", says(desk) == "one2" && deskShell.at(a) == 0, "\(says(desk)), \(deskShell.at(a)) looks")
  await desk.look(a, isRound: true)
  check("the same again: nothing new, and nobody is asked", says(desk) == "one2" && deskShell.at(a) == 0)
  await desk.look(a)
  check("after something was done it looks itself", says(desk) == "desk1" && deskShell.at(a) == 1, says(desk))
  await desk.look(a, isRound: true)
  check("and what One heard before that does not come back", says(desk) == "desk1" && deskShell.at(a) == 1, says(desk))
  await one.look(a, isRound: true); await desk.look(a, isRound: true)
  check("the next one of One counts again", says(desk) == "one3" && deskShell.at(a) == 1, says(desk))
  let b = desk.awake(a)[0]; await one.look(a, isRound: true); desk.forget(b); await desk.look(a, isRound: true)
  check("whoever was put to sleep does not come back out of an older look", !desk.awake(a).contains { $0.session == b.session })
  await desk.look(here, isRound: true)
  check("this account it looks at itself", deskShell.at(here) == 1)

  part("what it does not trust: then it looks itself, in the same round")
  let now = Date.now.timeIntervalSince1970, end = whole.firstIndex(of: 10)!, said = Data(whole[whole.index(after: end)...]), gone = Process()
  gone.executableURL = URL(filePath: "/usr/bin/true"); try? gone.run(); gone.waitUntilExit()
  func head(_ began: Double, _ ended: Double, words: String = Overheard.words, pid: Int32 = getpid()) -> Data { Data("\(words) \(pid) \(began) \(ended)\n".utf8) + said }
  let t = now + 0.01
  for (what, d, takes) in [
    ("(control) a good one is taken", { let t = Date.now.timeIntervalSince1970; return head(t, t) }, true),
    ("one that is \(Int(Overheard.oldest)) seconds old", { head(t - Overheard.oldest - 1, t - 1) }, false),
    ("one from tomorrow", { head(t + 86400, t + 86400) }, false),
    ("one of a One that has ended", { let t = Date.now.timeIntervalSince1970; return head(t, t, pid: gone.processIdentifier) }, false),
    ("one of another version, whose look asks for something else", { let t = Date.now.timeIntervalSince1970; return head(t, t, words: "0123456789abcdef") }, false),
    ("half a one", { Data(whole.prefix(20)) }, false),
    ("one that says nothing", { let t = Date.now.timeIntervalSince1970; return Data("\(Overheard.words) \(getpid()) \(t) \(t)\nnothing\n".utf8) }, false),
  ] as [(String, () -> Data, Bool)] {
    let (r, s) = world(.hears, "own"); try? d().write(to: f, options: .atomic); await r.look(a, isRound: true)
    check(what, takes ? s.at(a) == 0 && says(r).hasPrefix("one") : s.at(a) == 1 && says(r) == "own1", "\(says(r)), \(s.at(a)) looks")
  }
  try? fm.removeItem(at: f)
  let (r, s) = world(.hears, "own"); await r.look(a, isRound: true); check("none at all", s.at(a) == 1 && says(r) == "own1")
  let (alone, its) = world(nil, "own"); await one.look(a); await alone.look(a, isRound: true); check("an app that has no part in it looks itself", its.at(a) == 1)
  let old = Date.now.timeIntervalSince1970 - 9; try? head(old, old + 1).write(to: f, options: .atomic)
  let (late, _) = world(.hears, "own"); await late.look(a, isRound: true); late.publish(); try? await Task.sleep(for: .milliseconds(100))
  check("what is nine seconds old counts as heard eight seconds ago, not now", late.heardAt(a).map { abs($0 / 1000 - old - 1) < 0.01 } == true)

  part("when the reader has gone")
  utimes(folder.appending(path: "reader").path, [timeval(tv_sec: Int(now) - 20, tv_usec: 0), timeval(tv_sec: Int(now) - 20, tv_usec: 0)])
  try? fm.removeItem(at: f); await one.look(a, isRound: true)
  check("One writes nothing any more", all().isEmpty)
  check("nothing half-written stays behind", ((try? fm.contentsOfDirectory(atPath: folder.path)) ?? []) == ["reader"])
  _ = oneShell; try? fm.removeItem(at: home)
  print("\n\(good) ok, \(bad) failed"); exit(Int32(bad))
}
