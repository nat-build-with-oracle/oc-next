import Foundation
import Observation

/// everything the three apps show, kept current from purrbot's event stream. Lists read `chats`; an open chat reads its
/// Conversation. Nothing here knows how anything looks.
@MainActor @Observable public final class OracleStore {
  public private(set) var connection: Connection = .connecting
  public internal(set) var chats: [ChatID: Chat] = [:] { didSet { let n = chats.values.count(where: \.needsYou); if n != waits { waits = n } } }
  /// How many wait for the person. A number of its own: the sign in the menu bar shows only this, and macOS draws it on every screen each time it is touched
  public private(set) var waits = 0
  public internal(set) var teams: [Team] = []
  public internal(set) var jobs: [Job] = []
  public internal(set) var models: [ModelChoice] = []
  /// the chat on the screen while the window is in front: it is read as it arrives
  public var open: ChatID? { didSet {
    // The one that was open stood still for so long (`isHeld`): now it may follow what has become of its work. And a row whose work has
    // ended (a notification of its answer leads here) comes back now, not with the next look at the lists
    if oldValue != open, oldValue != nil || open.map({ chat($0) == nil }) == true { arriving = isBack ? nil : open; rebuild(); arriving = nil }
    if let open { visit(open, again: isBack || open == oldValue) }
  } }
  /// a window with this chat came to the front: a Mac or an iPad can have several. What it had loaded, and where one reads, stays
  public func front(_ id: ChatID) { if open != id { isBack = true; open = id; isBack = false } }
  @ObservationIgnored private var isBack = false
  /// the chat that is being opened right now: nobody has looked at it yet, so it may still take its newest work
  @ObservationIgnored private(set) var arriving: ChatID?
  /// What a window shows; nil while a phone shows its list. It stays as it is for as long (`isHeld`), also behind another window. A window
  /// says this before it says which chat is open
  public func shows(_ id: ChatID?, in window: AnyObject) {
    windows.removeAll { $0.window == nil || $0.window === window }
    if let id { windows.append(Shown(window: window, chat: id)); if chat(id) == nil { setNeedsRebuild() } }
  }
  var shown: [ChatID] { windows.compactMap { $0.window == nil ? nil : $0.chat } }
  private struct Shown { weak var window: AnyObject?; let chat: ChatID }
  @ObservationIgnored private var windows: [Shown] = []
  public var isFront = true { didSet { if isFront, !oldValue { if files.reload() { rebuild() }; if let open { markRead(open) }; seesNews() } } }

  public let isDemo: Bool
  @ObservationIgnored public let api: PurrAPI
  @ObservationIgnored public let files: Files
  /// for notifications: something waits, or an answer came while nobody looked
  @ObservationIgnored public var onNeed: ((Chat, Ask) -> Void)?
  @ObservationIgnored public var onAnswer: ((Chat, Message) -> Void)?
  @ObservationIgnored public var onAskGone: ((String) -> Void)?
  /// purrbot was asked what waits: tells of any request, also one from before this start, whether it still does
  @ObservationIgnored public var onAsks: ((_ waits: @escaping @Sendable (String) -> Bool) -> Void)?
  /// a chat was read to its end
  @ObservationIgnored public var onRead: ((ChatID) -> Void)?
  /// something the person wrote went out
  @ObservationIgnored public var onSent: (() -> Void)?

