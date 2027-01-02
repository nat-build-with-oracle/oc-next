import Foundation

/// Every place at once, as the store and the views ask for it. `Reach` goes to each of them itself, with ssh. `FarReach` asks the Oracle One of a
/// Mac: an iPad has no ssh, and should not have its keys
public protocol Reaching: PurrAPI {
  /// what the views read
  var board: ReachBoard { get }
  /// What it does now, out of the last bit of its transcript. nil: nothing new since the last look, or nobody knows
  func glance(_ s: String) async -> Glance?
  /// what the pane of this body shows right now
  func screen(_ s: String) async throws -> String
  /// `type` for a program, which cannot see what it would disturb. wakes: one that sleeps is woken for it; now: one that works gets the words all the same. Else an error says "it sleeps", or PurrError.atWork
  func tell(_ text: String, into s: String, wakes: Bool, now: Bool) async throws
  /// Esc in its pane: what a person at that terminal would press
  func interrupt(_ s: String) async throws
  /// this one can be put to sleep, or woken
  func canRest(_ s: String) -> Bool
  // to sleep and awake again (Sleeping.swift)
  /// anyway: the person knows what stops with it. Without that an error says what would (Stir.read)
  func sleep(_ s: String, anyway: Bool) async throws
  func rouse(_ s: String) async throws -> Woken
  /// several who sat in one room: together, and to their old places. What only a person may answer stands with the one it is about
  func rouse(room ids: [String]) async throws -> Risen
  /// a room is made of these, under this name; and everybody of a room goes to a space of their own again (Gather.swift)
  func gather(_ ids: [String], called name: String) async throws
  func part(_ ids: [String]) async throws
  /// what was said becomes words (Hearing.swift). wav: 16 bit, one channel, 16 kHz
  func hear(_ wav: Data) async throws -> Heard
  /// says something aloud, where the Mac has a voice for it (Hearing.swift): sound, to be played here
  func speak(_ text: String) async throws -> Data
  /// what was said there about these words, without waking anybody (Recalling.swift)
  func recall(_ s: String, _ question: String) async throws -> Recall
  /// another model for this one alone, and how hard it thinks (Minds.swift). It has to be through with what it does
  func think(_ s: String, model: String, effort: String?) async throws -> Mind
  /// A file on its way to the Mac, also a large one (BigFile.swift). chat: for whom it is, so that it goes on to that computer at once. tells: how much of it is there, 0 to 1
  func upload(_ file: URL, name: String, for chat: String?, tells: @escaping @Sendable (Double) -> Void) async throws -> WireUpload
  /// what stands in an issue, by "owner/repo#12"
  func issueText(_ id: String) async throws -> IssueText
  /// its inbox, its labs and what is open in its repository; a paper of it; its notes by their words; what stands in a pull request or an issue (HomeFiles.swift)
  func home(_ s: String) async throws -> OracleHome
  func homeRead(_ s: String, _ path: String) async throws -> HomeText
  func homeSeek(_ s: String, _ question: String) async throws -> [HomePaper]
  func homeWork(_ s: String, _ id: String) async throws -> IssueText
  /// its notes by what they mean, as far as they are read: whoever asks again hears more (HomeMind.swift)
  func homeMean(_ s: String, _ question: String) async throws -> HomeMeant
  func homeMap(_ s: String) async throws -> HomeMap
  /// which token this one runs on, by its name, and what is left of each (Tokens.swift)
  func tokens(_ s: String) async throws -> TokenBook
  /// the turns that these had between two moments, in seconds: a day where the person is (Turns.swift)
  func turns(_ all: [String], from: Double, to: Double) async throws -> TurnDay
  /// the same conversation, started again: on this token, or on the one it has
  func restart(_ s: String, token: String?, words: String?) async throws -> Woken
  /// what would stop with each of these
  func stirs(_ all: [String]) async throws -> [String: [Stir]]
  /// what one gets back when these sleep (Weigh.swift), and the clearing of what can be built anew in such a place: how many bytes it was
  func weights(_ all: [String]) async throws -> [String: Weight]
  func sweep(_ folder: String) async throws -> Double
  /// the servers that each of these has started and that go on without it (Servers.swift). Ends those of them that the person ticked, by their ids: who did not go comes back
  func servers(_ all: [String]) async throws -> [String: [LeftServer]]
  func end(_ s: String, servers ids: [String]) async throws -> [LeftServer]
  /// read more of this transcript from now on: false when that is all there is, or as much as one can hold
  @discardableResult func readsMore(_ s: String) -> Bool
  /// everybody in the herdr session of this body, on every computer that has a session of this name
  func session(of b: Body) -> [Body]
  // a new session, step by step (Starting.swift)
  func folders(of a: Account) async throws -> [Folder]
  /// what Claude Code can be told to do there by its name (Skills.swift)
  func skills(of a: Account) async throws -> [Skill]
  /// with what one can begin there (AgentKind.ways)
  func ways(of a: Account) async throws -> AgentKind.Found
  func open(_ f: Folder, in session: String, of a: Account, with way: String) async throws -> NewPane
  func settle(_ r: NewPane) async throws -> Opened
  func trust(_ r: NewPane) async throws
  func take(_ r: NewPane, _ words: String) async throws
  func discard(_ r: NewPane) async throws
  // a worktree of an oracle: a new one, what is in it only, and the end of its session (Worktrees.swift)
  func branch(off s: String, called name: String) async throws -> NewPane
  func unsaved(in s: String) async throws -> Unsaved
  func close(_ s: String) async throws
  /// somebody waits for the answers of these: read them as soon as they grow. true: that is done elsewhere, the store has nothing to do
  func peeks(_ sessions: [String]) -> Bool
  /// The pictures that were sent (SentShelf.swift); from how many on the older ones are offered to be cleared away, which deletes nothing; and the end of those with these names
  func sentPictures() async throws -> SentShelf
  func keepsSent(_ most: Int) async throws -> SentShelf
  func clearsSent(_ names: [String]) async throws -> SentShelf
  /// What plugins show there (PluginAsk.atDoor): the Oracle One of a Mac answers a device beside it. nil: nobody there knows them. An app on the Mac itself asks through a socket
  func plugins(_ q: PluginAsk) async -> Data?
}

