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
  /// the one team of a computer that has no other: a list of one is no list, and its people stand there at once
  var only: Crew? { busy.count == 1 ? busy[0] : nil }
  /// nobody there answers
  var isLost: Bool { !accounts.isEmpty && accounts.allSatisfy { if case .failed = $0.answer { true } else { false } } }
  /// its sign, by what kind of computer it is
  var symbol: String { accounts.lazy.compactMap(\.kind).first?.symbol ?? "desktopcomputer" }
  /// It answered a moment ago, and does not now: it is shown as it was
  var isQuiet: Bool { !isLost && !accounts.isEmpty && accounts.allSatisfy { a in if case .failed = a.answer { true } else { a.quiet != nil } } }
  var isAsking: Bool { accounts.contains { $0.answer == .asking } && sessions.isEmpty }
  var troubles: [(user: String, why: String)] { accounts.compactMap { a in if case .failed(let why) = a.answer { (a.user, why) } else { a.quiet.map { _ in (a.user, "silent") } } } }
}

/// a session, and the computer it is on
struct Placed: Identifiable { let session: Session, machine: Machine; var id: String { session.id } }
/// An oracle that works or waits, or did so a while ago: once, in however many places it does. all: those places, and first the one that waits for the person
/// or was the last to stop
struct Busy: Identifiable {
  let id: String, all: [Placed]
  var first: Session { all[0].session }
  /// "attic", "attic, studio"
  var hosts: String { var seen: Set<String> = []; return all.map(\.machine.id).filter { seen.insert($0).inserted }.joined(separator: ", ") }
}

extension OracleCore.Body {
  /// what its terminal says, where that is more than a name once more: that is one Latin word, and Thai is written without spaces
  @MainActor func says(_ me: String) -> String? { (title.contains(" ") || title.isThai) && title != job(me) ? title : nil }
  /// what it does in a worktree, and what its terminal says
  @MainActor func about(_ me: String) -> String { [job(me), says(me)].compactMap { $0 }.joined(separator: " · ") }
}

/// one of the places an oracle is in. at: "attic", "garden ada"; what: its worktree, or else what its terminal is about
struct Spot: Identifiable {
  let session: Session, symbol: String, at: String, what: String, isJob: Bool, about: String
  var id: String { session.id }
  var words: String { "\(at) · \(what)" }
}

/// What one works on, wherever it runs: everybody whose repository has the same owner, or owners the person joined under one name. "": those
/// without a repository
struct Work: Identifiable {
  let owner: String, all: [Placed]
  /// the owners in it, and whether the person named or joined it
  var owners: [String] = [], isNamed = false
  var id: String { "work:" + owner }
  var sessions: [Session] { all.map(\.session) }
  /// the computers it is on, the one with most of it first
  var hosts: [String] { Dictionary(grouping: all, by: \.machine.id).sorted { ($1.value.count, $0.key) < ($0.value.count, $1.key) }.map(\.key) }
  /// who is on it, apart by computer and team: "attic library", "garden ada home". The teams of a computer stand together, the largest first
  @MainActor func places(_ desk: Desk) -> [(team: String, at: String, sessions: [Session])] {
    let many = Dictionary(grouping: sessions, by: desk.at).mapValues(\.count)
    return Dictionary(grouping: sessions, by: \.place).values.map { ($0[0].hsession, desk.at($0[0]), $0) }
      .sorted { (many[$1.1] ?? 0, $0.1, $1.2.count, $0.0) < (many[$0.1] ?? 0, $1.1, $0.2.count, $1.0) }
  }
  var users: [String] { Set(sessions.map(\.user)).sorted() }
  @MainActor var name: String { owner.isEmpty ? L("ไม่มี repo", "No repository") : owner }
}

/// how far everything is unfolded; or all of it by what one works on, across the computers; or what there is to do (Tasks.swift)
enum Level: String, CaseIterable {
  case computers, teams, sessions, works, tasks
  @MainActor var words: String { switch self { case .computers: L("เครื่อง", "Computers"); case .teams: L("ทีม", "Teams"); case .sessions: "Session"; case .works: L("งาน", "Works"); case .tasks: L("สิ่งที่ต้องทำ", "Tasks") } }
  var symbol: String { switch self { case .computers: "desktopcomputer"; case .teams: "person.2"; case .sessions: "square.grid.2x2"; case .works: "briefcase"; case .tasks: "checklist" } }
}

