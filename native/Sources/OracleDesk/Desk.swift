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
  /// as they stand in herdr, from the top. An older Mac does not say that to an iPad
  func seated(names: [String: String]) -> [Session] { allSatisfy { $0.seat != nil } ? sorted { ($0.seat!, $0.id) < ($1.seat!, $1.id) } : sorted(names: names) }
  func sorted(names: [String: String]) -> [Session] { sorted { (Mood($0).rawValue, (names[$0.id] ?? "").lowercased(), $0.place, $0.pane) < (Mood($1).rawValue, (names[$1.id] ?? "").lowercased(), $1.place, $1.pane) } }
}

/// a herdr session in an account: those who sit together in one terminal window
struct Crew: Identifiable {
  let account: Account, user: String, host: String, session: String
  let sessions: [Session]
  /// who sleeps there (Sleep.swift). They count nowhere else
  var asleep: [Session] = []
  /// where it stands in the list at the side of herdr, and what the person calls it there. Int.max: it is not in that list
  var at = Int.max, name: String?
  var id: String { "\(user)@\(host)/\(session)" }
}

/// a computer, with all its accounts
struct Machine: Identifiable {
  let id: String
  let isHere: Bool
  let accounts: [AccountState]
  let crews: [Crew]
  var sessions: [Session] { crews.flatMap(\.sessions) }
  /// where the first of its teams stands at the side of herdr
  var at: Int { crews.map(\.at).min() ?? .max }
  var asleep: [Session] { crews.flatMap(\.asleep) }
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
  var asleep: [Session] = []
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

/// Our own pages. How far everything is unfolded; or all of it by what one works on, across the computers; or what there is to do (Tasks.swift); or
/// what the oracles lay on their canvases (SlatePage.swift)
enum Level: String, CaseIterable {
  case computers, teams, sessions, works, tasks, canvas, rooms, voice, ranks
  @MainActor var words: String { switch self { case .computers: L("เครื่อง", "Computers"); case .teams: L("ทีม", "Teams"); case .sessions: L("Session", "Sessions"); case .works: L("งาน", "Projects"); case .tasks: L("สิ่งที่ต้องทำ", "Tasks"); case .canvas: L("กระดาน", "Canvas"); case .rooms: L("ห้อง", "Rooms"); case .voice: L("เสียง", "Voice"); case .ranks: L("อันดับ", "Leaderboard") } }
  var symbol: String { switch self { case .computers: "desktopcomputer"; case .teams: "person.2"; case .sessions: "square.grid.2x2"; case .works: "briefcase"; case .tasks: "checklist"; case .canvas: "rectangle.3.group"; case .rooms: "rectangle.split.2x2"; case .voice: "waveform"; case .ranks: "trophy" } }
  /// computers, teams and whoever sits there. The others are about one thing
  var isList: Bool { self != .tasks && self != .canvas && !isApp }
  /// it stands in Apps, and in the bar or the Dock only when the person keeps it there, as what a plugin brings
  var isApp: Bool { self == .rooms || self == .voice || self == .ranks }
}

/// what the window shows. Everything about the computers comes out of the core's board; here is only what is unfolded, and the session being opened
@MainActor @Observable final class Desk {
  @ObservationIgnored let reach: any Reaching
  @ObservationIgnored let remembers: Bool
  @ObservationIgnored private let steady = Steady()
  @ObservationIgnored private var asked = true
  /// How the list is grouped now, also while another page is open: by computers, teams, sessions or works. The teams of every computer stand there at first, and who is in them when one opens a
  /// team. Another level unfolds or folds all of it
  private(set) var level: Level { didSet { if remembers { UserDefaults.standard.set(level.rawValue, forKey: "level") } } }
  /// How the person has chosen to group it, and that is the first page. The button of the left thumb walks past the other ways, and chooses none
  private(set) var chosen: Level { didSet { if remembers { UserDefaults.standard.set(chosen.rawValue, forKey: "chosen") } } }
  /// What stands under the head (Packs.swift): the list of `level`, Tasks, Canvas, all apps, or the page of one. An older app of this name reads "level" alone and finds a list there
  private(set) var page: Page { didSet { if pile != nil { pile = nil }; if remembers { UserDefaults.standard.set(page.id, forKey: "page") } } }
  /// What nobody has read yet stands in the place of the list (UnreadPage.swift). Whoever goes anywhere, also to the list, has closed it
  var pile: Pile?
  /// those whose words are not known here, and that were read all the same: until they work again
  var unheard: Set<String> = []
  @ObservationIgnored var finished: (of: Finished, all: Set<String>)?
  /// how the person has put the apps on this device
  var places: PackPlaces { didSet { if remembers, places != oldValue { UserDefaults.standard.set(try? JSONEncoder().encode(places), forKey: "packs") } } }
  /// computers and teams that somebody opened or closed by hand, other than the level has them
  /// so far everything is unfolded, whatever way of grouping it is. nil: as that one has it
  private(set) var fold: Level?
  private(set) var turned: Set<String> { didSet { if remembers { UserDefaults.standard.set(turned.sorted(), forKey: "turned") } } }
  /// by the oracle: when it was looked for and opened (sought), ms
  var found: [String: Double] = Boot.shared.isStage ? [:] : UserDefaults.standard.dictionary(forKey: "sought") as? [String: Double] ?? [:] { didSet { if remembers { UserDefaults.standard.set(found, forKey: "sought") } } }
  /// when the line about who may sleep was put away (Smart.swift), seconds
  var hushed: Double = 0 { didSet { if remembers { UserDefaults.standard.set(hushed, forKey: "smartSleepHushed") } } }
  /// what the voice orb hears (VoicePage.swift). Only a real run opens a microphone
  @ObservationIgnored let ear = OrbEar(isMadeUp: Boot.shared.isStage || Boot.shared.store.isDemo)
  /// a new session on its way; nil: everything there is
  private(set) var opener: Opener?
  /// whose card lies over the page (Agents.swift)
  var showsKind: AgentKind?
  /// one that was just opened, or that somebody wants to be seen: marked for a moment
  private(set) var fresh: String?
  #if os(iOS)
  /// the settings lie over the page: asked for by the wheel at the top, or by the button for the left thumb (Turner)
  var showsSettings = false
  #endif
  /// Those at work stand large on the first page, and in one line on every other one: there one is about something else. What the person turned by hand stays so, for each page by itself
  var showsWork: Bool {
    get { workTurned[turnedKey] ?? (isFirst && pile == nil && !wasPutAway) }
    set { workTurned[turnedKey] = newValue }
  }
  var isFirst: Bool { list == chosen }
  /// (where the Dock stands those at work are one line, until somebody unfolds them there: what was remembered of these pages before is not asked)
  private var turnedKey: String { pile != nil ? "unread" : isFirst ? "first" : (hasDock ? "dock " : "") + page.id }
  /// whoever comes to the first page finds those at work unfolded, also if they were folded there the last time
  func comesHome() { if workTurned["first"] != true { workTurned["first"] = true } }
  /// counts every way home: the page goes to its top
  var homes = 0
  private var workTurned: [String: Bool] { didSet { if remembers { UserDefaults.standard.set(workTurned, forKey: "workOn") } } }
  /// (an older app had one switch for all pages: whoever put them away there finds them so on the first)
  @ObservationIgnored private let wasPutAway: Bool
  /// some of a computer or a team shall sleep (Sleep.swift)
  var many: Many?
  /// the field of a chat has a microphone: where the app can say what it is for, or only pretends to
  let hasEar = Boot.shared.isStage || Bundle.main.object(forInfoDictionaryKey: "NSMicrophoneUsageDescription") != nil
  /// a room that is being made (RoomMaker.swift), and one that is being parted just now, by its name
  var plan: RoomPlan?
  var parting: String?
  /// what an AI did here a moment ago, and how to take it back (Control.swift)
  var told: Told? {
    didSet {
      // (a question somebody has for the person comes back when the word that came between is gone)
      if let was = oldValue, was.waits, let told, told.id != was.id { parked = was }
      if told == nil, let p = parked { parked = nil; if p.id != oldValue?.id, p.began.timeIntervalSinceNow > -p.seconds { told = p } }
    }
  }
  @ObservationIgnored private var parked: Told?
  /// cards a command is at now, by their id in small letters (CardWords.swift)
  @ObservationIgnored var busyCards: Set<String> = []
  /// what stands on the page of tasks beside the notes themselves
  let pad: TaskPad
  /// what stands on the page of canvases
  let slate = SlatePad()
  /// who works most (RanksPage.swift)
  let ranks = Ranks()
  /// what plugins show here (Shelf.swift)
  let shelf: PluginShelf
  /// Where a finger that goes sideways over a chat leads: to the next place in the row above it, to the next tab, or nowhere. (It was the tab alone, and one landed on another page without meaning to: Nat, 31 Dec 2026)
  enum Swipe: String, CaseIterable { case places, tabs, off }
  var swipe = Swipe(rawValue: UserDefaults.standard.string(forKey: "swipe") ?? "") ?? .places { didSet { if remembers { UserDefaults.standard.set(swipe.rawValue, forKey: "swipe") } } }
  /// yes: what the person may press in its place, and what that says. waits: somebody else asks it, and it comes back when another word came between
  struct Told: Identifiable { let id = UUID(); var face: Face, who: String, what: String, undo: (() -> Void)?; var yes: (words: String, then: () -> Void)?; var seconds = 9.0; var waits = false; let began = Date.now }

