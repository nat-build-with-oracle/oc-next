import OracleCore
import OracleKit
import SwiftUI

/// what a session does, the most pressing first
enum Mood: Int, CaseIterable {
  case needs, works, done, free
  init(_ b: OracleCore.Body) { self = b.status == "blocked" ? .needs : b.status == "working" ? .works : b.status == "done" ? .done : .free }
  var ink: Color { switch self { case .needs: T.needs; case .works: T.works; case .done: T.done; case .free: T.free } }
  @MainActor var words: String { BodyState.words(["blocked", "working", "done", "idle"][rawValue]) }
}
typealias Session = OracleCore.Body
extension [OracleCore.Body] {
  func count(_ m: Mood) -> Int { count { Mood($0) == m } }
  /// what presses stands on top, then by name
  func sorted(names: [String: String]) -> [Session] { sorted { (Mood($0).rawValue, (names[$0.id] ?? "").lowercased(), $0.place, $0.pane) < (Mood($1).rawValue, (names[$1.id] ?? "").lowercased(), $1.place, $1.pane) } }
}

/// a herdr session in an account: those who sit together in one terminal window
struct Crew: Identifiable {
  let account: Account, user: String, host: String, session: String
  let sessions: [Session]
  var id: String { "\(user)@\(host)/\(session)" }
}

/// a computer, with all its accounts
struct Machine: Identifiable {
  let id: String
  let isHere: Bool
  let accounts: [AccountState]
  let crews: [Crew]
  var sessions: [Session] { crews.flatMap(\.sessions) }
  /// those with somebody in them; an empty one only shows where a new session goes
  var busy: [Crew] { crews.filter { !$0.sessions.isEmpty } }
  /// nobody there answers
  var isLost: Bool { !accounts.isEmpty && accounts.allSatisfy { if case .failed = $0.answer { true } else { false } } }
  /// its sign, by what kind of computer it is
  var symbol: String { accounts.lazy.compactMap(\.kind).first?.symbol ?? "desktopcomputer" }
  var isAsking: Bool { accounts.contains { $0.answer == .asking } && sessions.isEmpty }
  var troubles: [(user: String, why: String)] { accounts.compactMap { a in if case .failed(let why) = a.answer { (a.user, why) } else { nil } } }
}

/// a session, and the computer it is on
struct Placed: Identifiable { let session: Session, machine: Machine; var id: String { session.id } }

extension OracleCore.Body {
  /// what it does in a worktree, and what its terminal says. One Latin word is only a name once more; Thai is written without spaces
  @MainActor func about(_ me: String) -> String {
    let job = job(me), title = (title.contains(" ") || title.isThai) && title != job ? title : nil
    return [job, title].compactMap { $0 }.joined(separator: " · ")
  }
}

/// how far everything is unfolded
enum Level: String, CaseIterable {
  case computers, teams, sessions
  @MainActor var words: String { switch self { case .computers: L("เครื่อง", "Computers"); case .teams: L("ทีม", "Teams"); case .sessions: "Session" } }
  var symbol: String { switch self { case .computers: "desktopcomputer"; case .teams: "person.2"; case .sessions: "square.grid.2x2" } }
}

/// what the window shows. Everything about the computers comes out of the core's board; here is only what is unfolded, and the session being opened
@MainActor @Observable final class Desk {
  @ObservationIgnored let reach: any Reaching
  @ObservationIgnored private let remembers: Bool
  @ObservationIgnored private let steady = Steady()
  @ObservationIgnored private var asked = true
  /// The teams of every computer stand there at first, and who is in them when one opens a team. Another level unfolds or folds all of it
  private(set) var level: Level { didSet { if remembers { UserDefaults.standard.set(level.rawValue, forKey: "level") } } }
  /// computers and teams that somebody opened or closed by hand, other than the level has them
  private(set) var turned: Set<String> { didSet { if remembers { UserDefaults.standard.set(turned.sorted(), forKey: "turned") } } }
  /// a new session on its way; nil: everything there is
  private(set) var opener: Opener?
  /// one that was just opened, or that somebody wants to be seen: marked for a moment
  private(set) var fresh: String?
  /// who works is told on top; false: somebody put that away
  var showsWork: Bool { didSet { if remembers { UserDefaults.standard.set(showsWork, forKey: "work") } } }
  /// what an AI did here a moment ago, and how to take it back (Control.swift)
  var told: Told?
  struct Told: Identifiable { let id = UUID(); var face: Face, who: String, what: String, undo: (() -> Void)? }

  init(_ reach: any Reaching, remembers: Bool) {
    self.reach = reach
    self.remembers = remembers
    level = (remembers ? UserDefaults.standard.string(forKey: "level") : nil).flatMap(Level.init) ?? .teams
    showsWork = !remembers || UserDefaults.standard.object(forKey: "work") as? Bool ?? true
    turned = remembers ? Set(UserDefaults.standard.stringArray(forKey: "turned") ?? []) : []
  }
  /// The core looks around for as long as somebody listens. (On an iPad the store does: it knows how to come back after a sleep)
  func watch() async { while !Task.isCancelled { do { for try await _ in reach.events() {} } catch {}; try? await Task.sleep(for: .seconds(2)) } }