  @ObservationIgnored var conversations: [ChatID: Conversation] = [:]
  @ObservationIgnored var running: [ChatID: Task<Void, Never>] = [:]
  // what purrbot said last; rebuild() makes `chats` out of it
  @ObservationIgnored var contacts: [WireContact] = []
  /// a person wrote the list of oracles (or a demo did); without one it is made from purrbot's sessions (People.swift)
  @ObservationIgnored let hasOwnList: Bool
  /// the list is made of sessions (Reach): their last lines are read too
  @ObservationIgnored public let readsRows: Bool
  /// the last lines come with the lists (FarReach): no transcript is read for them
  @ObservationIgnored let hearsLasts: Bool
  @ObservationIgnored var looks: [String: WireLook] = [:]
  @ObservationIgnored var looked: Set<String> = []
  @ObservationIgnored var sessions: [String: WireSession] = [:]
  /// sessions that have no transcript any more
  @ObservationIgnored var gone: Set<String> = []
  @ObservationIgnored var states: [String: WireSessionState] = [:]
  @ObservationIgnored var agents: [String: WireAgent] = [:]
  @ObservationIgnored var asks: [String: [Ask]] = [:]
  @ObservationIgnored var menus: [String: Ask] = [:]
  @ObservationIgnored var answered: Set<String> = []
  /// the requests as purrbot gave them, and what was said so far to the ones that are an oracle's own questions
  @ObservationIgnored var requests: [String: WireApproval] = [:]
  @ObservationIgnored var said: [String: [String]] = [:]
  /// the choice "in my own words" that every question of an oracle has; the kit has the words (several: more than one may be picked)
  public static var ownWords: (_ several: Bool) -> String = { _ in "…" }
  /// why a task, or a speaker's answer in a group, ended that the person stopped
  public static var stoppedWords: (_ task: Bool) -> String = { _ in "…" }
  /// why a chat with a transcript of so many bytes does not open
  public static var longWords: (_ bytes: Double) -> String = { _ in "…" }
  /// purrbot has told once which sessions there are, and how large
  @ObservationIgnored var hasRows = false
  /// when a card came up, and when something else took its place or lay over it: an answer sooner than that was meant for what was there before
  @ObservationIgnored var appeared: [String: Date] = [:]
  @ObservationIgnored var held = Date.distantPast
  /// what is on the screen has just changed under the finger (a long request was opened to be read)
  public func holdAnswers() { held = .now }
  /// false while it is being made: only what is complete is written down
  @ObservationIgnored var isMade = false
  @ObservationIgnored var rooms: [WireRoom] = []
  /// "b:<team>/<bot>" -> the chat that shows it
  @ObservationIgnored var alias: [ChatID: ChatID] = [:]
  @ObservationIgnored var lasts: [String: SavedLast] = [:]
  /// copies of pictures that lie on a computer, by message and path, and since when they are here (Remote.swift)
  @ObservationIgnored var copies: [String: (url: URL, at: Date)] = [:]
  /// goes up when somebody said something later than was known (`said`)
  var saidAnew = 0
  /// what nobody has read yet, for an app without chats (Unread.swift). It says itself who stands open before the person's eyes just now, or did when these very lines were there
  public internal(set) var news = News()
  @ObservationIgnored public var isBeingRead: ((_ session: String, _ to: SavedLast) -> Bool)?
  @ObservationIgnored var oldTopics: [WireTopic] = []
  @ObservationIgnored var doing: [String: Doing] = [:]
  @ObservationIgnored var since: [String: Date] = [:]
  /// sessions that were stopped and that purrbot still calls working, and when that was seen
  @ObservationIgnored var halted: [String: Date] = [:]
  /// when an own turn of a session ended: a state that was asked for before that comes late
  @ObservationIgnored var ended: [String: Date] = [:]
  /// when this app came, or came back
  @ObservationIgnored private var came = Date.distantPast
  /// The start of a turn that is seen for the first time. purrbot does not say when one began: whatever is under way when the
  /// app comes was so before, and has no number (`distantPast`), because counting from now would be wrong. A phone is
  /// opened for a moment and put away again all day.
  func firstSight(_ now: Date = .now) -> Date { now.timeIntervalSince(came) < 5 ? .distantPast : now }
  @ObservationIgnored var lastRead: [String: Date] = [:]
  /// how many seconds it took to read a session's transcript
  @ObservationIgnored var cost: [String: Double] = [:]
  @ObservationIgnored var reading: Set<String> = []
  /// the last lines of all chats are being asked for, and somebody wanted that once more meanwhile
  @ObservationIgnored var readsLasts = false
  /// they are written down in a moment (`take`)
  @ObservationIgnored var keepsLasts = false
  @ObservationIgnored public private(set) var isResting = false
  @ObservationIgnored var readsAgain = false
  @ObservationIgnored private var loop: [Task<Void, Never>] = []
  @ObservationIgnored private var rebuilding = false
  @ObservationIgnored private var wants: Set<Want> = []
  @ObservationIgnored private var fetching = false
  @ObservationIgnored var askingModels = false
  /// the sessions with a running chat turn, as the last working.changed named them
  @ObservationIgnored var busy: Set<String>?
  @ObservationIgnored var teamRows: [WireTeam] = []
  /// the sessions of the chats, as the lists for the next start have them (`keepLists`)
  @ObservationIgnored var onDisk: Set<String> = []

  /// purrbot has given its lists once: teams, groups and sessions are known, not only the contacts of this Mac
  public internal(set) var isListed = false

