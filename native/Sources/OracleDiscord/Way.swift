import Foundation
import OracleCore

/// The way to an oracle: who lives in a folder, what they do at this very moment, words into their terminal, and whether those are there. Everything through what OracleCore offers to any app
@MainActor final class Way {
  let reach: Reach
  private let shell = RealShell()
  /// who had the last piece of a bot: "session pane conversation" (Buffer keeps it)
  var holder: [String: String] = [:]
  /// what was seen of each terminal last, and when
  private var seen: [String: (doing: Doing, at: Double)] = [:]
  private var real: [String: String] = [:]
  init(_ reach: Reach) { self.reach = reach }

  /// This account on this computer, and nobody else: the command an oracle answers with is here. So no other computer is asked, although the other apps know many.
  /// notes: the folder of the apps, where it stands who sleeps; this app writes nothing else there
  static func reach(in folder: URL, notes: URL) -> Reach {
    var here = Places()
    here.asksHerdr = false
    return Reach(shell: RealShell(), file: folder.appending(path: "places.json"), notes: notes, places: here, every: 60, panesOnly: true)
  }

  private func same(_ a: String, _ folder: String) -> Bool {
    if a == folder { return true }
    if real[a] == nil { real[a] = realpath(a, nil).map { p in defer { free(p) }; return String(cString: p) } ?? a }
    return real[a] == folder
  }
  private func bodies(_ b: Bot) -> [Body] { reach.board.souls.flatMap(\.bodies).filter { $0.account.isHere && $0.agent == "claude" && same($0.cwd, b.folder) } }
  /// The one that lives in this folder. Where there are two it is the one that had the last piece, as long as it is there: else one would be asked, and another one hears the rest
  func body(_ b: Bot) -> Body? {
    let all = bodies(b), awake = all.filter { !$0.pane.isEmpty }, had = (holder[b.id] ?? "").split(separator: " ").map(String.init)
    if had.count == 3, let it = awake.first(where: { $0.session == had[2] }) ?? awake.first(where: { $0.hsession == had[0] && $0.pane == had[1] }) { return it }
    return awake.first ?? all.first { $0.slept != nil }
  }

  /// Asks anew who is there, and waits for the answer, a few seconds at most. (Whoever wants more looks than before gets the first one at once)
  func look() async {
    let was = reach.board.looked, every = reach.every
    reach.every = every + 1; reach.every = every
    // (right after the start the list is empty because nobody has answered yet: that is not "nobody is there")
    for _ in 0..<100 { if reach.board.looked != was, knows || isMute { return }; try? await Task.sleep(for: .milliseconds(50)) }
  }
  /// this account has said who is there, at least once
  var knows: Bool { reach.board.accounts.contains { $0.account.isHere && $0.answer == .ok } }
  /// it was asked, and there was no answer: herdr is not there, or does not run
  var isMute: Bool { reach.board.accounts.contains { a in if a.account.isHere, case .failed = a.answer { true } else { false } } }
  /// once a minute while something waits or somebody looks at the window, else once in ten
  func rests(_ isCalm: Bool) { let e = isCalm ? 600.0 : 60; if reach.every != e { reach.every = e } }

  struct Sight { var body: Body? = nil; var glance: Glance? = nil; var doing: Doing }
  /// what this oracle does now: its own terminal is looked at, and nobody else's
  func sight(_ b: Bot) async -> Sight {
    var s = Sight(doing: .away)
    for isLast in [false, true] {
      let now = Date.now.timeIntervalSince1970, isOld = now - (reach.board.looked?.timeIntervalSince1970 ?? 0) > 5
      guard let x = body(b), !x.pane.isEmpty, Glance.isSafe(x) else {
        // (that nobody is there, or that it sleeps, may be old news)
        if !isLast, isOld { await look(); continue }
        s = Sight(body: body(b), doing: body(b)?.slept == nil ? .away : .asleep); break
      }
      guard let d = try? await shell.run(Glance.script(x), in: x.account, wait: 12, feed: nil) else { s = Sight(body: x, doing: .away); break }
      if let g = Glance.read(d, now: now) { s = Sight(body: x, glance: g, doing: g.doing(now)); break }
      // another conversation is in that pane by now
      if !isLast { await look() }
    }
    seen[b.id] = (s.doing, Date.now.timeIntervalSince1970)
    return s
  }
  /// for the pages: as it was seen last, by whichever look was the later one
  func doing(_ b: Bot) -> Doing {
    if let s = seen[b.id], s.at >= reach.board.looked?.timeIntervalSince1970 ?? 0 { return s.doing }
    guard let x = body(b) else { return .away }
    if x.pane.isEmpty { return .asleep }
    return x.status == "working" ? .works : x.status == "blocked" ? .asks : .free(since: x.changed / 1000)
  }
  /// which of these pieces stand in a conversation of this folder. nil: it could not be read
  func hears(_ pieces: [String], _ b: Bot) async -> Set<String>? {
    (try? await shell.run(Glance.hears(pieces, b.folder, bodies(b).map(\.session)), in: Account(""), wait: 20, feed: nil)).flatMap(Glance.heard)
  }
  func enter(_ b: Body) async { if Glance.isSafe(b) { _ = try? await shell.run(Glance.enter(b), in: b.account, wait: 8, feed: nil) } }
}