  init(_ reach: any Reaching, remembers: Bool) {
    self.reach = reach
    self.remembers = remembers
    pad = TaskPad(remembers: remembers)
    func saved(_ key: String) -> String? { remembers ? UserDefaults.standard.string(forKey: key) : nil }
    // (an older app had Tasks and Canvas for a level, too, and it may have gone to another list since)
    let was = saved("level").flatMap(Level.init).flatMap { $0.isList ? $0 : nil } ?? .teams
    // It begins on the first page, wherever one was when it ended: that is where one sees what goes on (Nat, 31 Dec 2026: it had come up with the canvas)
    let first = saved("chosen").flatMap(Level.init).flatMap { $0.isList ? $0 : nil } ?? was
    (level, chosen) = (first, first)
    page = .level(first)
    places = (remembers ? UserDefaults.standard.data(forKey: "packs") : nil).flatMap { try? JSONDecoder().decode(PackPlaces.self, from: $0) } ?? PackPlaces()
    #if os(macOS)
    // (in a check this Mac may be a device: scripts/plugins/door.sh)
    shelf = reach is FarReach ? PluginShelf(isFar: true) { [reach] q in await reach.plugins(q) } : PluginShelf(isFar: false, ShelfWay.now())
    if !Solo.isOn { shelf.houses() }
    #else
    shelf = PluginShelf(isFar: true) { [reach] q in await reach.plugins(q) }
    #endif
    let last = (remembers ? UserDefaults.standard.string(forKey: "side") : nil).flatMap(Watch.Side.init) ?? .right
    (side, corner) = (last, Watch(last))
    waitingTwo = remembers ? Self.savedTwo() : []
    lastPlace = remembers ? UserDefaults.standard.dictionary(forKey: "lastPlace") as? [String: String] ?? [:] : [:]
    docks = remembers && UserDefaults.standard.object(forKey: "docks") as? Bool ?? true || ProcessInfo.processInfo.environment["OC_NEXT_DOCK"] == "1"
    dockLow = remembers && UserDefaults.standard.bool(forKey: "dockLow")
    pinsAside = remembers && UserDefaults.standard.bool(forKey: "pinsAside")
    waiting = remembers ? Self.savedFaces() : []
    (workTurned, wasPutAway) = remembers ? (UserDefaults.standard.dictionary(forKey: "workOn") as? [String: Bool] ?? [:], UserDefaults.standard.object(forKey: "work") as? Bool == false) : ([:], false)
    hushed = remembers ? UserDefaults.standard.double(forKey: "smartSleepHushed") : 0
    (hostKept, toldAddress) = (remembers ? UserDefaults.standard.string(forKey: "shareName") : nil, remembers && UserDefaults.standard.bool(forKey: "shareAddress"))
    turned = remembers ? Set((UserDefaults.standard.stringArray(forKey: "turned") ?? []).filter(Self.isAside)) : []
    // (it comes up folded: every computer with its sessions, and nobody by name. Nat, 31 Dec 2026)
    fold = remembers ? .teams : nil
    DemoTasks.seed(files)
    DemoSlates.seed(files)
    if let far = reach as? FarReach { slate.fetcher = SlateFetcher(line: { [files] in files.slateLine }) { await far.slatePicture($0, large: $1) } }
  }
  /// The core looks around for as long as somebody listens. (On an iPad the store does: it knows how to come back after a sleep)
  func watch() async { while !Task.isCancelled { do { for try await _ in reach.events() {} } catch {}; try? await Task.sleep(for: .seconds(2)) } }