  public init(api: PurrAPI, files: Files, demo: Bool = false, contacts: [WireContact]? = nil, readsRows: Bool = false) {
    self.api = api
    self.readsRows = readsRows
    hearsLasts = api is FarReach
    self.files = files
    isDemo = demo
    let list = contacts ?? files.contacts()
    hasOwnList = contacts != nil || !list.isEmpty
    self.contacts = list
    lasts = files.lasts()
    oldTopics = files.oldTopics()
    if !hasOwnList, let k = files.known() {
      sessions = Dictionary(k.sessions.map { ($0.sessionId, $0) }, uniquingKeysWith: { a, _ in a })
      (teamRows, rooms, looks) = (k.teams, k.rooms, k.looks)
      self.contacts = people(k.sessions)
    }
    let l = files.local()
    said = l.said ?? [:]
    for (id, q) in l.queue where !q.isEmpty { conversation(id).queue = q }
    for (id, d) in l.drafts where !d.isEmpty { conversation(id).draft = d }
    for (id, q) in l.quotes ?? [:] { conversation(id).quote = q }
    // a phone ends an app that lies behind others: one that was still on its way up starts again
    for (id, f) in l.files ?? [:] { conversation(id).files = f.filter { !$0.path.isEmpty }; attach(f.filter { $0.path.isEmpty }.compactMap(\.local), to: id) }
    // on their way when the app was closed. They are not sent again by themselves: an oracle would do the thing twice. The
    // transcript tells which of them arrived (settle); the others stand there as not sent, for the person to decide
    for (id, q) in l.left ?? [:] { for x in q { conversation(id).after[x.id] = x.after }; conversation(id).pending = q.map { var m = Message(id: $0.id, author: .me, text: $0.text, at: $0.at); m.files = $0.files; m.delivery = .notSent; return m } }
    isMade = true
    if readsRows, !hearsLasts { files.begins(isDemo: demo) }
    (api as? FarReach)?.fills(self)
    rebuild()
  }

  // ── lists ──
  private static func newest(_ a: Chat, _ b: Chat) -> Bool {
    if a.pinned != b.pinned { return a.pinned }
    let x = a.at ?? .distantPast, y = b.at ?? .distantPast
    return x == y ? a.name < b.name : x > y
  }
  private func list(_ kind: ChatKind) -> [Chat] { chats.values.filter { $0.kind == kind }.sorted(by: Self.newest) }
  public var oracles: [Chat] { list(.oracle) }
  public var groups: [Chat] { list(.group) }
  /// agent sessions that run on this Mac now and are nobody's chat yet
  public var fleet: [Chat] { list(.session) }
  public func topics(of oracle: ChatID) -> [Chat] { chats.values.filter { $0.kind == .topic && $0.parent == oracle }.sorted(by: Self.newest) }
  /// waits for a person, the longest wait first
  public var needsYou: [Chat] { chats.values.filter(\.needsYou).sorted { ($0.asks.first?.at ?? .now, $0.id) < ($1.asks.first?.at ?? .now, $1.id) } }
  /// a request by its id, and the chat it stands in now
  public func waiting(_ ask: String) -> (chat: Chat, ask: Ask)? { chats.values.lazy.compactMap { c in c.asks.first { $0.id == ask }.map { (c, $0) } }.min { $0.0.id < $1.0.id } }
  public var working: [Chat] { chats.values.filter(\.state.isWorking).sorted { $0.id < $1.id } }
  /// something of the person's own is on its way out
  public var isSending: Bool { !running.isEmpty || conversations.values.contains(where: \.sendsWhenUp) }
  public var unread: [Chat] { chats.values.filter { $0.unread && !$0.muted }.sorted(by: Self.newest) }
  /// oracles, topics and groups by last activity: one list of everything a person talks to
  public var recent: [Chat] { chats.values.filter { [.oracle, .topic, .group].contains($0.kind) || ($0.kind == .bot && $0.last != nil) }.sorted(by: Self.newest) }
  /// by its id, by its name in a team ("b:<team>/<bot>"), or by a session that had a row of its own ("s:<session>")
  public func chat(_ id: ChatID) -> Chat? { chats[place(id)] }
  /// where a chat's id leads now
  func place(_ id: ChatID) -> ChatID { chats[id] == nil ? alias[id] ?? id : id }
  public func bots(of team: String) -> [Chat] { teams.first { $0.id == team }?.bots.compactMap { chats[$0] } ?? [] }
  public func jobs(of bot: ChatID) -> [Job] { jobs.filter { $0.bot == bot } }
  /// for the command palette: every chat whose name, work or last words match, best first
  public func find(_ words: String) -> [Chat] {
    let w = words.trimmingCharacters(in: .whitespaces).lowercased()
    guard !w.isEmpty else { return needsYou + recent.filter { !$0.needsYou } }
    func rank(_ c: Chat) -> Int? {
      let name = c.name.lowercased()
      if name.hasPrefix(w) { return 0 }
      if name.contains(w) { return 1 }
      if c.about?.lowercased().contains(w) == true || c.place?.folder.lowercased().contains(w) == true || (readsRows && c.place?.hsession?.lowercased().contains(w) == true) { return 2 }
      return c.last?.text.lowercased().contains(w) == true ? 3 : nil
    }
    return chats.values.compactMap { c in rank(c).map { ($0, c) } }.sorted { $0.0 != $1.0 ? $0.0 < $1.0 : Self.newest($0.1, $1.1) }.map(\.1)
  }

