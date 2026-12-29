import AppKit
import OracleCore
import OracleKit

// How an AI on this Mac works this app: `desk pin homekeeper@studio` in a terminal, or the same as tools (MCP). The app listens on a socket in its own
// folder, which only this account can open; nothing of it is reachable from another computer. It arranges what one sees. It opens no session until
// the person presses the button (unless they allowed it in the settings), never says that a folder may be trusted, and closes nothing. What it does
// with notes is in NoteWords.swift, and with the cards of the board in CardWords.swift.

/// what is asked for. from: the folder of the one who asks, and by that its name
struct Wish: Codable, Sendable { var `do`: String; var who: String?; var level: String?; var on: String?; var team: String?; var oracle: String?; var first: String?; var from: String?; var note: NoteWords?; var card: CardWords? }

/// the answer, as JSON
enum Reply: Sendable {
  case fine(String), no(String, [String]), all(Data)
  var data: Data {
    struct Fine: Encodable { var ok = true; var said: String }
    struct No: Encodable { var error: String; var these: [String]? }
    let e = JSONEncoder()
    // (sorted: the word "error" stands first, and by that the other end knows a no)
    e.outputFormatting = [.withoutEscapingSlashes, .sortedKeys]
    switch self {
    case .fine(let s): return (try? e.encode(Fine(said: s))) ?? Data()
    case .no(let s, let these): return (try? e.encode(No(error: s, these: these.isEmpty ? nil : these))) ?? Data()
    case .all(let d): return d
    }
  }
}

/// a socket for this account alone: one line in, one line out
final class Control: @unchecked Sendable {
  @MainActor static var path: String { ProcessInfo.processInfo.environment["OC_NEXT_DESK_SOCK"] ?? Boot.shared.store.files.folder.appending(path: "desk.sock").path }
  private let fd: Int32, answer: @Sendable (Wish) async -> Reply
  /// nil: another copy of the app has it
  init?(_ path: String, answer: @escaping @Sendable (Wish) async -> Reply) {
    if let other = Self.line(to: path) { close(other); return nil }
    unlink(path)
    let s = socket(AF_UNIX, SOCK_STREAM, 0)
    // from its first moment for this account only
    let was = umask(0o177)
    defer { umask(was) }
    guard s >= 0, Self.with(path, { bind(s, $0, $1) }) == 0, listen(s, 8) == 0 else { if s >= 0 { close(s) }; return nil }
    (fd, self.answer) = (s, answer)
    Thread.detachNewThread { [self] in while true { let c = accept(fd, nil, nil); if c < 0 { if errno == EINTR { continue }; return }; Thread.detachNewThread { self.serve(c) } } }
  }
  private func serve(_ c: Int32) {
    guard let d = Self.read(c), let w = try? JSONDecoder().decode(Wish.self, from: d) else { Self.write(c, Reply.no("not understood", []).data); close(c); return }
    Task { let r = await answer(w); Self.write(c, r.data); close(c) }
  }
  // ── both ends ──
  private static func with(_ path: String, _ go: (UnsafePointer<sockaddr>, socklen_t) -> Int32) -> Int32 {
    var a = sockaddr_un()
    a.sun_family = sa_family_t(AF_UNIX)
    guard path.utf8.count < MemoryLayout.size(ofValue: a.sun_path) else { errno = ENAMETOOLONG; return -1 }
    withUnsafeMutableBytes(of: &a.sun_path) { $0.copyBytes(from: path.utf8) }
    return withUnsafePointer(to: &a) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { go($0, socklen_t(MemoryLayout<sockaddr_un>.size)) } }
  }
  static func line(to path: String) -> Int32? { let s = socket(AF_UNIX, SOCK_STREAM, 0); guard s >= 0 else { return nil }; if with(path, { connect(s, $0, $1) }) == 0 { return s }; close(s); return nil }
  /// up to the end of the line, and no more than somebody could mean
  static func read(_ c: Int32, most: Int = 4_000_000) -> Data? {
    var d = Data(), part = [UInt8](repeating: 0, count: 65536), wait = timeval(tv_sec: 60, tv_usec: 0)
    setsockopt(c, SOL_SOCKET, SO_RCVTIMEO, &wait, socklen_t(MemoryLayout<timeval>.size))
    while d.count < most { let n = Darwin.read(c, &part, part.count); if n <= 0 { break }; d.append(contentsOf: part[0..<n]); if part[n - 1] == 10 { break } }
    return d.isEmpty ? nil : d
  }
  static func write(_ c: Int32, _ d: Data) {
    signal(SIGPIPE, SIG_IGN)
    (d + Data([10])).withUnsafeBytes { b in var at = 0; while at < b.count { let n = Darwin.write(c, b.baseAddress! + at, b.count - at); if n <= 0 { return }; at += n } }
  }
}