// one purrbot has these; many places together do not (yet)
extension Reaching {
  public func glance(_ s: String) async -> Glance? { nil }
  private var none: PurrError { PurrError(status: 501, message: "not here") }
  public func tell(_ text: String, into s: String, wakes: Bool, now: Bool) async throws { throw none }
  public func rename(_ s: String, to title: String) async throws { throw none }
  public func health(_ s: String) async throws -> WireHealth { throw none }
  public func status(_ s: String) async throws -> WireStatus { throw none }
  public func models() async throws -> [WireModel] { [] }
  public func teams() async throws -> [WireTeamRow] { [] }
  public func team(_ id: String) async throws -> WireTeam { throw none }
  public func rooms() async throws -> [WireRoom] { [] }
  public func room(_ id: String) async throws -> WireRoom { throw none }
  public func newRoom(team: String, members: [String], name: String) async throws -> WireRoom { throw none }
  public func post(_ text: String, room: String) async throws { throw none }
  public func tasks() async throws -> [WireTask] { [] }
  public func newTask(team: String, bot: String, title: String, detail: String, run: Bool) async throws -> WireTask { throw none }
  public func runTask(_ id: String) async throws { throw none }
  public func looks(_ folders: [String]) async throws -> [String: WireLook] { [:] }
  public func icon(_ address: String) async throws -> Data { throw none }
  public func peeks(_ sessions: [String]) -> Bool { false }
  public func plugins(_ q: PluginAsk) async -> Data? { nil }
}

/// all bodies at one moment, and what the store wants to know of them
struct Herd: Sendable {
  var all: [String: Body] = [:]
  /// what the oracles are called, by their id
  var names: [String: String] = [:]
  /// herdr sessions that belong together under different names
  var kin: [Reading.Also] = []

  var souls: [Soul] { Soul.all(Array(all.values), names: names) }
  // (the size is left out: a transcript is read from its end here, however long it is)
  var sessions: [WireSession] { all.values.map { b in WireSession(sessionId: b.id, summary: b.title, cwd: b.cwd, lastModified: b.changed, fileSize: min(b.size, 1_000_000)) } }
  private var panes: [Body] { all.values.filter { !$0.pane.isEmpty } }
  func states(since: [String: Double] = [:]) -> [WireSessionState] {
    panes.map { WireSessionState(session: $0.id, state: $0.state, title: $0.title, bot: names[$0.soul] ?? OracleStore.title(($0.soul as NSString).lastPathComponent), cwd: $0.cwd, pane: $0.pane, hsession: $0.place, since: since[$0.id]) }
  }
  var agents: [WireAgent] { panes.map { WireAgent(sessionId: $0.id, pane: $0.pane, hsession: $0.place, status: $0.status, title: $0.title, cwd: $0.cwd) } }
  /// (words for one that we let sleep go the same way: they wake it)
  func writer(_ s: String) -> WireWriter? { all[s].flatMap { $0.pane.isEmpty && $0.slept == nil ? nil : WireWriter(by: "herdr", pane: $0.pane, hsession: $0.place) } }
  func session(of b: Body) -> [Body] {
    let kin = kin.filter { $0.session == b.hsession }
    return panes.filter { x in x.hsession == b.hsession || kin.contains { $0.target == x.account.target && $0.far == x.hsession && x.cwd.contains($0.folder) } }
  }
  /// what a listener has to hear when `old` became this
  func news(since old: Herd) -> [WireEvent] {
    var out: [WireEvent] = []
    if old.all.mapValues(\.key) != all.mapValues(\.key) { out.append(WireEvent(type: "agents.changed")) }
    let grown = all.values.filter { $0.changed > 0 && ($0.changed != old.all[$0.id]?.changed || $0.size != old.all[$0.id]?.size) }.map(\.id)
    if !grown.isEmpty { out.append(WireEvent(type: "sessions.changed", ids: grown)) }
    return out
  }
}
private extension Body { var key: String { "\(status) \(place) \(pane) \(title) \(cwd)" } }