/// what the window shows. Everything about the computers comes out of the core's board; here is only what is unfolded, and the session being opened
@MainActor @Observable final class Desk {
  @ObservationIgnored let reach: any Reaching
  @ObservationIgnored let remembers: Bool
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
  /// cards a command is at now, by their id in small letters (CardWords.swift)
  @ObservationIgnored var busyCards: Set<String> = []
  /// what stands on the page of tasks beside the notes themselves
  let pad: TaskPad
  struct Told: Identifiable { let id = UUID(); var face: Face, who: String, what: String, undo: (() -> Void)? }

  init(_ reach: any Reaching, remembers: Bool) {
    self.reach = reach
    self.remembers = remembers
    pad = TaskPad(remembers: remembers)
    level = (remembers ? UserDefaults.standard.string(forKey: "level") : nil).flatMap(Level.init) ?? .teams
    let last = (remembers ? UserDefaults.standard.string(forKey: "side") : nil).flatMap(Watch.Side.init) ?? .right
    (side, corner) = (last, Watch(last))
    pinsAside = remembers && UserDefaults.standard.bool(forKey: "pinsAside")
    waiting = remembers ? Self.savedFaces() : []
    showsWork = !remembers || UserDefaults.standard.object(forKey: "work") as? Bool ?? true
    turned = remembers ? Set(UserDefaults.standard.stringArray(forKey: "turned") ?? []) : []
    DemoTasks.seed(files)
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
        // nobody knows whether somebody works on a computer that is silent
        let own = awake.filter { $0.account == a.account }.map { s in var s = s; if a.quiet != nil, s.status == "working" { s.status = "idle" }; return s }, all = Set((a.sessions ?? []) + own.map(\.hsession))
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
  /// every work once, the one with most sessions on top and what has no repository last. A worktree goes with its repository, and a guest in somebody else's
  /// team with its own work
  var works: [Work] {
    let names = names, titles = files.titles, all = machines.flatMap { m in m.sessions.map { Placed(session: $0, machine: m) } }
    return Dictionary(grouping: all) { p in let o = owner(of: p.session); return titles[o].flatMap { $0.isEmpty ? nil : $0 } ?? o }
      .map { o, all in let own = Set(all.map { owner(of: $0.session) }).sorted(); return Work(owner: o, all: all.sorted { (Mood($0.session).rawValue, (names[$0.id] ?? "").lowercased(), $0.id) < (Mood($1.session).rawValue, (names[$1.id] ?? "").lowercased(), $1.id) }, owners: own, isNamed: own.contains { !(titles[$0] ?? "").isEmpty }) }
      .sorted { ($0.owner.isEmpty ? 1 : 0, $1.all.count, $0.owner.lowercased()) < ($1.owner.isEmpty ? 1 : 0, $0.all.count, $1.owner.lowercased()) }
  }
  private func owner(of s: Session) -> String { let k = (reach.board.soul(of: s.chat)?.id ?? s.soul).split(separator: "/"); return k.count > 1 ? String(k[0]) : "" }
  /// The same name as another work: both are one from now on. nil: every owner by itself, under its own name
  func name(_ w: Work, _ to: String?) {
    let to = to.map { String($0.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60)) }
    guard to != "", !w.owners.contains("") else { return }
    let open = isOpen(w)
    files.title(Dictionary(uniqueKeysWithValues: w.owners.map { ($0, to == $0 ? "" : to ?? "") }))
    if open { turned.remove(w.id); for n in to.map({ [$0] }) ?? w.owners { turned.insert("work:" + n) } }
  }
  /// a team in an unfolded work, folded by hand
  static func fold(_ w: Work, _ s: Session) -> String { "\(w.id) \(s.place)" }
  func isFolded(_ w: Work, _ s: Session) -> Bool { turned.contains(Self.fold(w, s)) }
  func isOpen(_ w: Work) -> Bool { turned.contains(w.id) }
  /// "library", or "library ada" where it is somebody else's account
  func called(_ c: Crew) -> (name: String, user: String?) { (c.session, c.user == me ? nil : c.user) }

