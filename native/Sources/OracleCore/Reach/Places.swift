import Foundation

// One oracle lives in many places. A SOUL is the oracle: its repo, "demo-co/solis-oracle", the same on every computer. A BODY is one
// session of it: an account on a computer, a herdr session there, a pane. Two bodies of one soul do not know what the other was told.

/// an account on a computer that has oracles: this one, or one that ssh reaches
public struct Account: Codable, Hashable, Sendable, Identifiable {
  /// what ssh is given, "kim@attic.example", with its port when it is not the usual one ("oracle@attic.example:2230": a box on that computer);
  /// "" is this account on this computer
  public var target: String
  public var id: String { target }
  public var isHere: Bool { target.isEmpty }
  public init(_ target: String) { self.target = target }
  /// the port behind the name, and what stands before it
  public var port: Int? { target.wholeMatch(of: /[^:]+:(\d{1,5})/).flatMap { Int($0.1) }.flatMap { (1...65535).contains($0) ? $0 : nil } }
  public var address: String { port == nil ? target : String(target.prefix { $0 != ":" }) }
  /// What the person calls that computer: "attic" for kim@attic.example. A laptop's own name for itself may be a long one. nil: its address has no name in it,
  /// or it is a box on that computer: that one has a name of its own
  public var called: String? {
    guard !isHere, port == nil, let h = target.split(separator: "@").last?.split(separator: ".").first.map({ $0.lowercased() }), h != "localhost", h.contains(where: \.isLetter) else { return nil }
    return h
  }
  /// ssh reads a word that begins with "-" as an option, and the rest goes into a command line
  public var isSafe: Bool { isHere || address.range(of: #"^[A-Za-z0-9_][A-Za-z0-9_.-]*(@[A-Za-z0-9][A-Za-z0-9.-]*)?$"#, options: .regularExpression) != nil }
}

/// one session of an oracle, where it runs
public struct Body: Codable, Identifiable, Equatable, Sendable {
  /// the session as the store knows it. The same conversation open in a second place has its place behind it: "<session>@<place>"
  public var id: String
  /// Claude Code's own id of the conversation
  public var session: String
  public var account: Account
  public var user: String
  public var host: String
  public var hsession: String
  public var pane: String
  /// its name in herdr, when it has one
  public var name: String?
  /// the terminal's title: what it is about
  public var title: String
  public var agent: String
  /// herdr's word: working, idle, done, blocked, unknown
  public var status: String
  public var cwd: String
  /// the transcript: bytes, and ms since epoch
  public var size: Double = 0
  public var changed: Double = 0
  /// it sleeps since then, ms: we let it sleep and know how it is woken (Sleeping.swift)
  public var slept: Double?
  /// the room it sat in when it went to sleep
  public var den: DenMark?
  /// which one it is in its herdr session, from the top, as the person has put them there
  public var seat: Int?
  /// what herdr calls its space, where somebody else is awake beside it
  public var room: String?
  /// the same conversation is open in another pane as well: two writers of one transcript
  public var isTwin = false
  /// where its transcript lies, when herdr tells it (omp). nil: where Claude Code and Codex keep theirs
  var file: String?
  public var chat: ChatID { "s:" + id }
  /// "ada@garden/library"
  public var place: String { "\(user)@\(host)/\(hsession)" }
  public var computer: String { "\(user)@\(host)" }
  public var soul: String { Soul.key(cwd) }
  /// purrbot's three words for herdr's five
  var state: String { status == "working" ? "work" : status == "blocked" ? "need" : "idle" }
  /// what runs in a worktree, "fix-login"
  public var worktree: String? { Soul.work(cwd) }
  /// Where somebody is, whatever session goes on there: a pin outlives a /clear. The same in every app and on every device
  public var spot: String { "\(soul)@\(place)" + (worktree.map { "#\($0)" } ?? "") }
}

public struct Soul: Identifiable, Equatable, Sendable {
  /// "demo-co/solis-oracle"
  public var id: String
  public var name: String
  /// always in the same order: a tab must not move while one reaches for it
  public var bodies: [Body]
  public init(id: String, name: String, bodies: [Body]) { (self.id, self.name, self.bodies) = (id, name, bodies) }
  /// "white, m5"
  public var hosts: [String] { var seen: Set<String> = []; return bodies.map(\.host).filter { seen.insert($0).inserted } }

  /// A team keeps its members in its own repo, each in a worktree that bears the member's name: "garden-team/wt/fern-oracle" is the home of fern-oracle,
  /// with its own name and picture, and no work of the team. nil: an ordinary folder
  static func member(_ cwd: String) -> String? {
    let parts = cwd.split(separator: "/").map(String.init)
    guard let i = parts.firstIndex(of: "wt"), i > 0, parts.count > i + 1, parts[i - 1].hasSuffix("-team"), parts[i + 1].hasSuffix("-oracle") else { return nil }
    return (i > 2 && parts[i - 3] == "github.com" ? parts[i - 2] + "/" : "") + parts[i + 1]
  }
  /// which worktree of its owner this is, "fix-login"; nil: the owner's own folder
  public static func work(_ cwd: String) -> String? {
    if member(cwd) != nil { return nil }
    for mark in ["/wt/", "/.claude/worktrees/", "/.herdr/worktrees/"] { if let r = cwd.range(of: mark) { return (String(cwd[r.upperBound...]) as NSString).lastPathComponent } }
    return nil
  }
  /// whose folder this is. A worktree belongs to its repo; herdr's own worktrees are named after the repo only
  public static func key(_ cwd: String) -> String {
    if let m = member(cwd) { return m }
    let parts = cwd.split(separator: "/").map(String.init)
    if let i = parts.lastIndex(of: "github.com"), parts.count > i + 2 { return parts[i + 1] + "/" + parts[i + 2] }
    if let i = parts.firstIndex(of: "worktrees"), i > 0, parts[i - 1] == ".herdr", parts.count > i + 1 { return parts[i + 1] }
    // (a repo may lie anywhere: "/srv/garden/wt/fix-gate" is a work of garden)
    for mark in ["/wt/", "/.claude/worktrees/"] { if let r = cwd.range(of: mark), r.lowerBound > cwd.startIndex { return key(String(cwd[..<r.lowerBound])) } }
    return parts.last ?? "/"
  }
  /// every soul of these bodies, by name. A herdr worktree, which says only "solis-oracle", goes to the one repo of that name
  /// names: what the person calls them, by their id
  public static func all(_ bodies: [Body], names: [String: String] = [:]) -> [Soul] {
    var by = Dictionary(grouping: bodies, by: \.soul)
    for k in by.keys where !k.contains("/") {
      let of = by.keys.filter { $0.hasSuffix("/" + k) }
      if of.count == 1, let some = by.removeValue(forKey: k) { by[of[0]]! += some }
    }
    return by.map { k, b in
      Soul(id: k, name: names[k] ?? OracleStore.title((k as NSString).lastPathComponent), bodies: b.sorted { ($0.worktree == nil ? 0 : 1, $0.account.isHere ? 0 : 1, $0.host, $0.place, $0.pane) < ($1.worktree == nil ? 0 : 1, $1.account.isHere ? 0 : 1, $1.host, $1.place, $1.pane) })
    }.sorted { ($0.name.lowercased(), $0.id) < ($1.name.lowercased(), $1.id) }
  }
}

/// how one account answered the last time it was asked
public struct AccountState: Codable, Identifiable, Equatable, Sendable {
  public enum Answer: Codable, Equatable, Sendable { case asking, ok, failed(String) }
  public var account: Account
  public var user: String
  public var host: String
  public var answer: Answer
  public var bodies: Int
  /// the herdr sessions that run there, also those without anybody in them
  public var sessions: [String]?
  /// what kind of computer it is
  public var kind: Kind?
  /// Those of its herdr sessions that stand in the list of machines at the side of herdr: where, and what the person calls them. nil: that list is empty
  public var lines: [String: Line]?
  public struct Line: Codable, Equatable, Sendable { public var at: Int, name: String; public init(at: Int, name: String) { (self.at, self.name) = (at, name) } }
  /// It does not answer now, and did so last at this time (ms since epoch). What it told then is still shown: a computer that is busy for a minute is not gone
  public var silent: Double?
  /// for so many seconds. nil: it answers, or missed only a look or two
  public var quiet: Double? { silent.map { Date.now.timeIntervalSince1970 - $0 / 1000 }.flatMap { $0 > Self.grace ? $0 : nil } }
  /// (a check does not wait that long)
  public nonisolated(unsafe) static var grace = 45.0
  public enum Kind: String, Codable, Sendable { case laptop, mini, studio, imac, macpro, pc, server }
  public var id: String { account.id }
  /// it answers, but there is no herdr (Scripts.look)
  public var lacksHerdr: Bool { if case .failed(let why) = answer { why.contains("herdr is not installed") } else { false } }
}

/// what of it somebody can see: all but the size and the time of the transcript
extension Body { var seen: Body { var b = self; (b.size, b.changed) = (0, 0); return b } }
extension Soul { var seen: Soul { var s = self; s.bodies = s.bodies.map(\.seen); return s } }