  /// the account one sits at: only other names are told
  var me: String { reach.board.accounts.first { $0.account.isHere }?.user ?? "" }
  /// what an oracle is called, by the id of its session
  var names: [String: String] {
    let all = reach.board.souls
    if called.of != all { called = (all, Dictionary(all.flatMap { s in s.bodies.map { ($0.id, s.name) } }, uniquingKeysWith: { a, _ in a })) }
    return called.names
  }
  @ObservationIgnored private var called: (of: [Soul], names: [String: String]) = ([], [:])

  /// As at the side of herdr, where the person has put them in an order and given them names (Nat, 1 Jan 2027: "app not same layout"): this computer, then as the list goes. Who is not in it comes after, the one with most
  /// sessions first; those that do not answer last
  /// Put together once for everything that asks: the pins, those at work, whom one talks to a lot and who stopped last all go through it, with every bit of news
  var machines: [Machine] {
    let b = reach.board, now = Heard(souls: b.souls, accounts: b.accounts, mute: b.accounts.map { $0.quiet != nil }, rousing: Resting.shared.rousing, unread: unread)
    if let g = grouped, g.of == now { return g.all }
    let all = groups()
    grouped = (now, all)
    return all
  }
  /// all that the list of computers is made of. (mute: silence comes with the clock, and changes nothing else)
  private struct Heard: Equatable { let souls: [Soul], accounts: [AccountState], mute: [Bool], rousing: Set<String>, unread: Set<String> }
  @ObservationIgnored private var grouped: (of: Heard, all: [Machine])?
  /// What a session does, as every page shows it: on a computer that is silent nobody is known to work, and whoever has finished is ready as soon as the answer was read somewhere (UnreadPage.swift)
  private func shown(_ b: Session, mute: Bool, _ unread: Set<String>) -> Session { var b = b; if mute && b.status == "working" || b.status == "done" && !unread.contains(b.id) { b.status = "idle" }; return b }
  private func groups() -> [Machine] {
    let unread = unread, b = reach.board, every = b.souls.flatMap(\.bodies), asleep = every.filter(\.isAsleep).map { s in var s = s; if Resting.shared.rousing.contains(s.id) { s.status = "waking" }; return s }, awake = every.filter { !$0.pane.isEmpty && !$0.isWaking }, here = b.accounts.first { $0.account.isHere }?.host ?? "", names = names
    // another account of this very computer, that has not said yet what it is called
    func host(_ a: AccountState) -> String { ["localhost", "127"].contains(a.host) ? here : a.host }
    return Dictionary(grouping: b.accounts, by: host).filter { !$0.key.isEmpty }.map { h, accounts in
      let crews = accounts.flatMap { a in
        let own = awake.filter { $0.account == a.account }.map { shown($0, mute: a.quiet != nil, unread) }, rest = asleep.filter { $0.account == a.account }, all = Set((a.sessions ?? []) + (own + rest).map(\.hsession))
        return all.map { s in Crew(account: a.account, user: a.user, host: h, session: s, sessions: own.filter { $0.hsession == s }.seated(names: names), asleep: rest.filter { $0.hsession == s }.sorted { ($1.slept ?? 0, $0.id) < ($0.slept ?? 0, $1.id) }, at: a.lines?[s]?.at ?? (a.account.isHere && a.lines != nil ? -1 : .max), name: a.account.isHere ? a.lines?[s]?.name : nil) }
      }
      return Machine(id: h, isHere: h == here, accounts: accounts, crews: crews.sorted { ($0.sessions.isEmpty ? 1 : 0, $0.at, $1.sessions.count, $0.session, $0.user) < ($1.sessions.isEmpty ? 1 : 0, $1.at, $0.sessions.count, $1.session, $1.user) })
    }.sorted { ($0.isLost ? 1 : 0, $0.at, $1.sessions.count, $0.id) < ($1.isLost ? 1 : 0, $1.at, $0.sessions.count, $1.id) }
  }
  /// The same, but none moves under the pointer. Not before everybody has answered for the first time: the window may open under the pointer,
  /// and the order would stay as they happened to come in
  func rows(under pointer: Bool) -> [Machine] {
    let all = machines, asks = reach.board.isAsking
    defer { asked = asks }
    return steady.order(all, still: pointer && !asks && !asked)
  }
  /// every work once, the one with most sessions on top and what has no repository last. A worktree goes with its repository, and a guest in somebody else's
  /// team with its own work
  var works: [Work] {
    let names = names, titles = files.titles, machines = machines, all = machines.flatMap { m in m.sessions.map { Placed(session: $0, machine: m) } }
    func key(_ s: Session) -> String { let o = owner(of: s); return titles[o].flatMap { $0.isEmpty ? nil : $0 } ?? o }
    let asleep = Dictionary(grouping: machines.flatMap(\.asleep), by: key)
    var by = Dictionary(grouping: all) { key($0.session) }
    // (a work of which everybody sleeps is still one)
    for k in asleep.keys where by[k] == nil { by[k] = [] }
    return by
      .map { o, all in let own = Set(all.map { owner(of: $0.session) } + (asleep[o] ?? []).map(owner)).sorted(); return Work(owner: o, all: all.sorted { (Mood($0.session).rawValue, (names[$0.id] ?? "").lowercased(), $0.id) < (Mood($1.session).rawValue, (names[$1.id] ?? "").lowercased(), $1.id) }, owners: own, isNamed: own.contains { !(titles[$0] ?? "").isEmpty }, asleep: asleep[o] ?? []) }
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
  func called(_ c: Crew) -> (name: String, user: String?) { (c.name ?? c.session, c.user == me ? nil : c.user) }

  func isOpen(_ m: Machine) -> Bool { if let c = m.only { return isOpen(c) }; return ((fold ?? level) != .computers) != turned.contains(m.id) }
  func isOpen(_ c: Crew) -> Bool { ((fold ?? level) == .sessions) != turned.contains(c.id) }
  /// all of them folded as far as the sessions of each computer, or all unfolded: what somebody opened or closed by hand begins anew. A line of those asleep, or a work, is no part of it
  func folds(_ to: Level) { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { fold = to; turned = turned.filter(Self.isAside) } }
  static func isAside(_ id: String) -> Bool { id.contains("asleep:") || id.hasPrefix("work") }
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
  /// (the canvases open where one has to look: at a question, then at something new)
  func show(_ l: Level, turned: Set<String> = [], walks: Bool = false) {
    if l == .canvas { slate.whose = toSee }
    page = .level(l)
    guard l.isList else { return }
    (level, self.turned, fold) = (l, turned, nil)
    if !walks { chosen = l }
  }
  /// (the list stays as it was unfolded, when one comes back to it from another page)
  func show(_ p: Page) { if case .level(let l) = p, l != level || page == p { show(l) } else { page = p; if p.isList { chosen = level } } }
  /// to the list as it was
  func back() { page = .level(level) }
  /// on to the next page, for the button of the left thumb
  func walk() { if case .level(let l) = nextPage { show(l, walks: true) } }
  /// This was put away. Whoever looks at it goes to the list; and a way to group it that is gone makes room for the first that is left
  func leaves(_ id: String) {
    let isOpen = page.id == id, left = packs.first { $0.isPlaced && $0.isList }?.level ?? .teams
    if chosen.rawValue == id { chosen = left }
    if level.rawValue == id { (level, turned) = (left, []) }
    if isOpen { page = .level(level) }
  }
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
  func once(_ all: [Placed]) -> [Busy] {
    var order: [String] = [], of: [String: [Placed]] = [:]
    for p in all { let k = reach.board.soul(of: p.session.chat)?.id ?? p.id; if of[k] == nil { order.append(k) }; of[k, default: []].append(p) }
    return order.map { Busy(id: $0, all: of[$0]!) }
  }
  /// The line of those at work, the newest in front (InFront, Front.swift). still: a pointer or a finger is on it, and nothing moves there
  func line(still: Bool) -> [Busy] {
    _ = passed
    let now = busy
    // (whoever is there when a computer answers for the first time was there before)
    let all = inFront.stand(now, still: still, asks: reach.board.isAsking, isMet: { met.contains($0.first.account) }, began: began) { id in self.once(self.machines.flatMap { m in m.sessions.filter { self.soul($0) == id }.map { Placed(session: $0, machine: m) } }.sorted { self.said($0.session) > self.said($1.session) }).first { $0.id == id } }
    met.formUnion(reach.board.accounts.filter { $0.answer == .ok }.map(\.account))
    // (one who has stopped goes after a moment, and nobody has to say anything for that)
    if let s = inFront.next, waker == nil { waker = Task { try? await Task.sleep(for: .seconds(s + 0.1)); waker = nil; passed += 1 } }
    return all
  }
  /// the same people, for whoever looks for one: nothing is changed by asking
  var ordered: [Busy] { inFront.sorted(busy, began: began) }
  /// When what it does now began, ms, as far as anybody here knows: the device's own store, else when it said something last
  private func began(_ b: Busy) -> Double {
    if case .working(_, let since)? = Boot.shared.store.chats[b.first.chat]?.state { return since.timeIntervalSince1970 * 1000 }
    let at = b.all.map { said($0.session) }.max() ?? 0
    return at > 0 ? at : b.first.changed
  }
  @ObservationIgnored private let inFront = InFront()
  var hasHeardAll: Bool { inFront.isSettled }
  /// the accounts that have answered already
  @ObservationIgnored private var met: Set<Account> = []
  @ObservationIgnored private var waker: Task<Void, Never>?
  private var passed = 0
  /// somebody is looked for by name (Finder.swift)
  var seek: Seek?
  /// whose tile is open beside "New session"
  var opensBeside: String?
  /// what the person answered to the question of a mission, until its oracle has written the next one
  var missionSaid: [String: String] = [:]
  /// a message to many that is still on its way, wave after wave (Horn.swift)
  var sounding: Horn?
  /// a check on made-up computers: whoever is open has a token that is used up
  @ObservationIgnored var actsSpent = false
  /// a worktree that is being made (Sprout.swift)
  var sprout: Sprout?
  // ── a chat that is open to a friend (ShareCard.swift, ShareStrip.swift) ──
  /// the card in which a friend is asked in
  var inviting: Inviting?
  /// The person's name as a friend reads it. nil: a guess (hostName)
  var hostKept: String? { didSet { if remembers { UserDefaults.standard.set(hostKept, forKey: "shareName") } } }
  /// that a friend can see one's internet address was said, and one link was made after that
  var toldAddress: Bool { didSet { if remembers { UserDefaults.standard.set(toldAddress, forKey: "shareAddress") } } }
  /// whose chat it is, by the id of the share, as it was seen last: a /clear takes the session away, and not the place
  @ObservationIgnored var sharedAt: [String: Session] = [:]
  /// why the last press did not work, by the id of the share or of the friend's words
  var shareTrouble: [String: String] = [:]
  /// the share whose link was copied a moment ago; and the one about which it asks whether the friend may send for an hour
  var copiedLink: String?
  var asksHour: String?
  /// the sign at a tile and a face, by the id of the session
  var eyes: [String: Eye] = [:]
  /// some chat is open to a friend: this app goes on looking at the computers, also when nobody sees its window
  var isShared = false
  #if os(iOS)
  /// (in a check the made-up computers are on the device itself, and so is whoever shares their chats)
  @ObservationIgnored lazy var madeUpSharing: ShareKeeper? = Boot.shared.isStage ? (reach as? Reach).map { ShareKeeper($0) } : nil
  #endif
  let both = Both()
  /// the room that is open (Room.swift)
  var seats: Seats?
  /// the room that waits while one talks with one of them alone, in full screen (Room.swift)
  var aside: Aside?
  /// Whoever worked within a day and rests now. In front those the person wrote to from one of the apps in that time, the last one first: what runs by itself does not push
  /// them away. Behind them the others, the last to stop first. Not those who are at work: they stand before all of these
  func recent(besides busy: [Busy]) -> [Busy] {
    let at = Set(busy.map(\.id)), since = (Date.now.timeIntervalSince1970 - 86400) * 1000
    let all = machines.flatMap { m in m.sessions.filter { [.done, .free].contains(Mood($0)) }.map { (Placed(session: $0, machine: m), said($0)) } }.filter { $1 > since }
    let rest = once(all.sorted { $0.1 == $1.1 ? $0.0.id < $1.0.id : $0.1 > $1.1 }.map(\.0)).filter { !at.contains($0.id) }.map { ($0, written($0)) }
    return rest.filter { $1 > since }.sorted { $0.1 == $1.1 ? $0.0.id < $1.0.id : $0.1 > $1.1 }.map(\.0) + rest.filter { $1 <= since }.map(\.0)
  }
  /// When one talked with it last, ms: what the person wrote, or what it said, whichever was later
  func talkedLast(_ b: Busy) -> Double { max(written(b), b.all.map { said($0.session) }.max() ?? 0) }
  /// longer ago than this it stands there in grey
  static let fades: Double = 2 * 3_600_000
  /// who stands behind those at work: whom one talks to a lot, and who stopped last. Nobody twice
  func behind(_ line: [Busy]) -> [Busy] {
    let at = Set(line.map(\.id)), often = oftens.map { Busy(id: soul($0.session), all: [$0]) }.filter { !at.contains($0.id) && !$0.first.isAsleep }
    // Those with a rank stand in the order of it, also one that is here only because it stopped a moment ago (and is pinned, too): a second after a fifth looked like a mistake
    // Behind these the row goes on, as far as one draws it: whom one talked to last, the last one first
    let near = often + late(besides: line + often), told = Set(near.map(\.id)), all = near + recent(besides: line).filter { !told.contains($0.id) }.prefix(18).map { Busy(id: $0.id, all: [$0.all[0]]) }, heats = heats
    let first = sought(besides: line), sought = Set(first.map(\.id))
    return first + all.enumerated().filter { !sought.contains($0.element.id) }.sorted { (heats[$0.element.id]?.rank ?? .max, $0.offset) < (heats[$1.element.id]?.rank ?? .max, $1.offset) }.map(\.element)
  }
  /// Whom the person looked for and opened, by the oracle, and when, ms. For a day they stand first behind those at work (Nat, 2 Jan 2027: found and pressed, it should come into that row, too)
  func sought(besides line: [Busy]) -> [Busy] {
    let at = Set(line.map(\.id)), since = (Date.now.timeIntervalSince1970 - 86400) * 1000, now = found.filter { $0.value > since && !at.contains($0.key) }
    guard !now.isEmpty else { return [] }
    let all = machines.flatMap { m in m.sessions.filter { !$0.isAsleep && now[soul($0)] != nil }.map { Placed(session: $0, machine: m) } }
    return once(all.sorted { said($0.session) > said($1.session) }).filter { now[$0.id] != nil }.sorted { now[$0.id]! > now[$1.id]! }.prefix(4).map { Busy(id: $0.id, all: [$0.all[0]]) }
  }
  func seeksOut(_ s: Session) {
    let since = (Date.now.timeIntervalSince1970 - 86400) * 1000
    found = found.filter { $0.value > since }.merging([soul(s): Date.now.timeIntervalSince1970 * 1000]) { $1 }
  }
  /// Whoever stopped last, within a day, the last one first, each at the place where that was: they stand behind those at work (Front.swift)
  func late(besides line: [Busy]) -> [Busy] {
    let at = Set(line.map(\.id)), since = (Date.now.timeIntervalSince1970 - 86400) * 1000
    let all = machines.flatMap { m in m.sessions.filter { [.done, .free].contains(Mood($0)) }.map { (Placed(session: $0, machine: m), said($0)) } }.filter { $1 > since }
    return once(all.sorted { $0.1 == $1.1 ? $0.0.id < $1.0.id : $0.1 > $1.1 }.map(\.0)).filter { !at.contains($0.id) }.prefix(3).map { Busy(id: $0.id, all: [$0.all[0]]) }
  }
  /// when the person wrote to it last from an app, at whichever of its places, ms; 0: never
  private func written(_ b: Busy) -> Double { spots(of: b.first).compactMap { files.written[$0.session.spot] }.max() ?? 0 }
  /// When it said something last, ms: as Oracle One knows it, or the moment this app saw it stop
  func said(_ s: Session) -> Double { max(Boot.shared.store.isDemo ? s.changed : Boot.shared.store.said(s.id) ?? Boot.shared.store.said(s.session) ?? 0, stopped[s.id] ?? 0) }
  /// sessions that were at work a moment ago, and when others were seen to stop
  @ObservationIgnored private var running: Set<String> = []
  /// (observed: the line of those who rest is put in order by it)
  private var stopped: [String: Double] = [:]
  func seesWhoStops() {
    let now = Set(reach.board.souls.flatMap(\.bodies).filter { $0.status == "working" }.map(\.id))
    for id in running.subtracting(now) { stopped[id] = Date.now.timeIntervalSince1970 * 1000 }
    running = now
    if !unheard.isDisjoint(with: now) { unheard.subtract(now) }
  }
  static func ago(_ ms: Double) -> String {
    let s = Date.now.timeIntervalSince1970 - ms / 1000
    return s < 60 ? L("เมื่อกี้", "just now") : s < 3600 ? L("\(Int(s / 60)) นาที", "\(Int(s / 60)) min") : s < 86400 ? L("\(Int(s / 3600)) ชม.", "\(Int(s / 3600)) h") : L("\(Int(s / 86400)) วัน", "\(Int(s / 86400)) d")
  }
  /// one of this oracle's places is open
  func isLooked(_ b: Busy) -> Bool { looked(b) != nil }
  func isLooked(_ s: Session) -> Bool { looked(s) != nil }
  func look(_ b: Busy, beside: Bool = Desk.isAside) { if let w = looked(b), horn == nil || w !== corner { again(w, beside: beside) } else { readMain(b.first, beside: beside) } }
  /// The same pins as in Oracle One, on this Mac and on every device that asks it
  var files: Files { Boot.shared.store.files }
  var pins: [Placed] {
    let order = Dictionary(files.state.pinned.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
    // (one that sleeps keeps its pin, unless somebody is awake at that place)
    return machines.flatMap { m in let up = Set(m.sessions.map(\.spot)); return (m.sessions + m.asleep.filter { !up.contains($0.spot) }).compactMap { s in order[s.spot] == nil ? nil : Placed(session: s, machine: m) } }.sorted { (order[$0.session.spot]!, $0.session.pane) < (order[$1.session.spot]!, $1.session.pane) }
  }
  /// Whoever the person talks to a lot, behind those at work, each oracle once, whom one wrote to most in front: at most three. Not who is pinned by hand
  var oftens: [Placed] {
    let now = Date.now.timeIntervalSince1970 * 1000, all = files.talks.compactMap { k, t in Talks.since(t, now: now).map { (k, $0, Talks.count(t, now: now)) } }, heats = heats
    guard !all.isEmpty else { return [] }
    var told = Set(pins.map { soul($0.session) }), some: [Placed] = []
    let of = Dictionary(machines.flatMap { m in m.sessions.map { ($0.spot, Placed(session: $0, machine: m)) } }) { a, _ in a }
    for (k, _, _) in all.sorted(by: { ($0.2, $1.0) > ($1.2, $0.0) }) where some.count < Talks.most { if let p = of[k], told.insert(soul(p.session)).inserted { some.append(p) } }
    // (by the rank that stands on them: it counts all places of an oracle)
    func rank(_ p: Placed) -> Int { heats[soul(p.session)]?.rank ?? .max }
    return some.enumerated().sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element)
  }
  /// whom one talks to how much (Heat.swift)
  @ObservationIgnored var heatKept: HeatKept?
  func isOften(_ s: Session) -> Bool { let k = soul(s); return oftens.contains { soul($0.session) == k } }
  // ── one oracle in many places, and the one that is looked at ──
  /// whoever was opened last, and the one that is open beside it (Two.swift)
  var corner: Watch
  var other: Watch?
  /// how wide the window is
  /// a card is drawn over to the other side of the window (Watch.swift)
  var crossing: Crossing?
  /// somebody shall sleep, and the person has not said yes yet
  var asksSleep: SleepAsk?
  /// in the app of one oracle: its menu stands at the side (SoloSide.swift), and the card leaves out what that says
  var hasMenu = false
  @ObservationIgnored let own = OwnHome()
  /// whose card was asked for in this app: Oracle One says "Open" to every window, and only this one has to go there
  var askedApp: String?
  var width: CGFloat = 0 { didSet { if (oldValue == 0 || oldValue >= Self.twoFrom) != fitsTwo { widens() } } }
  /// the one that had to go because the window became too small for two, and whether it had a face before; and the two that were open when the app ended and were not seen yet
  @ObservationIgnored var parted: (Watch, Bool)?
  @ObservationIgnored var waitingTwo: [Two] = []
  /// the others that have a face at a side (Sides.swift), and those that are remembered and were not seen yet
  var kept: [Watch] = []
  @ObservationIgnored var waiting: [Kept]
  /// a finger takes one of them somewhere else
  var isCarrying = false
  /// a card is drawn down by its head, far enough to become a face there: whose, and where the finger is
  var falling: (s: Session, at: CGPoint)?
  /// the row of the list that is drawn aside (RowSwipe.swift)
  var swiped: String?
  /// the card that became a face last, until somebody is opened
  weak var lastAway: Watch? { didSet { if lastAway != nil { lastShut = nil } } }
  /// a card on its way in, under a finger from outside of the screen (EdgePull.swift)
  var pull: Inward?
  /// who was closed last, and at which side: a pull from that edge brings it back (EdgePull.swift)
  @ObservationIgnored var lastShut: (s: Session, edge: Watch.Side)?
  /// how wide the button for the left thumb is: something may stand beside it (Idea.swift)
  var thumbWide: CGFloat = 0
  /// at which side the next one opens, and the megaphone, when nobody is open: where the last card stood that was alone
  var side: Watch.Side { didSet { if remembers { UserDefaults.standard.set(side.rawValue, forKey: "side") } } }
  /// the pinned ones stand at the sides instead of in the bar
  /// since when the two of the last time are waited for (Two.swift)
  @ObservationIgnored var triesTwo: Date?
  /// which place of an oracle was read last on this device
  @ObservationIgnored var lastPlace: [String: String] { didSet { if remembers { UserDefaults.standard.set(lastPlace, forKey: "lastPlace") } } }
  /// the four one talks to most stand at the foot of every page but the first (Dock.swift)
  var docks: Bool { didSet { if remembers { UserDefaults.standard.set(docks, forKey: "docks") }; if docks { dockLow = false } } }
  /// the person has pushed it down, out of the way: it stays there, on every page, until they bring it back (DockLow.swift)
  var dockLow: Bool { didSet { if remembers, dockLow != oldValue { UserDefaults.standard.set(dockLow, forKey: "dockLow") } } }
  /// so far a finger has it on the way down
  var dockPull: CGFloat = 0
  /// one reads down the page, and it has stepped out of sight
  var dockAway = false
  /// where on the page the finger last turned round
  @ObservationIgnored var dockTurn: CGFloat = 0
  var pinsAside: Bool { didSet { if remembers { UserDefaults.standard.set(pinsAside, forKey: "pinsAside") }; setPins() } }
  /// one message to many is being written: it stands where the sidebar is
  var horn: Horn?
  func call(_ m: Machine, _ c: Crew? = nil) { horn = Horn(m, c); horn?.focus.take() }
  func call(_ w: Work) { horn = Horn(w); horn?.focus.take() }
  func callEverybody() { horn = Horn(everybody: machines.flatMap(\.sessions)); horn?.focus.take() }
  static var everywhere: String { L("ทุกเครื่อง", "all computers") }
  /// one message to this oracle in every place it is
  func callAll(_ s: Session) { horn = Horn(soul(s), in: spots(of: s).map(\.session)); horn?.focus.take() }
  /// Something of the person's own is on its way: from a sidebar, to many at once, a session that is being opened. An iPad lets it go before it sleeps
  var isSending: Bool { watches.contains(where: \.isSending) || horn?.isGoing == true || sounding?.isGoing == true || opener?.isBusy == true || pad.givings.values.contains(where: \.isBusy) }
  /// what Claude Code can be told to do in each account, and when that was asked
  var skills: [Account: [Skill]] = [:]
  @ObservationIgnored var learned: [Account: Date] = [:]
  /// the menu of whoever was pressed (OracleMenu.swift)
  let menu = OracleMenu()
  /// somebody is held, and may be taken to a side of the window (TwoZones.swift)
  let taking = Taking()
  /// those who stand first at work because the person asked for it (MenuApps.swift)
  @ObservationIgnored var inFrontDue: Set<String> = []
  /// somebody can see this window: else nobody is read
  var isSeen = true { didSet { if slate.isLooked != isSeen { slate.isLooked = isSeen } } }
  /// the window's own measure, for a finger that goes from a tile to a line of its menu
  static let space = "desk"

  func at(_ x: Session) -> String { x.user == me ? x.host : "\(x.host) \(x.user)" }
  func at(_ c: Crew) -> String { c.user == me ? c.host : "\(c.host) \(c.user)" }
  func symbol(of x: Session) -> String { symbol(of: x.host) }
  func symbol(of host: String) -> String { (reach.board.accounts.first { $0.host == host && $0.kind != nil }?.kind)?.symbol ?? "desktopcomputer" }
  /// Every computer and worktree an oracle is on. Always in the same order, so that a finger learns where each one stands: by computer, and there its own
  /// folder before the worktrees
  func spots(of s: Session) -> [Spot] {
    let me = me, unread = unread, mute = Set(reach.board.accounts.filter { $0.quiet != nil }.map(\.account)), all = (reach.board.soul(of: s.chat)?.bodies ?? []).filter { !$0.pane.isEmpty && !$0.isWaking }.map { shown($0, mute: mute.contains($0.account), unread) }
    return all.map { x in Spot(session: x, symbol: symbol(of: x), at: at(x), what: x.job(me) ?? x.says(me) ?? L("แชทหลัก", "main chat"), isJob: x.worktree != nil, about: [Mood(x).words, x.worktree == nil ? nil : x.says(me)].compactMap { $0 }.joined(separator: " · ")) }
      .sorted { a, b in
        a.at != b.at ? a.at.localizedStandardCompare(b.at) == .orderedAscending : a.isJob != b.isJob ? !a.isJob : a.isJob && a.what != b.what ? a.what.localizedStandardCompare(b.what) == .orderedAscending : a.session.pane.localizedStandardCompare(b.session.pane) == .orderedAscending
      }
  }
  /// a click on somebody: they come into the sidebar. Once more on the same one: a face at the side
  func look(_ s: Session, beside: Bool = Desk.isAside) { if let w = looked(s), horn == nil || w !== corner { again(w, beside: beside) } else { read(s, beside: beside) } }
  /// into the sidebar, in the place of whatever stands there, or beside it: this one place
  func read(_ s: Session, beside: Bool = Desk.isAside) { reads(s, beside, all: false) }
  /// An oracle, and nobody has said which of its places: the one that was read last on this device, and nobody was yet: its main chat, of several the one where something happened last. All of
  /// them at once are a press away. (It came up with all of them at first, and nobody could tell where the words went)
  func readMain(_ s: Session, beside: Bool = Desk.isAside) { read(main(of: s), beside: beside) }
  func main(of s: Session) -> Session {
    let all = spots(of: s).map(\.session).filter { !$0.isAsleep }
    if let k = lastPlace[soul(s)], let there = all.first(where: { $0.spot == k }) { return there }
    let mains = all.filter { $0.worktree == nil }
    func last(_ x: Session) -> Double { Mood(x) == .works ? .infinity : said(x) }
    return (mains.isEmpty ? all : mains).reduce(nil as Session?) { a, b in a.map { last(b) > last($0) ? b : $0 } ?? b } ?? s
  }
  /// The megaphone at the head of its places is one thing with the one in the field: pressed, all of them are read together and all of them hear what is written, until a place is pressed, or the cross in the field.
  /// (For some hours they were two, and with the megaphone on there was still an arrow that spoke to one place only. Nat, 31 Dec 2026)
  func goesToAll(_ w: Watch, _ s: Session) -> Bool { w.isAll && !w.isApart && !w.isScreen && w.asks == nil && w.bags.isEmpty && spots(of: s).count { !$0.session.isAsleep } > 1 }
  func sends(_ w: Watch) {
    guard let s = w.session else { return w.send(reach) }
    if goesApart(w, s) { return splitsOff(w) }
    // (who hears it is settled before the page turns: on the screen the words go to this one place only)
    let all = goesToAll(w, s)
    w.followsWords()
    if all { tellsAll(w, s) } else { w.send(reach) }
  }
  /// What is written in this field begins a piece of work beside this chat. (Also while its oracle asks something: these words are for somebody else)
  func goesApart(_ w: Watch, _ s: Session) -> Bool { w.isApart && splitsFrom(s) != nil }
  /// What stands in the field of its card goes to every place it is in: as ⌘L does it in herdr. A command wants a second one, so it goes the way of the megaphone
  func tellsAll(_ w: Watch, _ s: Session) {
    let text = w.draft.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty, !Horn.isCommand(text) else { callAll(s); horn?.draft = text; w.draft = ""; return }
    let h = Horn(soul(s), in: spots(of: s).map(\.session).filter { !$0.isAsleep })
    (h.draft, w.draft, w.every) = (text, "", h)
    h.send(self)
    Task { @MainActor in
      while h.isGoing { try? await Task.sleep(for: .milliseconds(200)) }
      w.scroller.jump()
      try? await Task.sleep(for: .seconds(6))
      if w.every === h, !h.ways.values.contains(where: { if case .failed = $0 { true } else { false } }) { w.every = nil }
    }
  }
  /// the same, but somebody who is in several places comes up with all of them at once. Words written there go to this one
  func readAll(_ s: Session, beside: Bool = Desk.isAside) { reads(s, beside, all: spots(of: s).count > 1) }
  /// a press on one of its places while the megaphone is on: from now on that one alone is read and hears what is written. What stands in the field stays there
  func aims(_ w: Watch, at s: Session) {
    let words = w.draft
    w.draft = ""; read(s)
    if let now = looked(s), now.draft.isEmpty { now.draft = words }
  }
  private func reads(_ s: Session, _ beside: Bool, all: Bool) {
    // (the app of one oracle has nobody else in it: that one comes up in Oracle Desk)
    guard Solo.isMine(soul(s)) else { return Sister.desk.open(s.chat) }
    (horn, lastAway, lastShut) = (nil, nil, nil); hears(s); if !Boot.shared.store.news.known.contains(s.id), s.status == "done" { unheard.insert(s.id) }; if lastPlace[soul(s)] != s.spot { lastPlace[soul(s)] = s.spot }; let w = card(for: s, beside: beside); w.look(s); w.turn(all: false); if all { w.turn(all: true) }; evens()
  }
  /// Oracle One sends somebody here: their card, as soon as their computer has answered
  func shows(_ chat: ChatID) {
    Task {
      for _ in 0..<150 {
        if let s = machines.flatMap({ $0.sessions + $0.asleep }).first(where: { $0.chat == chat }) { return read(s) }
        try? await Task.sleep(for: .milliseconds(200))
      }
    }
  }
  /// this card fills the window, and nothing else is seen until it is small again. Whoever is open beside it comes back then
  var filling: Watch?
  /// the card that is in two hands at this moment (Tear.swift)
  var tear: Tear?
  /// Two that are open stand side by side at this side, and the page has all the rest. nil: one at each side. It stays so for the next two, and after a new start
  var joined = UserDefaults.standard.string(forKey: "joined").flatMap(Watch.Side.init) { didSet { if joined != oldValue { UserDefaults.standard.set(joined?.rawValue, forKey: "joined") } } }
  func isPinned(_ s: Session) -> Bool { files.state.pinned.contains(s.spot) }
  /// put among the pins by hand: before the one that stands at this place, or behind all of them. An oracle that is pinned already goes there
  func pin(_ s: Session, at i: Int, alone: Bool) {
    let was = files.state.pinned, mine = pins.map(\.session).filter { alone ? $0.spot == s.spot : soul($0) == soul(s) }, k = mine.first?.spot ?? s.spot, others = taking.chips.map(\.spot).filter { $0 != k }
    withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.22)) {
      files.update { st in
        st.pinned.removeAll { $0 == k }
        st.pinned.insert(k, at: i < others.count ? st.pinned.firstIndex(of: others[i]) ?? st.pinned.count : others.last.flatMap { l in st.pinned.firstIndex(of: l).map { $0 + 1 } } ?? st.pinned.count)
      }
    }
    guard mine.isEmpty else { return }
    if pinsAside { setPins() }
    told = Told(face: face(s), who: names[s.id] ?? s.soul, what: L("ปักหมุดแล้ว", "is pinned")) { [weak self] in guard let self else { return }; files.update { st in if !was.contains(k) { st.pinned.removeAll { $0 == k } } }; if pinsAside { setPins() } }
  }
  func pin(_ s: Session, _ on: Bool) { let k = s.spot; files.update { st in st.pinned.removeAll { $0 == k }; if on { st.pinned.append(k) } } }
  /// Another app of this Mac may have changed them, or how far a chat was read. (And whoever stands open is read as soon as the words are noted)
  func reread() { let store = Boot.shared.store; if files.reload() || opened.contains(where: { w in w.session.map { store.news.new.contains($0.id) } == true }) { store.seesNews() } }

  // ── a new session ──
  func start(_ machine: Machine? = nil, _ crew: Crew? = nil) { opener = Opener(self, machine?.id, crew?.id) }
  func leave() { opener = nil }
  /// it is there: its computer and its herdr session are unfolded, and it is marked for some seconds
  func arrived(_ b: Session) { opener = nil; point(at: b) }
  func point(at b: Session) {
    // (only in the list does anybody stand)
    if !page.isList || pile != nil { page = .level(level) }
    if level == .works { if let w = works.first(where: { $0.sessions.contains { $0.id == b.id } }) { turned.insert(w.id) } }
    if let m = machines.first(where: { $0.id == b.host }), !isOpen(m) { turn(m) }
    // (a herdr session that was empty until now stands in the list with the next look)
    if ((fold ?? level) == .sessions) == turned.contains(b.place) { turn(b.place) }
    fresh = b.id
    Task { try? await Task.sleep(for: .seconds(6)); if fresh == b.id { fresh = nil } }
  }
}