  // ── running ──
  public func start() {
    guard loop.isEmpty else { return }
    isResting = false
    loop.append(Task { [weak self] in
      var wait = 0.5
      while !Task.isCancelled {
        guard let self else { return }
        do {
          for try await e in self.api.events() { wait = 0.5; await self.on(e) }
          // stopped, not broken
          if Task.isCancelled { return }
          self.lostLine("")
        } catch { if Task.isCancelled { return }; self.lostLine(error.localizedDescription) }
        try? await Task.sleep(for: .seconds(wait))
        // on an iPad somebody looks at it, and is waiting for the Mac
        wait = min(wait * 2, readsRows ? 4 : 15)
      }
    })
    // panes are followed by reading; and once a minute everything is asked again, in case an event was lost
    loop.append(Task { [weak self] in
      var n = 0
      while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(2))
        guard let self, self.connection.isOnline else { continue }
        n += 1
        for c in self.conversations.values where self.hasAnswer(c) { await self.loadStates(); c.expecting = nil }
        // (a device is told when a chat grows. Only the one that somebody looks at is asked for beside that, and not on a phone's line)
        let calm = self.hearsLasts, saves = Thrift.shared.saves
        for c in self.conversations.values where c.expecting != nil || (c.turn != nil && c.turn?.own == false && (!calm || (!saves && (c.id == self.open || self.shown.contains(c.id))))) { await self.sync(c.id) }
        if n % 30 == 0 { await self.refresh() }
      }
    })
  }
  public func stop() { loop.forEach { $0.cancel() }; loop = []; lostLine("") }
  /// for good, because another computer takes its place: what still runs here is neither told nor written down any more
  public func end() { stop(); isMade = false; (onNeed, onAnswer, onAskGone, onRead, onAsks, onSent) = (nil, nil, nil, nil, nil, nil) }
  private func lostLine(_ why: String) { connection = .offline(why); for c in conversations.values { c.missed = true } }
  var isRunning: Bool { !loop.isEmpty }
  /// nobody looks: the line is closed, and nothing says so on the screen. `comeBack` opens it again
  public func rest() { let was = connection; stop(); connection = was; isResting = true }
  /// try the connection now instead of at the end of the wait
  public func reconnect() { stop(); connection = .connecting; api.renew(); start() }
  /// the app was away (a phone suspends it, and its line is dead without saying so): a new line, and what was missed.
  /// Nothing on the screen says so unless it fails.
  public func comeBack() {
    let was = connection
    stop()
    connection = was
    // over HTTP/2 a new request goes on the old line, and an answer under way hangs on one of its own: all of them anew. The stream of
    // that answer ends here, and it is followed in the transcript
    api.renew()
    start()
    Task { if let open { await sync(open) } }
  }

  private func on(_ e: WireEvent) async {
    switch e.type {
    case "hello":
      connection = .online
      came = .now
      await refresh()
      for id in conversations.keys { if conversations[id]?.queue.isEmpty == false { pump(id) } }
      // every chat that some window shows. Not waited for: no event is heard until this returns
      for c in conversations.values where c.phase == .ready || c.id == open || shown.contains(c.id) { Task { await sync(c.id) } }
    case "sessions.changed": for s in e.ids ?? [] { touched(s) }
    case "working.changed": busy = Set(e.ids ?? []); want(.states)
    case "turn.started", "turn.ended", "agents.changed": want(.states)
    case "approvals.changed": want(.asks); want(.states)
    case "rooms.changed": want(.rooms)
    case "tasks.changed": want(.jobs)
    default: break
    }
  }
  /// Events come in bursts (a turn's start names three at once) and one answer may be slow. Each kind is asked once
  /// more after the burst, one after the other, and the event stream is never kept waiting.
  enum Want: Hashable { case states, asks, rooms, jobs, sessions }
  func want(_ w: Want) {
    wants.insert(w)
    guard !fetching else { return }
    fetching = true
    Task {
      while let w = wants.popFirst() {
        switch w {
        case .states: await loadStates()
        case .asks: await loadAsks()
        case .rooms: await loadRooms(nil)
        case .jobs: await loadJobs()
        case .sessions: await loadSessions()
        }
      }
      fetching = false
    }
  }
  func setNeedsRebuild() {
    guard !rebuilding else { return }
    rebuilding = true
    Task { try? await Task.sleep(for: .milliseconds(60)); rebuilding = false; rebuild() }
  }
}