  func isOpen(_ m: Machine) -> Bool { if let c = m.only { return isOpen(c) }; return (level != .computers) != turned.contains(m.id) }
  func isOpen(_ c: Crew) -> Bool { (level == .sessions) != turned.contains(c.id) }
  func turn(_ id: String) { turned.formSymmetricDifference([id]) }

  // ── one team on several computers ──
  /// Every herdr session of this name, on whichever computer and in whichever account, in the order of the page: to the person it is one team. Nothing when there is only one, and
  /// none for "default": so herdr calls the one without a name, every computer has it, and they have nothing to do with each other
  func team(of c: Crew) -> [Crew] {
    guard c.session != "default" else { return [] }
    let all = machines.flatMap(\.crews).filter { $0.session == c.session }
    return all.count > 1 ? all : []
  }
  /// which of them one looks at under a team's row, by the id of that row; "": all of them. At first the one the row stands for
  private var sides: [String: String] = [:]
  func side(of c: Crew) -> String { sides[c.id] ?? c.id }
  func look(at side: String, of c: Crew) { sides[c.id] = side }
  func turn(_ m: Machine) { turn(m.only?.id ?? m.id) }
  func show(_ l: Level, turned: Set<String> = []) { level = l; self.turned = turned }
  func face(_ s: Session) -> Face { (reach.board.soul(of: s.chat) ?? Soul(id: s.soul, name: names[s.id] ?? s.soul, bodies: [])).face(reach.board) }
  func face(_ f: Folder) -> Face { Soul(id: f.soul, name: f.name, bodies: []).face(reach.board) }

