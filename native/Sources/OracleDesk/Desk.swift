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

/// what the window shows. Everything about the computers comes out of the core's board; here is only what is unfolded, and the session being opened
@MainActor @Observable final class Desk {
  @ObservationIgnored let reach: any Reaching
  @ObservationIgnored private let remembers: Bool
  @ObservationIgnored private let steady = Steady()
  @ObservationIgnored private var asked = true
  /// computers and herdr sessions that somebody folded; all the others show who is in them
  private(set) var folded: Set<String> { didSet { if remembers { UserDefaults.standard.set(folded.sorted(), forKey: "folded") } } }
  /// a new session on its way; nil: everything there is
  private(set) var opener: Opener?
  /// the one that was just opened: marked for a moment
  private(set) var fresh: String?

  init(_ reach: any Reaching, remembers: Bool) {
    self.reach = reach
    self.remembers = remembers
    folded = remembers ? Set(UserDefaults.standard.stringArray(forKey: "folded") ?? []) : []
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

  func isOpen(_ id: String) -> Bool { !folded.contains(id) }
  func fold(_ id: String) { folded.formSymmetricDifference([id]) }
  /// all: also what is inside of them. Folded, the computers alone are left
  func unfold(_ all: Bool) { folded = all ? [] : Set(machines.map(\.id)) }
  var isFolded: Bool { let m = machines.filter { !$0.busy.isEmpty }; return !m.isEmpty && m.allSatisfy { !isOpen($0.id) } }
  func face(_ s: Session) -> Face { (reach.board.soul(of: s.chat) ?? Soul(id: s.soul, name: names[s.id] ?? s.soul, bodies: [])).face(reach.board) }
  func face(_ f: Folder) -> Face { Soul(id: f.soul, name: f.name, bodies: []).face(reach.board) }

  // ── a new session ──
  func start(_ machine: Machine? = nil, _ crew: Crew? = nil) { opener = Opener(self, machine?.id, crew?.id) }
  func leave() { opener = nil }
  /// it is there: its computer and its herdr session are unfolded, and it is marked for some seconds
  func arrived(_ b: Session) {
    opener = nil
    folded.subtract([b.host, b.place])
    fresh = b.id
    Task { try? await Task.sleep(for: .seconds(6)); if fresh == b.id { fresh = nil } }
  }
}