extension Desk {
  /// whom a word means: "homekeeper", "homekeeper@studio", "homekeeper@studio/home", or the id of a session
  func find(_ word: String) -> [Placed] {
    let all = machines.flatMap { m in m.sessions.map { Placed(session: $0, machine: m) } }, names = names
    if let one = all.first(where: { $0.id == word }) { return [one] }
    func plain(_ s: String) -> String { let t = s.lowercased().split { !$0.isLetter && !$0.isNumber }.joined(separator: "-"); return t.hasSuffix("-oracle") ? String(t.dropLast(7)) : t }
    let p = word.split(separator: "@", maxSplits: 1).map(String.init), place = p.count > 1 ? p[1].split(separator: "/", maxSplits: 1).map { $0.lowercased() } : [], who = plain(p.first ?? "")
    return all.filter { x in
      [names[x.id] ?? "", (x.session.soul as NSString).lastPathComponent, x.session.name ?? ""].contains { plain($0) == who }
        && (place.isEmpty || x.machine.id.lowercased() == place[0]) && (place.count < 2 || x.session.hsession.lowercased() == place[1])
    }
  }
  /// how one says whom exactly
  func address(_ p: Placed) -> String { "\((names[p.id] ?? p.session.soul).lowercased().replacingOccurrences(of: " ", with: "-"))@\(p.machine.id)/\(p.session.hsession)" }

