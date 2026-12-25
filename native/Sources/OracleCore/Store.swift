import Foundation
import Observation

/// everything the three apps show, kept current from purrbot's event stream. Lists read `chats`; an open chat reads its
/// Conversation. Nothing here knows how anything looks.
@MainActor @Observable public final class OracleStore {
  public private(set) var connection: Connection = .connecting
  public internal(set) var chats: [ChatID: Chat] = [:]
  public internal(set) var teams: [Team] = []
  public internal(set) var jobs: [Job] = []
  public internal(set) var models: [ModelChoice] = []
  /// the chat on the screen while the window is in front: it is read as it arrives
  public var open: ChatID? { didSet { if let open { visit(open, again: open == oldValue) } } }
  public var isFront = true { didSet { if isFront, !oldValue { if files.reload() { rebuild() }; if let open { markRead(open) } } } }

  public let isDemo: Bool
  @ObservationIgnored public let api: PurrAPI
  @ObservationIgnored public let files: Files
  /// for notifications: something waits, or an answer came while nobody looked
  @ObservationIgnored public var onNeed: ((Chat, Ask) -> Void)?
  @ObservationIgnored public var onAnswer: ((Chat, Message) -> Void)?
  @ObservationIgnored public var onAskGone: ((String) -> Void)?

  @ObservationIgnored var conversations: [ChatID: Conversation] = [:]
  @ObservationIgnored var running: [ChatID: Task<Void, Never>] = [:]
  // what purrbot said last; rebuild() makes `chats` out of it
  @ObservationIgnored var contacts: [WireContact] = []
  /// a person wrote the list of oracles (or a demo did); without one it is made from purrbot's sessions (People.swift)
  @ObservationIgnored let hasOwnList: Bool
  @ObservationIgnored var looks: [String: WireLook] = [:]
  @ObservationIgnored var looked: Set<String> = []
  @ObservationIgnored var sessions: [String: WireSession] = [:]
  @ObservationIgnored var states: [String: WireSessionState] = [:]
  @ObservationIgnored var agents: [String: WireAgent] = [:]
  @ObservationIgnored var asks: [String: [Ask]] = [:]
  @ObservationIgnored var menus: [String: Ask] = [:]
  @ObservationIgnored var answered: Set<String> = []
  @ObservationIgnored var rooms: [WireRoom] = []
  /// "b:<team>/<bot>" -> the chat that shows it
  @ObservationIgnored var alias: [ChatID: ChatID] = [:]
  @ObservationIgnored var lasts: [String: SavedLast] = [:]
  @ObservationIgnored var oldTopics: [WireTopic] = []
  @ObservationIgnored var doing: [String: Doing] = [:]
  @ObservationIgnored var since: [String: Date] = [:]
  @ObservationIgnored var lastRead: [String: Date] = [:]
  /// how many seconds it took to read a session's transcript
  @ObservationIgnored var cost: [String: Double] = [:]
  @ObservationIgnored var reading: Set<String> = []
  @ObservationIgnored private var loop: [Task<Void, Never>] = []
  @ObservationIgnored private var rebuilding = false
  @ObservationIgnored private var wants: Set<Want> = []
  @ObservationIgnored private var fetching = false
  @ObservationIgnored var askingModels = false
  /// the sessions with a running chat turn, as the last working.changed named them
  @ObservationIgnored var busy: Set<String>?
  @ObservationIgnored var teamRows: [WireTeam] = []

  /// purrbot has given its lists once: teams, groups and sessions are known, not only the contacts of this Mac
  public internal(set) var isListed = false

  public init(api: PurrAPI, files: Files, demo: Bool = false, contacts: [WireContact]? = nil) {
    self.api = api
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
    for (id, q) in l.queue where !q.isEmpty { conversation(id).queue = q }
    for (id, d) in l.drafts where !d.isEmpty { conversation(id).draft = d }
    // on their way when the app was closed. They are not sent again by themselves: an oracle would do the thing twice. The
    // transcript tells which of them arrived (settle); the others stand there as not sent, for the person to decide
    for (id, q) in l.left ?? [:] { conversation(id).pending = q.map { var m = Message(id: $0.id, author: .me, text: $0.text, at: $0.at); m.files = $0.files; m.delivery = .notSent; return m } }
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
  public var working: [Chat] { chats.values.filter(\.state.isWorking).sorted { $0.id < $1.id } }
  public var unread: [Chat] { chats.values.filter { $0.unread && !$0.muted }.sorted(by: Self.newest) }
  /// oracles, topics and groups by last activity: one list of everything a person talks to
  public var recent: [Chat] { chats.values.filter { [.oracle, .topic, .group].contains($0.kind) || ($0.kind == .bot && $0.last != nil) }.sorted(by: Self.newest) }
  /// by its id, or by its name in a team ("b:<team>/<bot>")
  public func chat(_ id: ChatID) -> Chat? { chats[id] ?? alias[id].flatMap { chats[$0] } }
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
      if c.about?.lowercased().contains(w) == true || c.place?.folder.lowercased().contains(w) == true { return 2 }
      return c.last?.text.lowercased().contains(w) == true ? 3 : nil
    }
    return chats.values.compactMap { c in rank(c).map { ($0, c) } }.sorted { $0.0 != $1.0 ? $0.0 < $1.0 : Self.newest($0.1, $1.1) }.map(\.1)
  }

  // ── running ──
  public func start() {
    guard loop.isEmpty else { return }
    loop.append(Task { [weak self] in
      var wait = 0.5
      while !Task.isCancelled {
        guard let self else { return }
        do {
          for try await e in self.api.events() { wait = 0.5; await self.on(e) }
          self.connection = .offline("")
        } catch { self.connection = .offline(error.localizedDescription) }
        try? await Task.sleep(for: .seconds(wait))
        wait = min(wait * 2, 15)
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
        for c in self.conversations.values where c.expecting != nil || (c.turn != nil && c.turn?.own == false) { await self.sync(c.id) }
        if n % 30 == 0 { await self.refresh() }
      }
    })
  }
  public func stop() { loop.forEach { $0.cancel() }; loop = [] }
  /// try the connection now instead of at the end of the wait
  public func reconnect() { stop(); connection = .connecting; start() }
  /// the app was away (a phone suspends it, and its line is dead without saying so): a new line, and what was missed.
  /// Nothing on the screen says so unless it fails.
  public func comeBack() {
    stop()
    start()
    Task { if let open { await sync(open) } }
  }

  private func on(_ e: WireEvent) async {
    switch e.type {
    case "hello":
      connection = .online
      await refresh()
      for id in conversations.keys { if conversations[id]?.queue.isEmpty == false { pump(id) } }
      if let open { await sync(open) }
    case "sessions.changed": for s in e.ids ?? [] { touched(s) }
    case "working.changed": busy = Set(e.ids ?? []); want(.states)
    case "turn.started", "turn.ended", "agents.changed": want(.states)
    case "approvals.changed": want(.asks)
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