  /// the account one sits at: only other names are told
  var me: String { reach.board.accounts.first { $0.account.isHere }?.user ?? "" }
  /// what an oracle is called, by the id of its session
  var names: [String: String] { Dictionary(reach.board.souls.flatMap { s in s.bodies.map { ($0.id, s.name) } }, uniquingKeysWith: { a, _ in a }) }

  /// the one with most sessions on top; those that do not answer last
  var machines: [Machine] {
    let b = reach.board, awake = b.souls.flatMap(\.bodies).filter { !$0.pane.isEmpty }, here = b.accounts.first { $0.account.isHere }?.host ?? "", names = names
    // another account of this very computer, that has not said yet what it is called
    func host(_ a: AccountState) -> String { ["localhost", "127"].contains(a.host) ? here : a.host }
    return Dictionary(grouping: b.accounts, by: host).filter { !$0.key.isEmpty }.map { h, accounts in
      let crews = accounts.flatMap { a in
        let own = awake.filter { $0.account == a.account }, all = Set((a.sessions ?? []) + own.map(\.hsession))
        return all.map { s in Crew(account: a.account, user: a.user, host: h, session: s, sessions: own.filter { $0.hsession == s }.sorted(names: names)) }
      }
      return Machine(id: h, isHere: h == here, accounts: accounts, crews: crews.sorted { ($1.sessions.count, $0.session, $0.user) < ($0.sessions.count, $1.session, $1.user) })
    }.sorted { ($0.isLost ? 1 : 0, $1.sessions.count, $0.id) < ($1.isLost ? 1 : 0, $0.sessions.count, $1.id) }
  }
  /// The same, but none moves under the pointer. Not before everybody has answered for the first time: the window may open under the pointer,
  /// and the order would stay as they happened to come in
  func rows(under pointer: Bool) -> [Machine] {
    let all = machines, asks = all.flatMap(\.accounts).contains { $0.answer == .asking }
    defer { asked = asks }
    return steady.order(all, still: pointer && !asks && !asked)
  }
  /// "library", or "library ada" where it is somebody else's account
  func called(_ c: Crew) -> (name: String, user: String?) { (c.session, c.user == me ? nil : c.user) }

  func isOpen(_ m: Machine) -> Bool { (level != .computers) != turned.contains(m.id) }
  func isOpen(_ c: Crew) -> Bool { (level == .sessions) != turned.contains(c.id) }
  func turn(_ id: String) { turned.formSymmetricDifference([id]) }
  func show(_ l: Level, turned: Set<String> = []) { level = l; self.turned = turned }
  func face(_ s: Session) -> Face { (reach.board.soul(of: s.chat) ?? Soul(id: s.soul, name: names[s.id] ?? s.soul, bodies: [])).face(reach.board) }
  func face(_ f: Folder) -> Face { Soul(id: f.soul, name: f.name, bodies: []).face(reach.board) }

  // ── who works, and who is pinned ──
  /// whoever waits for the person comes first
  var busy: [Placed] {
    let names = names
    return machines.flatMap { m in m.sessions.filter { [.needs, .works].contains(Mood($0)) }.map { Placed(session: $0, machine: m) } }
      .sorted { (Mood($0.session).rawValue, (names[$0.id] ?? "").lowercased(), $0.id) < (Mood($1.session).rawValue, (names[$1.id] ?? "").lowercased(), $1.id) }
  }
  /// The same pins as in Oracle One, on this Mac and on every device that asks it
  private var files: Files { Boot.shared.store.files }
  var pins: [Placed] {
    let order = Dictionary(files.state.pinned.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
    return machines.flatMap { m in m.sessions.compactMap { s in order[s.spot] == nil ? nil : Placed(session: s, machine: m) } }.sorted { (order[$0.session.spot]!, $0.session.pane) < (order[$1.session.spot]!, $1.session.pane) }
  }
  /// a click on somebody: the chat in Oracle One, else their place on this page
  func go(to s: Session) { if OneApp.shared.canOpen { OneApp.shared.open(s.chat) } else { point(at: s) } }
  func isPinned(_ s: Session) -> Bool { files.state.pinned.contains(s.spot) }
  func pin(_ s: Session, _ on: Bool) { let k = s.spot; files.update { st in st.pinned.removeAll { $0 == k }; if on { st.pinned.append(k) } } }
  /// another app of this Mac may have changed them
  func reread() { files.reload() }

  // ── a new session ──
  func start(_ machine: Machine? = nil, _ crew: Crew? = nil) { opener = Opener(self, machine?.id, crew?.id) }
  func leave() { opener = nil }
  /// it is there: its computer and its herdr session are unfolded, and it is marked for some seconds
  func arrived(_ b: Session) { opener = nil; point(at: b) }
  func point(at b: Session) {
    if let m = machines.first(where: { $0.id == b.host }), !isOpen(m) { turn(m.id) }
    // (a herdr session that was empty until now stands in the list with the next look)
    if (level == .sessions) == turned.contains(b.place) { turn(b.place) }
    fresh = b.id
    Task { try? await Task.sleep(for: .seconds(6)); if fresh == b.id { fresh = nil } }
  }
}