  func answer(_ w: Wish) async -> Reply {
    guard Allow.shared.commands else { return .no("the person does not let an AI work this app (Settings)", []) }
    // the window may just have been opened (the notes need no computer to answer)
    let ofNotes = w.do.hasPrefix("note_") || w.do.hasPrefix("card_") || w.do == "board_share"
    for _ in 0..<60 where !ofNotes && machines.allSatisfy(\.isAsking) { try? await Task.sleep(for: .milliseconds(200)) }
    // (a worktree of herdr says only "solis-oracle": it is the one soul of that name)
    let key = w.from.map(Soul.key), by = key.flatMap { k in let all = reach.board.souls, like = all.filter { $0.id.hasSuffix("/" + k) }; return all.first { $0.id == k } ?? (like.count == 1 ? like[0] : nil) }
    func tell(_ what: String, _ undo: (() -> Void)? = nil) { told = Told(face: by?.face(reach.board) ?? Face(emoji: "AI", color: "#4E6470", image: nil), who: by?.name ?? (ofNotes ? key.map { ($0 as NSString).lastPathComponent } : nil) ?? "AI", what: what, undo: undo) }
    if let c = w.card { return await carded(w.do, c, by: by?.name ?? key.map { soul(called: $0).name }, id: by?.id ?? key ?? "AI") { tell($0) } }
    if ofNotes { return noted(String(w.do.dropFirst(5)), w.note ?? NoteWords(), by: by?.id ?? key ?? "AI", tell: tell) }
    /// one, and not several
    func one() -> (Placed?, Reply) {
      guard let word = w.who, !word.isEmpty else { return (nil, .no("whom? for example homekeeper@studio", [])) }
      let hits = find(word)
      return hits.count == 1 ? (hits[0], .fine("")) : (nil, hits.isEmpty ? .no("nobody is called \(word)", []) : .no("\(word) is more than one: say which", hits.map { "\(address($0)) \($0.id)" }))
    }
    switch w.do {
    case "list": return .all(everything())
    case "pin", "unpin":
      let (p, no) = one(), on = w.do == "pin"
      guard let p else { return no }
      guard isPinned(p.session) != on else { return .fine("\(address(p)) \(on ? "is" : "is not") pinned already") }
      pin(p.session, on)
      tell(on ? L("ปักหมุด \(names[p.id] ?? "") ที่ \(p.machine.id)", "pinned \(names[p.id] ?? "") on \(p.machine.id)") : L("เลิกปักหมุด \(names[p.id] ?? "") ที่ \(p.machine.id)", "unpinned \(names[p.id] ?? "") on \(p.machine.id)")) { [weak self] in self?.pin(p.session, !on) }
      return .fine("\(on ? "pinned" : "unpinned") \(address(p))")
    case "show":
      let (p, no) = one()
      guard let p else { return no }
      guard opener == nil else { return .no("the person is opening a session right now", []) }
      point(at: p.session)
      tell(L("ให้ดู \(names[p.id] ?? "") ที่ \(p.machine.id)", "shows you \(names[p.id] ?? "") on \(p.machine.id)"))
      NSApp.requestUserAttention(.informationalRequest)
      return .fine("showing \(address(p))")
    case "level":
      guard let l = w.level.flatMap(Level.init) else { return .no("which level?", Level.allCases.map(\.rawValue)) }
      let was = (level, turned)
      show(l)
      tell(L("กางถึงระดับ\(l.words)", "unfolded as far as \(l.words.lowercased())")) { [weak self] in self?.show(was.0, turned: was.1) }
      return .fine("showing \(l.rawValue)")
    case "new": return await ready(w, tell: { tell($0) })
    default: return .no("I know list, pin, unpin, show, level, new, note, card and board", [])
    }
  }
  /// The page for a new session, filled in. The button is the person's
  private func ready(_ w: Wish, tell: (String) -> Void) async -> Reply {
    guard opener == nil else { return .no("the person is opening a session right now", []) }
    let there = machines.filter { !$0.isLost && !$0.crews.isEmpty }
    guard let m = there.first(where: { $0.id.lowercased() == w.on?.lowercased() }) else { return .no("on which computer?", there.map(\.id)) }
    var crew: Crew?
    if let t = w.team?.lowercased() { crew = m.crews.first { $0.session.lowercased() == t }; if crew == nil { return .no("in which team of \(m.id)?", m.crews.map(\.session)) } }
    guard let o = w.oracle, !o.isEmpty else { return .no("which oracle?", []) }
    start(m, crew)
    guard let page = opener else { return .no("not now", []) }
    for _ in 0..<150 where page.isLooking { try? await Task.sleep(for: .milliseconds(100)) }
    page.search = o
    let hits = page.found, exact = hits.filter { $0.soul.lowercased() == o.lowercased() || ($0.soul as NSString).lastPathComponent.lowercased() == o.lowercased() || $0.name.lowercased() == o.lowercased() }
    guard let f = exact.count == 1 ? exact[0] : hits.count == 1 ? hits[0] : nil else { leave(); return .no(hits.isEmpty ? "\(m.id) has no folder of \(o)" : "\(o) is more than one: say which", hits.prefix(12).map(\.soul)) }
    (page.folder, page.words) = (f, w.first ?? "")
    NSApp.requestUserAttention(.informationalRequest)
    guard Allow.shared.opens else {
      tell(L("เตรียม session ของ \(f.name) บน \(m.id) ไว้ให้ กดเปิดเมื่อพร้อม", "prepared a session of \(f.name) on \(m.id). Press Open when you are ready"))
      return .fine("the page is filled in: \(f.soul) on \(m.id). The person opens it, or not")
    }
    page.open()
    tell(L("เปิด session ของ \(f.name) บน \(m.id)", "opens a session of \(f.name) on \(m.id)"))
    for _ in 0..<700 where page.isBusy { try? await Task.sleep(for: .milliseconds(100)) }
    if opener == nil, let id = fresh, let s = machines.flatMap(\.sessions).first(where: { $0.id == id }) { return .fine("open: \(address(Placed(session: s, machine: m))) \(id)") }
    return .no("it is not open: the person has to look at the page", [])
  }
  /// every computer, team and session, for a program
  private func everything() -> Data {
    struct S: Encodable { var oracle, state, about, at, id: String; var pinned: Bool }
    struct T: Encodable { var name, account: String; var sessions: [S] }
    struct C: Encodable { var name: String; var kind: String?; var here, answers: Bool; var why: String?; var teams: [T] }
    struct A: Encodable { var sessions: Int; var working, waiting: Int; var computers: [C] }
    let all = machines, names = names, words = ["waiting", "working", "finished", "free"]
    let out = A(sessions: all.flatMap(\.sessions).count, working: all.flatMap(\.sessions).count(.works), waiting: all.flatMap(\.sessions).count(.needs), computers: all.map { m in
      C(name: m.id, kind: m.accounts.lazy.compactMap(\.kind).first?.rawValue, here: m.isHere, answers: !m.isLost, why: m.isLost ? m.troubles.first?.why : nil, teams: m.crews.map { c in
        T(name: c.session, account: c.user, sessions: c.sessions.map { S(oracle: names[$0.id] ?? $0.soul, state: words[Mood($0).rawValue], about: $0.about(me), at: address(Placed(session: $0, machine: m)), id: $0.id, pinned: isPinned($0)) })
      })
    })
    let e = JSONEncoder()
    e.outputFormatting = [.withoutEscapingSlashes, .sortedKeys]
    return (try? e.encode(out)) ?? Data()
  }
}

/// what the person lets an AI do here
@MainActor @Observable final class Allow {
  static let shared = Allow()
  private let d = UserDefaults.standard
  /// arrange the page
  var commands: Bool { didSet { d.set(commands, forKey: "aiCommands") } }
  /// open a session without a press of the button
  var opens: Bool { didSet { d.set(opens, forKey: "aiOpens") } }
  private init() { (commands, opens) = (UserDefaults.standard.object(forKey: "aiCommands") as? Bool ?? true, UserDefaults.standard.bool(forKey: "aiOpens")) }
}