  // ── who works, and who is pinned ──
  /// whoever waits for the person comes first
  var busy: [Busy] {
    let names = names
    let all = machines.flatMap { m in m.sessions.filter { [.needs, .works].contains(Mood($0)) }.map { Placed(session: $0, machine: m) } }
      .sorted { (Mood($0.session).rawValue, (names[$0.id] ?? "").lowercased(), $0.id) < (Mood($1.session).rawValue, (names[$1.id] ?? "").lowercased(), $1.id) }
    return once(all)
  }
  /// every oracle once, where its first place stands
  private func once(_ all: [Placed]) -> [Busy] {
    var order: [String] = [], of: [String: [Placed]] = [:]
    for p in all { let k = reach.board.soul(of: p.session.chat)?.id ?? p.id; if of[k] == nil { order.append(k) }; of[k, default: []].append(p) }
    return order.map { Busy(id: $0, all: of[$0]!) }
  }
  /// Whoever worked within a day and rests now. In front those the person wrote to from one of the apps in that time, the last one first: what runs by itself does not push
  /// them away. Behind them the others, the last to stop first. Not those who are at work: they stand before all of these
  func recent(besides busy: [Busy]) -> [Busy] {
    let at = Set(busy.map(\.id)), since = (Date.now.timeIntervalSince1970 - 86400) * 1000
    let all = machines.flatMap { m in m.sessions.filter { [.done, .free].contains(Mood($0)) }.map { (Placed(session: $0, machine: m), said($0)) } }.filter { $1 > since }
    let rest = once(all.sorted { $0.1 == $1.1 ? $0.0.id < $1.0.id : $0.1 > $1.1 }.map(\.0)).filter { !at.contains($0.id) }.map { ($0, written($0)) }
    return rest.filter { $1 > since }.sorted { $0.1 == $1.1 ? $0.0.id < $1.0.id : $0.1 > $1.1 }.map(\.0) + rest.filter { $1 <= since }.map(\.0)
  }
  /// when the person wrote to it last from an app, at whichever of its places, ms; 0: never
  private func written(_ b: Busy) -> Double { spots(of: b.first).compactMap { files.written[$0.session.spot] }.max() ?? 0 }
  /// When it said something last, ms: as Oracle One knows it, or the moment this app saw it stop
  func said(_ s: Session) -> Double { max(Boot.shared.store.isDemo ? s.changed : Boot.shared.store.said(s.id) ?? Boot.shared.store.said(s.session) ?? 0, stopped[s.id] ?? 0) }
  /// sessions that were at work a moment ago, and when others were seen to stop
  @ObservationIgnored private var running: Set<String> = []
  @ObservationIgnored private var stopped: [String: Double] = [:]
  func seesWhoStops() {
    let now = Set(reach.board.souls.flatMap(\.bodies).filter { $0.status == "working" }.map(\.id))
    for id in running.subtracting(now) { stopped[id] = Date.now.timeIntervalSince1970 * 1000 }
    running = now
  }
  static func ago(_ ms: Double) -> String {
    let s = Date.now.timeIntervalSince1970 - ms / 1000
    return s < 60 ? L("เมื่อกี้", "just now") : s < 3600 ? L("\(Int(s / 60)) นาที", "\(Int(s / 60)) min") : s < 86400 ? L("\(Int(s / 3600)) ชม.", "\(Int(s / 3600)) h") : L("\(Int(s / 86400)) วัน", "\(Int(s / 86400)) d")
  }
  /// How much colour is left to one that stopped then: 0.85 at once, half of it after half an hour, 0 (grey) from an hour on
  static func colour(_ ms: Double, at now: Date) -> Double { 0.85 * (1 - min(1, max(0, (now.timeIntervalSince1970 - ms / 1000) / 3600))) }
  /// one of this oracle's places is open
  func isLooked(_ b: Busy) -> Bool { corner.isBeside && corner.session.map { reach.board.soul(of: $0.chat)?.id == b.id || $0.id == b.first.id } ?? false }
  func isLooked(_ s: Session) -> Bool { corner.isBeside && corner.session?.id == s.id }
  func look(_ b: Busy) { if horn == nil, isLooked(b) { fold(corner) } else { readAll(b.first) } }
  /// The same pins as in Oracle One, on this Mac and on every device that asks it
  var files: Files { Boot.shared.store.files }
  var pins: [Placed] {
    let order = Dictionary(files.state.pinned.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
    return machines.flatMap { m in m.sessions.compactMap { s in order[s.spot] == nil ? nil : Placed(session: s, machine: m) } }.sorted { (order[$0.session.spot]!, $0.session.pane) < (order[$1.session.spot]!, $1.session.pane) }
  }
  // ── one oracle in many places, and the one that is looked at ──
  /// whoever is open, or was last
  var corner: Watch
  /// the others that have a face at a side (Sides.swift), and those that are remembered and were not seen yet
  var kept: [Watch] = []
  @ObservationIgnored var waiting: [Kept]
  /// a finger takes one of them somewhere else
  var isCarrying = false
  /// at which side somebody new opens, and the megaphone
  var side: Watch.Side { didSet { if remembers { UserDefaults.standard.set(side.rawValue, forKey: "side") } } }
  /// the side of whatever is open now
  var front: Watch.Side { horn == nil ? corner.side : side }
  /// the pinned ones stand at the sides instead of in the bar
  var pinsAside: Bool { didSet { if remembers { UserDefaults.standard.set(pinsAside, forKey: "pinsAside") }; setPins() } }
  /// one message to many is being written: it stands where the sidebar is
  var horn: Horn?
  func call(_ m: Machine, _ c: Crew? = nil) { horn = Horn(m, c); horn?.focus.take() }
  func call(_ w: Work) { horn = Horn(w); horn?.focus.take() }
  /// one message to this oracle in every place it is
  func callAll(_ s: Session) { horn = Horn(soul(s), in: spots(of: s).map(\.session)); horn?.focus.take() }
  /// what Claude Code can be told to do in each account, and when that was asked
  var skills: [Account: [Skill]] = [:]
  @ObservationIgnored var learned: [Account: Date] = [:]
  /// so much of a window of this width is the sidebar's
  func aside(_ width: CGFloat) -> CGFloat { width >= Watch.roomy && (horn != nil || corner.isBeside) ? Hand.bar + Hand.inset : 0 }
  /// whoever is held, with all its places round it
  private(set) var held: Held?
  /// what the places under a finger said last
  private(set) var glances: [String: String] = [:]
  /// somebody can see this window: else nobody is read
  @ObservationIgnored var isSeen = true
  /// the window's own measure, for a finger that goes from a face to a moon
  static let space = "desk"

  func at(_ x: Session) -> String { x.user == me ? x.host : "\(x.host) \(x.user)" }
  func at(_ c: Crew) -> String { c.user == me ? c.host : "\(c.host) \(c.user)" }
  func symbol(of x: Session) -> String { symbol(of: x.host) }
  func symbol(of host: String) -> String { (reach.board.accounts.first { $0.host == host && $0.kind != nil }?.kind)?.symbol ?? "desktopcomputer" }
  /// Every computer and worktree an oracle is on. Always in the same order, so that a finger learns where each one stands: by computer, and there its own
  /// folder before the worktrees
  func spots(of s: Session) -> [Spot] {
    let me = me, all = (reach.board.soul(of: s.chat)?.bodies ?? []).filter { !$0.pane.isEmpty }
    return all.map { x in Spot(session: x, symbol: symbol(of: x), at: at(x), what: x.job(me) ?? x.says(me) ?? L("แชทหลัก", "main chat"), isJob: x.worktree != nil, about: [Mood(x).words, x.worktree == nil ? nil : x.says(me)].compactMap { $0 }.joined(separator: " · ")) }
      .sorted { a, b in
        a.at != b.at ? a.at.localizedStandardCompare(b.at) == .orderedAscending : a.isJob != b.isJob ? !a.isJob : a.isJob && a.what != b.what ? a.what.localizedStandardCompare(b.what) == .orderedAscending : a.session.pane.localizedStandardCompare(b.session.pane) == .orderedAscending
      }
  }
  /// a click on somebody: they come into the sidebar. Once more on the same one: a face at the side
  func look(_ s: Session) { if horn == nil, isLooked(s) { fold(corner) } else { readAll(s) } }
  /// into the sidebar, in the place of whatever stands there: this one place
  func read(_ s: Session) { horn = nil; bring(s); corner.look(s); corner.turn(all: false) }
  /// the same, but somebody who is in several places comes up with all of them at once. Words written there go to this one
  private func readAll(_ s: Session) { read(s); if spots(of: s).count > 1 { corner.turn(all: true) } }
  /// Oracle One sends somebody here: their card, as soon as their computer has answered
  func shows(_ chat: ChatID) {
    Task {
      for _ in 0..<150 {
        if let s = machines.flatMap(\.sessions).first(where: { $0.chat == chat }) { return readAll(s) }
        try? await Task.sleep(for: .milliseconds(200))
      }
    }
  }
  /// only somebody who is in several places has them round the face: with one there is nothing to choose, and that one is read at once
  func hold(_ s: Session, at p: CGPoint) { if spots(of: s).count > 1 { held = Held(session: s, at: p, finger: nil) } else { read(s) } }
  func drag(_ p: CGPoint) {
    guard let h = held, !h.stays else { return }
    // a finger trembles: it goes somewhere only when it has gone some way
    let from = h.finger ?? p
    if !h.hasMoved, h.finger != nil, hypot(p.x - from.x, p.y - from.y) < 16 { return }
    if h.finger == nil { held?.finger = p } else { held?.hasMoved = true; held?.finger = p }
  }
  func lift() { held?.stays = true }
  func letGo() { held = nil }
  func hover(_ id: String?) { if held?.over != id { held?.over = id } }
  func glance(_ s: Session) async {
    guard let r = try? await reach.transcript(s.id, etag: nil) else { return }
    glances[s.id] = Watch.gist(await Watch.messages(r.messages), s)
  }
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
    // (on the page of tasks nobody stands anywhere)
    if level == .tasks { show(.teams) }
    if level == .works { if let w = works.first(where: { $0.sessions.contains { $0.id == b.id } }) { turned.insert(w.id) } }
    if let m = machines.first(where: { $0.id == b.host }), !isOpen(m) { turn(m) }
    // (a herdr session that was empty until now stands in the list with the next look)
    if (level == .sessions) == turned.contains(b.place) { turn(b.place) }
    fresh = b.id
    Task { try? await Task.sleep(for: .seconds(6)); if fresh == b.id { fresh = nil } }
  }
}
