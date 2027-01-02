import Foundation
import Observation

/// what a person set: which accounts and purrbots there are. ~/.config/oc-next/places.json, on this computer only
public struct Places: Codable, Equatable, Sendable {
  /// "kim@attic.example": accounts beside this one and the saved computers of herdr
  public var accounts: [String] = []
  /// "https://white.example.ts.net:4748": where a purrbot answers. It wakes sleeping bodies and brings the requests of turns without a pane
  public var purrbots: [String] = []
  /// left out, although herdr knows them
  public var hidden: [String] = []
  /// use the computers that herdr has saved
  public var asksHerdr = true
  public init() {}
  public init(from d: Decoder) throws {
    let c = try d.container(keyedBy: CodingKeys.self)
    accounts = (try? c.decode([String].self, forKey: .accounts)) ?? []
    purrbots = (try? c.decode([String].self, forKey: .purrbots)) ?? []
    hidden = (try? c.decode([String].self, forKey: .hidden)) ?? []
    asksHerdr = (try? c.decode(Bool.self, forKey: .asksHerdr)) ?? true
  }
}

/// what the views read: every body Reach knows, and how each account answered
@MainActor @Observable public final class ReachBoard {
  public internal(set) var souls: [Soul] = []
  /// (whoever shows them hears also when one has been silent for longer: that comes with the clock, and nothing in them changes with it)
  public internal(set) var accounts: [AccountState] { get { _ = silence; return told } set { if told != newValue { told = newValue } } }
  private var told: [AccountState] = []
  /// Every computer there is stands in `accounts`. (This one answers at once and is shown at once, before anybody has asked who else there is: until then all that are known have answered, and that is not everybody)
  var knowsAll = false
  /// somebody has not answered yet for the first time
  public var isAsking: Bool { !knowsAll || told.isEmpty || told.contains { $0.answer == .asking } }
  private var silence: [String: Int] = [:]
  /// by an oracle's id: the look the person gave it in Oracle Chat, on whichever of the computers
  public internal(set) var faces: [String: Face] = [:]
  /// by an oracle's id: what it is after, and how far it is
  public internal(set) var missions: [String: Mission] = [:]
  /// those that were through before it, the oldest first
  public internal(set) var oldMissions: [String: [Mission]] = [:]
  /// on a device: another number when what plugins show may be another one (DoorNews.plugins). nil: that Mac's app knows none
  public internal(set) var plugins: Int?
  /// when everybody had been asked the last time
  public internal(set) var looked: Date?
  /// By a body's id: how large its transcript is, and when it changed last. In `souls` both may be older. Not observed: whoever shows it is drawn anew by its chat
  @ObservationIgnored public private(set) var sizes: [String: (size: Double, changed: Double)] = [:]
  public nonisolated init() {}
  /// with ten at work a transcript has grown at every look, and nobody sees that in a list: the views hear only of what they show
  func take(_ now: [Soul]) {
    sizes = Dictionary(now.flatMap(\.bodies).map { ($0.id, ($0.size, $0.changed)) }, uniquingKeysWith: { a, _ in a })
    if souls.map(\.seen) != now.map(\.seen) { souls = now }
  }
  /// Since when a computer is silent stands in words beside it: told anew every quarter of a minute, and once a minute after the first
  func hearsSilence() {
    let now = Dictionary(told.compactMap { a in a.quiet.map { (a.id, Int($0 < 60 ? $0 / 15 : 4 + $0 / 60)) } }, uniquingKeysWith: { a, _ in a })
    if silence != now { silence = now }
  }
  public func body(_ chat: ChatID?) -> Body? { chat.flatMap { c in souls.lazy.flatMap(\.bodies).first { $0.chat == c } } }
  public func soul(of chat: ChatID?) -> Soul? {
    guard let chat else { return nil }
    let all = souls
    // (asked for everybody on a page, and that many times with every bit of news. The same list compares by its storage alone)
    if whose.of != all { whose = (all, Dictionary(all.enumerated().flatMap { i, s in s.bodies.map { ($0.chat, i) } }, uniquingKeysWith: { a, _ in a })) }
    return whose.at[chat].map { all[$0] }
  }
  @ObservationIgnored private var whose: (of: [Soul], at: [ChatID: Int]) = ([], [:])
  /// Which chat hears what the person does on a canvas: the one that put the row, or else the place of that oracle that said something last. nil: nobody is there
  public func hears(_ r: SlateRow, said: (Body) -> Double) -> Body? {
    // (a computer that is silent takes no words)
    let mute = Set(accounts.filter { $0.silent != nil || $0.answer != .ok }.map(\.account)), all = souls.filter { Slate.folder(of: $0.id) == r.of }.flatMap(\.bodies).filter { !$0.pane.isEmpty && !mute.contains($0.account) }
    return all.first { $0.session == r.chat } ?? all.max { (said($0), $0.id) < (said($1), $1.id) }
  }
}

/// Every place at once, behind the same protocol as one purrbot: the store, the chats, the cards and the search do not know the difference.
/// A body in a herdr pane is read from its transcript and written to through herdr, here or behind ssh. One that sleeps, and a turn without a
/// pane, go through the purrbot of that computer.
public final class Reach: Reaching, @unchecked Sendable {
  public let board = ReachBoard()
  let shell: Shell
  /// GitHub's own command, for what stands in an issue (IssueText.swift). Set once, before anybody asks
  public nonisolated(unsafe) var gh: (@Sendable (_ words: [String]) async throws -> Data)?
  private let file: URL?
  /// nothing but the panes counts (Oracle Desk): no purrbot is asked, and which computers there are is read anew from time to time,
  /// because another app changes it
  private let panesOnly: Bool
  /// who sleeps (Sleeping.swift), and who is being woken just now
  let book: NapBook
  /// its notes by what they mean (HomeMind.swift)
  let minds: HomeMinds
  /// where those who sit in a room that was made here have come from (Gather.swift)
  let homes: Booklet<Home>
  /// who turns sound into words on this Mac, if anybody does (Hearing.swift). Read each time: it is asked for seldom, and somebody may have written it just now
  private let voiceFile: URL?
  var voice: VoicePlace? { voiceFile.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(VoicePlace.self, from: $0) } }
  var rising: [String: Task<Woken, Error>] = [:]
  /// how many messages wait for one to wake, and what is written into its field after them
  var words: [String: Int] = [:], due: [String: String] = [:]
  private let connect: @Sendable (URL) -> PurrAPI
  /// what the other app of this account hears of the other computers (Overheard.swift). nil: each look is its own
  private let beside: Overheard?

  let lock = NSLock()
  private var _places: Places
  private var _every: Double
  private var found: [Account] = []
  /// those on the list that are this very account by another address: nobody asks them (Own.swift)
  private var mySelf: Set<Account> = []
  /// the list of machines at the side of herdr, in the order of the person
  private var listed: [Reading.Listed] = []
  private var seen: [Account: [Body]] = [:]
  private var answers: [Account: AccountState] = [:]
  /// asked for once: it stays what it is
  private var kinds: [Account: AccountState.Kind?] = [:]
  private var herd = Herd()
  private var helpers: [URL: Helper] = [:]
  private var ears: [UUID: AsyncThrowingStream<WireEvent, Error>.Continuation] = [:]
  private var loop: Task<Void, Never>?
  private var looking: Set<Account> = []
  /// in which folder each transcript was; looked for anew once a minute, because a session can go on in another one
  private var folders: [Account: [String: String]] = [:], forgotten = 0
  /// when each account answered last, how often it has not since then, and when it is asked again
  private var heard: [Account: Double] = [:], misses: [Account: Int] = [:], again: [Account: Date] = [:]
  /// what is known of it is not older than this. A look of the other app that began before that changes nothing any more
  private var asOf: [Account: Date] = [:]
  /// so long, in ms, what a silent account told last is kept
  /// (a check does not wait that long)
  nonisolated(unsafe) static var patience = 600_000.0
  /// more of a transcript's end than usual, when somebody asked for older messages; what the last reading had; and the person's last
  /// words there, which stay known when the oracle works on for hours and they are no longer in the part that is read
  private var wants: [String: Int] = [:], had: [String: Int] = [:], lastWords: [String: WireMessage?] = [:]
  /// where a transcript stood at the last `glance`
  private var glanced: [String: String] = [:]
  static let usual = 4_000_000

  /// a purrbot, and what it said last
  private struct Helper { var api: PurrAPI; var sessions: [WireSession] = []; var live: Set<String> = []; var asks: [WireApproval] = []; var host = "" }

  /// notes: the folder of the apps, where those who sleep are written down. nil: beside `file`
  public init(shell: Shell, file: URL?, notes: URL? = nil, places: Places? = nil, every: Double = 4, panesOnly: Bool = false, looks: Overheard? = nil, connect: @escaping @Sendable (URL) -> PurrAPI = { HTTPPurr(base: $0) }) {
    self.shell = shell
    self.file = file
    let own = notes ?? file?.deletingLastPathComponent()
    sent = Self.folder(file == nil)
    room = Self.room(sent, own, isMadeUp: file == nil)
    book = NapBook(notes ?? file?.deletingLastPathComponent(), "sleeping.json")
    minds = HomeMinds(notes ?? file?.deletingLastPathComponent(), embed: shell is DemoShell ? HomeMinds.madeUp : HomeMinds.ollama)
    homes = Booklet(notes ?? file?.deletingLastPathComponent(), "homes.json")
    voiceFile = (notes ?? file?.deletingLastPathComponent())?.appending(path: "voice.json")
    _every = every
    self.panesOnly = panesOnly
    self.connect = connect
    beside = looks
    _places = places ?? Self.saved(file) ?? Places()
    if panesOnly { _places.purrbots = [] }
  }
  private static func saved(_ file: URL?) -> Places? { file.flatMap { try? JSONDecoder().decode(Places.self, from: Data(contentsOf: $0)) } }

  public var places: Places { lock.withLock { _places } }
  /// seconds between two looks. Who asks for more of them gets the first one at once
  /// An app for one oracle says whom it is about. A computer that answered and does not have it is then asked in every fifteenth round alone: it may have moved in there since. nil: everybody counts
  public var only: (@Sendable (_ soul: String) -> Bool)? { get { lock.withLock { _only } } set { lock.withLock { _only = newValue } } }
  private var _only: (@Sendable (String) -> Bool)?
  /// inside the lock
  private func isIdle(_ a: Account) -> Bool { guard let only = _only, answers[a]?.answer == .ok, answers[a]?.silent == nil, let all = seen[a] else { return false }; return !all.contains { only($0.soul) } }
  public var every: Double {
    get { lock.withLock { _every } }
    set { if lock.withLock({ let was = _every; _every = newValue; return newValue < was }) { Task { await lookAround(first: false) } } }
  }
  public func set(_ p: Places) {
    lock.withLock { _places = p }
    if let file, let d = try? JSONEncoder().encode(p) { try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true); try? d.write(to: file, options: .atomic) }
    Task { await lookAround(first: true) }
  }
  func body(_ id: String) -> Body? { lock.withLock { herd.all[id] } }
  /// who is awake there, as that account said it last
  func awake(_ a: Account) -> [Body] { lock.withLock { seen[a] ?? [] } }
  /// when it answered last, in ms
  func heardAt(_ a: Account) -> Double? { lock.withLock { heard[a] } }
  /// its pane is closed: nobody has to look for that first
  func forget(_ b: Body) { lock.withLock { asOf[b.account] = .now; seen[b.account]?.removeAll { $0.session == b.session && $0.pane == b.pane && $0.hsession == b.hsession } } }
  // ── new sessions (Starting.swift) ──
  private var toldFolders: [Account: Set<String>] = [:], opened: [NewPane] = []
  func remember(_ folders: Set<String>, of a: Account) { lock.withLock { toldFolders[a] = folders } }
  func hasTold(_ folder: String, of a: Account) -> Bool { lock.withLock { toldFolders[a]?.contains(folder) == true } }
  func remember(_ p: NewPane) { lock.withLock { opened.append(p) } }
  func holds(_ p: NewPane) -> Bool { lock.withLock { opened.contains(p) } }
  func isMine(_ p: NewPane) throws { guard lock.withLock({ opened.contains(p) }) else { throw PurrError(status: 404, message: "it is not there any more") } }
  /// whoever is in that pane
  func body(in pane: String, _ session: String, of a: Account) -> Body? { lock.withLock { herd.all.values.first { $0.account == a && $0.hsession == session && $0.pane == pane } } }

  // ── looking ──
  func accounts() -> [Account] {
    lock.withLock {
      var out = [Account("")]
      for a in _places.accounts.map(Account.init) + (_places.asksHerdr ? found : []) where a.isSafe && !mySelf.contains(a) && !out.contains(a) && !_places.hidden.contains(a.target) { out.append(a) }
      return out
    }
  }
  private func knowsOwn() async {
    let (own, other) = await Own.among(lock.withLock { _places.accounts.map(Account.init) + found })
    lock.withLock { mySelf = mySelf.subtracting(other).union(own) }
  }
  private func lookAround(first: Bool) async {
    if first {
      lock.withLock { folders = [:]; forgotten += 1 }
      if panesOnly, var p = Self.saved(file) { p.purrbots = []; lock.withLock { _places = p } }
      if let d = try? await shell.run(Scripts.machines, in: Account(""), wait: 10) { let m = Reading.machines(d), k = Reading.also(d), l = Reading.listed(d); lock.withLock { (found, herd.kin, listed) = (m, k, l) } }
      await knowsOwn()
    }
    let now = accounts()
    lock.withLock {
      for a in seen.keys where !now.contains(a) { seen[a] = nil }
      for a in answers.keys where !now.contains(a) { answers[a] = nil }
      for a in now where answers[a] == nil { answers[a] = AccountState(account: a, user: a.target.split(separator: "@").first.map(String.init) ?? "", host: a.address.split(separator: "@").last?.split(separator: ".").first.map(String.init) ?? "", answer: .asking, bodies: 0) }
    }
    beside?.wants()
    await withTaskGroup(of: Void.self) { g in
      // (one that struggles is not helped by being asked again at once)
      for a in now where lock.withLock({ (again[a] ?? .distantPast) <= .now && (first || !isIdle(a)) }) { g.addTask { await self.look(a, isRound: true) } }
      for u in places.purrbots.compactMap({ URL(string: $0) }) where ["http", "https"].contains(u.scheme) && u.host != nil { g.addTask { await self.ask(u) } }
    }
    // (now, and not when they were put on the list: those who answer at once may be there before a page has seen that they were asked)
    Task { @MainActor in if !board.knowsAll { board.knowsAll = true } }
    await lookAtOwn()
    Task { @MainActor in board.looked = .now }
  }
  // ── names and pictures ──
  private var faceFolder: URL? { file?.deletingLastPathComponent().appending(path: "faces") }
  /// The names and pictures the person gave their oracles in Oracle Chat, on any of the computers; the same oracle looks the same everywhere.
  /// They change seldom: kept here, and asked for once an hour
  private func lookAtFaces() async {
    let kept = faceFolder?.appending(path: "looks.json")
    if let kept, let l = try? JSONDecoder().decode([Reading.Look].self, from: Data(contentsOf: kept)) { show(l) }
    let all = accounts(), shell = shell
    var by: [Account: [Reading.Look]] = [:]
    await withTaskGroup(of: (Account, [Reading.Look]).self) { g in
      for a in all { g.addTask { (a, Reading.looks((try? await shell.run(Scripts.looks, in: a, wait: 12)) ?? Data())) } }
      for await (a, l) in g { by[a] = l }
    }
    // the account that has a picture speaks for an oracle, else the first one that knows it
    var best: [String: (Account, Reading.Look)] = [:]
    for a in all { for l in by[a] ?? [] { guard let cwd = l.cwd else { continue }; let k = Soul.key(cwd); if best[k] == nil || (best[k]!.1.file == nil && l.file != nil) { best[k] = (a, l) } } }
    guard !best.isEmpty else { return }
    if let faceFolder {
      try? FileManager.default.createDirectory(at: faceFolder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
      for (a, l) in best.values { if let f = l.file, let to = picture(l), !FileManager.default.fileExists(atPath: to.path), let d = try? await shell.run(Scripts.picture(f), in: a, wait: 30), let img = Data(base64Encoded: d, options: .ignoreUnknownCharacters).flatMap(Files.small) { try? img.write(to: to, options: .atomic) } }
    }
    let now = best.values.map(\.1).sorted { ($0.cwd ?? "") < ($1.cwd ?? "") }
    show(now)
    if let kept, let d = try? JSONEncoder().encode(now) { try? d.write(to: kept, options: .atomic) }
  }
  private func picture(_ l: Reading.Look) -> URL? { l.file == nil ? nil : faceFolder?.appending(path: "\(l.id.filter { $0.isLetter || $0.isNumber || "_-".contains($0) })-\((l.tag ?? "").filter { $0.isNumber || $0 == "-" }).png") }
  /// A picture in ~/.config/oc-next/avatars, called like the oracle's repository: "solis-oracle.png". It comes before any other look. The person puts one there on this
  /// computer, and an oracle in the account it lives in: whoever did it last is right. An account speaks only for the oracles that are in it. Each round looks whether
  /// anything has changed. "solis-oracle.name" beside it is what it calls itself, and goes the same way. A copy with its size and time in its name is shown, so that a device sees that it is another one
  private func lookAtOwn() async {
    let homes = lock.withLock { Dictionary(grouping: seen.values.flatMap { $0 }, by: \.soul).mapValues { Set($0.map(\.account)) } }
    await lookAtMissions(homes)
    guard let faceFolder else { return }
    let here = faceFolder.deletingLastPathComponent().appending(path: "avatars"), keys: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey]
    let mine = ((try? FileManager.default.contentsOfDirectory(at: here, includingPropertiesForKeys: Array(keys))) ?? []).compactMap { u -> Reading.Own? in
      guard ["png", "jpg", "jpeg", "webp"].contains(u.pathExtension.lowercased()), let v = try? u.resourceValues(forKeys: keys), let size = v.fileSize, size > 0, size < 20_000_000, let at = v.contentModificationDate else { return nil }
      return Reading.Own(file: u.lastPathComponent, size: size, at: at.timeIntervalSince1970)
    }
    let said = ((try? FileManager.default.contentsOfDirectory(at: here, includingPropertiesForKeys: Array(keys))) ?? []).compactMap { u -> Reading.Own? in
      guard u.pathExtension == "name", let v = try? u.resourceValues(forKeys: keys), let size = v.fileSize, size < 1000, let at = v.contentModificationDate, let n = (try? String(contentsOf: u, encoding: .utf8))?.split(separator: "\n").first.flatMap({ Reading.called(String($0)) }) else { return nil }
      return Reading.Own(file: u.lastPathComponent, size: 0, at: at.timeIntervalSince1970, called: n)
    }
    let theirs = lock.withLock { theirs }
    var now: [String: URL] = [:], calls: [String: String] = [:]
    for (soul, places) in homes {
      let name = (soul as NSString).lastPathComponent.lowercased()
      calls[soul] = (said + places.filter { !$0.isHere }.flatMap { theirs[$0] ?? [] }.filter { $0.called != nil }).filter { $0.name == name }.max { $0.at < $1.at }?.called
      let all = mine.filter { $0.name == name }.map { (p: $0, a: Account?.none) } + places.filter { !$0.isHere }.flatMap { a in (theirs[a] ?? []).filter { $0.name == name && $0.called == nil && !$0.isMission }.map { (p: $0, a: Account?.some(a)) } }
      // (one that cannot be read is passed over: the one before it is still a picture)
      for (p, a) in all.sorted(by: { $0.p.at > $1.p.at }) {
        let copy = "own-\(name.filter { $0.isASCII && ($0.isLetter || $0.isNumber || "_-".contains($0)) })-\(p.size)-\(Int(p.at)).png", to = faceFolder.appending(path: copy)
        if !FileManager.default.fileExists(atPath: to.path) {
          guard !lock.withLock({ unread.contains(copy) }) else { continue }
          var d: Data?
          if let a { d = (try? await shell.run(Scripts.ownPicture(p.file), in: a, wait: 30)).flatMap { Data(base64Encoded: $0, options: .ignoreUnknownCharacters) } } else { d = try? Data(contentsOf: here.appending(path: p.file)) }
          try? FileManager.default.createDirectory(at: faceFolder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
          guard let d, let small = Files.small(d), (try? small.write(to: to, options: .atomic)) != nil else {
            // nothing came: asked again in the next round. No picture: never again
            if d?.isEmpty == false { lock.withLock { _ = unread.insert(copy) } }
            continue
          }
        }
        now[soul] = to
        break
      }
    }
    guard lock.withLock({ let was = (own, calls: ownNames); (own, ownNames) = (now, calls); return was.0 != now || was.calls != calls }) else { return }
    show(lock.withLock { looks })
  }
  /// What the oracles wrote down of their missions, each in the account it lives in; the newest counts. One is read again only when its size or its time is another one
  private func lookAtMissions(_ homes: [String: Set<Account>]) async {
    // (without a folder of the apps there are only those of other accounts)
    let here = file?.deletingLastPathComponent().appending(path: "missions"), keys: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey]
    let mine = (here.flatMap { try? FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: Array(keys)) } ?? []).compactMap { u -> Reading.Own? in
      guard u.pathExtension == "json", let v = try? u.resourceValues(forKeys: keys), let size = v.fileSize, size > 0, size <= Mission.largest, let at = v.contentModificationDate else { return nil }
      return Reading.Own(file: u.lastPathComponent, size: size, at: at.timeIntervalSince1970)
    }
    let (theirs, kept) = lock.withLock { (theirs, missions) }
    var now: [String: Mission] = [:], known: [String: Mission?] = [:], marks = lock.withLock { stampMarks }, pages = lock.withLock { missionPages }, changed = false, turned = false
    let pageFile = file?.deletingLastPathComponent().appending(path: "mission-pages.json")
    let stampFile = file?.deletingLastPathComponent().appending(path: "mission-stamps.json")
    for (soul, places) in homes {
      let name = (soul as NSString).lastPathComponent.lowercased()
      let all = mine.filter { $0.name == name }.map { (p: $0, a: Account?.none) } + places.filter { !$0.isHere }.flatMap { a in (theirs[a] ?? []).filter { $0.name == name && $0.isMission }.map { (p: $0, a: Account?.some(a)) } }
      for (p, a) in all.sorted(by: { $0.p.at > $1.p.at }) {
        let key = "\(a?.target ?? "") \(p.file) \(p.size) \(p.at)"
        if kept[key] == nil {
          let d = if let a { try? await shell.run(Scripts.mission(p.file), in: a, wait: 20) } else { here.flatMap { try? Data(contentsOf: $0.appending(path: p.file)) } }
          // (nothing came: asked again in the next round)
          guard let d, !d.isEmpty else { continue }
          known[key] = .some(Mission.read(d, at: p.at * 1000))
        } else { known[key] = kept[key]! }
        if let m = known[key] ?? nil {
          if marks == nil { marks = stampFile.flatMap { try? JSONDecoder().decode([String: [String: Mission.Mark]].self, from: Data(contentsOf: $0)) } ?? [:] }
          var log = marks?[soul] ?? [:]
          let was = log
          let stamped = m.seen(&log)
          now[soul] = stamped
          if pages == nil { pages = pageFile.flatMap { try? JSONDecoder().decode([String: Mission.Pages].self, from: Data(contentsOf: $0)) } ?? [:] }
          var p = pages?[soul] ?? Mission.Pages(now: stamped)
          p.turn(to: stamped)
          if pages?[soul] != p { pages?[soul] = p; turned = true }
          if log != was { marks?[soul] = log; changed = true }
          break
        }
      }
    }
    if changed, let f = stampFile, let d = try? JSONEncoder().encode(marks) { try? d.write(to: f, options: .atomic) }
    lock.withLock { (missions, stampMarks, missionPages) = (known, marks, pages) }
    if turned, let f = pageFile, let d = try? JSONEncoder().encode(pages) { try? d.write(to: f, options: .atomic) }
    let old = (pages ?? [:]).filter { now[$0.key] != nil }.compactMapValues { $0.old.isEmpty ? nil : $0.old }
    await MainActor.run { [now] in if board.missions != now { board.missions = now }; if board.oldMissions != old { board.oldMissions = old } }
  }
  /// the missions of each oracle, this one and those before it; nil: not read yet
  private var missionPages: [String: Mission.Pages]?
  /// when this app saw which step begin and end, by oracle (Mission.seen); nil: not read yet
  private var stampMarks: [String: [String: Mission.Mark]]?
  /// by account, file, size and time; nil in it: there was nothing in that one to show
  private var missions: [String: Mission?] = [:]
  /// the pictures each account told of, and copies that turned out to be none
  private var theirs: [Account: [Reading.Own]] = [:], unread: Set<String> = []
  private var own: [String: URL] = [:], ownNames: [String: String] = [:], looks: [Reading.Look] = []
  private func show(_ all: [Reading.Look]) {
    let (own, called) = lock.withLock { looks = all; return (own, ownNames) }
    var faces: [String: Face] = [:], names: [String: String] = [:]
    for l in all {
      guard let cwd = l.cwd else { continue }
      let k = Soul.key(cwd), url = picture(l).flatMap { FileManager.default.fileExists(atPath: $0.path) ? $0 : nil }
      if let n = l.name, !n.isEmpty { names[k] = OracleStore.short(n) }
      if l.color != nil || url != nil { faces[k] = Face(emoji: l.emoji ?? "", color: l.color ?? OracleStore.colour(k), image: url) }
    }
    for (k, u) in own { faces[k] = Face(emoji: faces[k]?.emoji ?? "", color: faces[k]?.color ?? OracleStore.colour(k), image: u) }
    // what an oracle calls itself comes before what it was called, word for word: "Kettle Oracle" is not Kettle
    for (k, n) in called { names[k] = n }
    lock.withLock { herd.names = names }
    publish()
    Task { @MainActor [faces] in if board.faces != faces { board.faces = faces } }
  }

  /// as `hostname -s` says it, in the letters that Reading.look gives it
  private static var hostname: String {
    var b = [CChar](repeating: 0, count: 256)
    guard gethostname(&b, b.count - 1) == 0, let n = String(cString: b).split(separator: ".").first else { return "mac" }
    return n.lowercased()
  }
  /// one that does not answer holds up nobody: the others are shown as soon as they are there
  /// isRound: nobody has done anything there, it is only time again. Then what the other app heard a moment ago is as good
  func look(_ a: Account, isRound: Bool = false) async {
    guard lock.withLock({ looking.insert(a).inserted }) else { return }
    defer { _ = lock.withLock { looking.remove(a) } }
    do {
      let (known, forgot) = lock.withLock { (folders[a] ?? [:], forgotten) }, isAnew = known.isEmpty
      let other = isRound ? beside?.hears(a) : nil
      // (it is not newer than what is known here: that one is fresh enough, and the next one is on its way)
      if let other, lock.withLock({ asOf[a].map { other.began <= $0 && $0 <= .now } ?? false }) { return }
      var news = other, read = other.flatMap { Reading.look($0.said, a) }
      // (once more when somebody was let sleep while it was on its way: it still saw that one awake)
      for n in 0..<(read == nil ? 2 : 0) {
        let began = Date.now, d = try await shell.run(Scripts.look(known), in: a, wait: 15)
        news = Overheard.Heard(began: began, ended: .now, said: d)
        read = Reading.look(d, a)
        guard n == 0, lock.withLock({ asOf[a].map { began < $0 && $0 <= .now } ?? false }) else { break }
      }
      guard let r = read, let news else { throw PurrError(status: 0, message: "no answer") }
      beside?.tells(a, news)
      lock.withLock {
        // (a clock that was put back would keep everything else out until it has caught up)
        asOf[a] = asOf[a].map { $0 <= .now ? max($0, news.began) : news.began } ?? news.began
        // (the folders were forgotten while this look was on its way: what it says of them is what it was told. And a session that went into another folder may write there)
        let was = Dictionary((seen[a] ?? []).map { ($0.session, $0.cwd) }, uniquingKeysWith: { x, _ in x }), stays = Set(r.bodies.filter { was[$0.session] == $0.cwd }.map(\.session))
        (seen[a], theirs[a], folders[a]) = (r.bodies, r.pictures, isAnew || forgot == forgotten ? r.folders.filter { stays.contains($0.key) } : [:])
        (heard[a], misses[a], again[a]) = (news.ended.timeIntervalSince1970 * 1000, 0, nil)
        answers[a] = AccountState(account: a, user: r.user, host: r.host, answer: .ok, bodies: r.bodies.count, sessions: r.sessions, kind: kinds[a] ?? nil)
      }
      meets(a, r.bodies)
      if lock.withLock({ kinds[a] == nil }) {
        lock.withLock { kinds[a] = .some(nil) }
        Task {
          guard let d = try? await shell.run(Scripts.kind, in: a, wait: 15) else {
            // (asked again, but not with every look: where the first one got stuck the next ones do, too)
            try? await Task.sleep(for: .seconds(600))
            return lock.withLock { kinds[a] = nil }
          }
          lock.withLock { kinds[a] = .some(Reading.kind(d)); answers[a]?.kind = Reading.kind(d) }
          publish()
        }
      }
    } catch {
      if lock.withLock({ carrying[a] ?? 0 }) > 0 { return }
      lock.withLock {
        misses[a, default: 0] += 1
        again[a] = .now + min(30, _every * pow(2, Double(misses[a]! - 1)))
        // A computer that was there a moment ago may only be busy: what it told stays, and since when it is silent stands beside it. After that its bodies
        // go: nobody knows what they do now, and a message would not reach them
        if let last = heard[a], Date.now.timeIntervalSince1970 * 1000 - last < Self.patience { answers[a]?.silent = last } else {
          seen[a] = nil; answers[a]?.answer = .failed(error.localizedDescription); answers[a]?.bodies = 0; answers[a]?.silent = nil
          // (this one is called something also when it could not say it, without herdr: a computer without a name stands nowhere)
          if a.isHere, answers[a]?.host.isEmpty == true { answers[a]?.host = Self.hostname }
        }
      }
    }
    publish()
  }
  private func ask(_ u: URL) async {
    let api = lock.withLock { () -> PurrAPI in if helpers[u] == nil { helpers[u] = Helper(api: connect(u), host: u.host?.split(separator: ".").first.map(String.init) ?? "") }; return helpers[u]!.api }
    async let s = api.sessions()
    async let l = api.agents()
    async let w = api.approvals()
    let got = try? await (s, l, w)
    lock.withLock {
      helpers[u]?.sessions = got?.0 ?? []
      helpers[u]?.live = Set(got?.1.compactMap(\.sessionId) ?? [])
      helpers[u]?.asks = got?.2 ?? []
    }
    publish()
  }

  /// the newest talk of a soul on a computer where none of its bodies is awake, of the last two weeks
  private static func asleep(_ h: Helper, _ u: URL, _ awake: [Body]) -> [Body] {
    let up = Set(awake.filter { $0.host == h.host }.map(\.soul)), known = Set(awake.map(\.session)), since = (Date.now.timeIntervalSince1970 - 14 * 86400) * 1000
    var newest: [String: WireSession] = [:]
    for s in h.sessions where s.lastModified > since && !known.contains(s.sessionId) && !h.live.contains(s.sessionId) && !s.isErrand && Scripts.isSession(s.sessionId) {
      guard let cwd = s.cwd, cwd.contains("/github.com/"), !up.contains(Soul.key(cwd)) else { continue }
      if (newest[Soul.key(cwd)]?.lastModified ?? 0) < s.lastModified { newest[Soul.key(cwd)] = s }
    }
    return newest.values.map { s in
      var b = Body(id: s.sessionId, session: s.sessionId, account: Account(u.absoluteString), user: "purrbot", host: h.host, hsession: "", pane: "", title: s.title, agent: AgentKind.claude.id, status: "asleep", cwd: s.cwd ?? "")
      (b.size, b.changed) = (s.fileSize ?? 0, s.lastModified)
      return b
    }
  }

  func publish() {
    let there = Set(accounts()), naps = book.naps.values.filter { $0.isGoing != true && there.contains($0.account) }
    var ended: [String] = []
    let (old, now, asks, states) = lock.withLock { () -> (Herd, Herd, [WireApproval], [AccountState]) in
      let old = herd
      var bodies = Reading.apart(seen.values.flatMap { $0 })
      // (one that comes up is there already for herdr: until its prompt is ready it is still being woken)
      for i in bodies.indices where rising[bodies[i].session] != nil { bodies[i].status = "waking" }
      let up = Set(bodies.map { "\($0.account.target) \($0.session)" })
      bodies += naps.filter { !up.contains("\($0.account.target) \($0.session)") }.map { n in var b = n.body; if rising[n.session] != nil { b.status = "waking" }; return b }
      for (u, h) in helpers { bodies += Self.asleep(h, u, bodies) }
      herd.all = Dictionary(bodies.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
      // (who stopped just now may have stopped with a question: herdr takes some of those for a rest)
      for b in herd.all.values where Self.rests(b) && old.all[b.id].map({ $0.status == "working" }) == true { ended.append(b.id) }
      shown = shown.filter { rising[$0] != nil || herd.all[$0].map(Self.rests) == true }
      for s in shown.union(asking.keys) { if let b = herd.all[s], Self.isStill(b) { herd.all[s]!.status = "blocked" } }
      return (old, herd, helpers.values.flatMap(\.asks), answers.values.map { var a = $0; a.lines = Reading.lines(listed, of: a.account, own: mySelf); return a }.sorted { ($0.account.isHere ? 0 : 1, $0.host, $0.user) < ($1.account.isHere ? 0 : 1, $1.host, $1.user) })
    }
    let souls = now.souls
    Task { @MainActor in
      board.take(souls)
      board.accounts = states
      board.hearsSilence()
    }
    let ids = asks.map(\.id).sorted()
    let news = now.news(since: old) + (lock.withLock({ let was = lastAsks; lastAsks = ids; return was != ids }) ? [WireEvent(type: "approvals.changed")] : [])
    for c in lock.withLock({ Array(ears.values) }) { news.forEach { c.yield($0) } }
    for s in ended { Task { try? await Task.sleep(for: .seconds(1.5)); await self.seesQuestion(s) } }
  }
  private var lastAsks: [String] = []

  public func events() -> AsyncThrowingStream<WireEvent, Error> {
    AsyncThrowingStream { c in
      let id = UUID()
      let run = Task {
        // this computer answers at once; the others are shown as they come
        if let d = try? await shell.run(Scripts.machines, in: Account(""), wait: 10) { let m = Reading.machines(d), k = Reading.also(d), l = Reading.listed(d); lock.withLock { (found, herd.kin, listed) = (m, k, l) } }
        await look(Account(""))
        await knowsOwn()
        c.yield(WireEvent(type: "hello"))
        lock.withLock { ears[id] = c }
        Task { while !Task.isCancelled { await self.lookAtFaces(); try? await Task.sleep(for: .seconds(3600)) } }
        var n = 0
        while !Task.isCancelled {
          // the slow ones do not keep the quick ones waiting: `look` lets nobody be asked twice at once
          Task { await self.lookAround(first: n % 15 == 14) }
          n += 1
          try? await Task.sleep(for: .seconds(every))
        }
      }
      c.onTermination = { [weak self] _ in run.cancel(); _ = self?.lock.withLock { self?.ears.removeValue(forKey: id) } }
    }
  }

  // ── what the store asks ──
  public func sessions() async throws -> [WireSession] { lock.withLock { herd }.sessions }
  public func states() async throws -> [WireSessionState] { lock.withLock { herd }.states() }
  public func agents() async throws -> [WireAgent] { lock.withLock { herd }.agents }
  public func transcript(_ s: String, etag: String?) async throws -> (messages: [WireMessage], etag: String?)? {
    let (bytes, same) = lock.withLock { () -> (Int, Bool) in let k = herd.all[s]?.session ?? s, n = wants[k] ?? Self.usual; return (n, (had[k] ?? n) == n) }
    guard let r = try await read(s, etag: same ? etag : nil, bytes: bytes) else { return nil }
    if let b = body(s) { lock.withLock { had[b.session] = bytes } }
    return r
  }
  /// (It looks at the same place as `read`, but keeps nothing of it and looks for nobody's last words: 200 kB, and one line when nothing has changed)
  public func glance(_ s: String) async -> Glance? {
    guard let b = body(s), !b.pane.isEmpty else { return nil }
    let had = lock.withLock { glanced[b.session] }
    guard let d = try? await shell.run(Scripts.transcript(b.talk, had: had, bytes: 200_000), in: b.account, wait: 8), let got = try? Reading.transcript(d, had: had) else { return nil }
    lock.withLock { glanced[b.session] = got.etag }
    return Glance(Transcript.messages(got.messages))
  }
  /// so many bytes of its end. nil: the same as at `etag`
  func read(_ s: String, etag: String?, bytes: Int) async throws -> (messages: [WireMessage], etag: String?)? {
    guard let b = body(s) else { throw PurrError(status: 404, message: "it is not there any more") }
    // (one that we let sleep is read as before: its transcript lies where it lay)
    if b.pane.isEmpty, b.slept == nil {
      // purrbot reads a whole transcript at once, and stops for everybody while it does
      guard b.size < 60_000_000 else { throw PurrError(status: 413, message: "too long to read while it sleeps") }
      return try await helper(b).transcript(b.session, etag: etag)
    }
    let chat = s, s = b.session, back = lock.withLock { lastWords[s] == nil }
    let key = "\(b.account.target) \(s) \(bytes)", known = back ? nil : lock.withLock { ends.first { $0.key == key } }
    let d = try await shell.run(Scripts.transcript(b.talk, had: known?.etag ?? etag, bytes: bytes, back: back, more: known != nil), in: b.account, wait: 40), got = try Reading.transcript(d, had: known?.etag ?? etag)
    let r: End
    if let got, let tag = got.etag {
      let new = got.more ? known : nil
      r = End(key: key, etag: tag, messages: (new?.messages ?? []) + got.messages, cut: new?.cut ?? got.cut, old: new?.old ?? got.old, size: got.messages.reduce(new?.size ?? 0) { $0 + $1.weight }, grew: new == nil ? 0 : new!.grew + d.count)
      keep(r)
    } else if let known, known.etag != etag { r = known } else { return nil }
    hears(chat, Reading.asks(r.messages), r.etag)
    // (somebody wrote, and there is no answer: it may have asked back)
    if let last = r.messages.last, Reading.isPerson(last), Self.rests(b) { Task { await seesQuestion(chat) } }
    let mine = r.messages.last(where: Reading.isPerson)
    let old = lock.withLock { () -> WireMessage? in
      if let mine { lastWords[s] = .some(mine) } else if back { lastWords[s] = .some(r.old) }
      return mine == nil ? lastWords[s] ?? nil : nil
    }
    func note(_ text: String) -> WireMessage { WireMessage(role: "note", uuid: "\(text)-\(bytes)", blocks: [WireBlock(type: "text", text: text)]) }
    /// a picture is told by where it stands: in which chat, too
    func named(_ m: WireMessage) -> WireMessage {
      guard m.blocks.contains(where: { $0.src?.hasPrefix("shot:") == true || $0.images != nil }) else { return m }
      func full(_ s: String?) -> String? { s.map { $0.hasPrefix("shot:") ? "shot:\(chat)/\($0.dropFirst(5))" : $0 } }
      var m = m
      for i in m.blocks.indices {
        m.blocks[i].src = full(m.blocks[i].src)
        m.blocks[i].images = m.blocks[i].images?.map { WireImage(src: full($0.src), note: $0.note) }
      }
      return m
    }
    return (((r.cut ? old.map { [$0, note("gap")] } ?? [note("cut")] : []) + r.messages).map(named), r.etag)
  }
  /// What was read of the transcripts that are written on just now. An agent at work adds a few thousand bytes, and its chat is read again each time: only
  /// those are read, sent here and understood, and not the four million before them
  private struct End { var key: String, etag: String, messages: [WireMessage], cut: Bool, old: WireMessage?, size: Int, grew: Int }
  private var ends: [End] = []
  private func keep(_ e: End) {
    lock.withLock {
      ends.removeAll { $0.key == e.key }
      // (one that has grown much is read anew: it would only become longer and longer)
      if e.grew < 2_000_000 { ends.append(e) }
      // (four million bytes of a file are one or two in here)
      while ends.count > 40 || ends.reduce(0, { $0 + $1.size }) > 40_000_000 { ends.removeFirst() }
    }
  }
  /// Chats whose transcript ends with an open question; when that was read, and in which state of it. herdr calls a pane "done" while boxes stand
  /// there to be ticked: it knows only questions with one answer
  private var asking: [String: (since: Date, tag: String)] = [:]
  /// the transcript ends with a question, but none stands on the screen: the agent was stopped, or another pane has it
  private var vain: [String: String] = [:]
  /// Chats with a question on the screen that neither herdr nor the transcript tells of: Claude Code 2.1.358 writes several questions at once into its transcript only when they are
  /// answered, and where the session has a name herdr calls it idle (Nat, 2 Jan 2027: the chat said "ready", and no word could be sent)
  private var shown: Set<String> = []
  /// (Codex asks about its hooks before anything else, and then herdr does not know what it does)
  private static func isStill(_ b: Body) -> Bool { ["done", "idle"].contains(b.status) || b.kind.holds && b.status == "unknown" }
  private static func rests(_ b: Body) -> Bool { isStill(b) && b.can(.hides) && !b.pane.isEmpty }
  /// one that was woken, and asks something before it takes words
  func asksFirst(_ s: String) { _ = lock.withLock { shown.insert(s) } }
  /// looks at the terminal of one that rests, once
  private func seesQuestion(_ s: String) async {
    guard let b = lock.withLock({ herd.all[s] }), Self.rests(b), let now = try? await screen(s), Reading.showsQuestion(now, b.kind.field) else { return }
    if lock.withLock({ shown.insert(s).inserted }) { publish() }
  }
  private func hears(_ s: String, _ asks: Bool, _ tag: String) {
    let changed = lock.withLock { () -> Bool in
      let was = asking[s] != nil
      if !asks { (asking[s], vain[s]) = (nil, nil) } else if vain[s] != tag { asking[s] = (asking[s]?.since ?? .now, tag) }
      return was != (asking[s] != nil)
    }
    if changed { publish() }
  }
  @discardableResult public func readsMore(_ s: String) -> Bool {
    guard let b = body(s), let n = Self.more(than: lock.withLock { wants[b.session] }, of: b) else { return false }
    lock.withLock { wants[b.session] = n }
    return true
  }
  static func more(than now: Int?, of b: Body) -> Int? { let n = now ?? usual; return !(b.pane.isEmpty && b.slept == nil) && Double(n) < b.size && n < 200_000_000 ? n * 4 : nil }
  public func writer(_ s: String) async throws -> WireWriter? { lock.withLock { herd }.writer(s) }
  public func screen(_ s: String) async throws -> String { String(decoding: try await shell.run(Scripts.screen(pane(s)), in: pane(s).account, wait: 10), as: UTF8.self) }
  public func type(_ text: String, into s: String) async throws { try await type(text, files: [], into: s) }
  public func type(_ text: String, files: [String], into s: String) async throws { try await type(text, files: files, into: s, wakes: true, now: true) }
  public func tell(_ text: String, into s: String, wakes: Bool, now: Bool) async throws { try await type(text, files: [], into: s, wakes: wakes, now: now) }
  private func type(_ text: String, files: [String], into s: String, wakes: Bool, now: Bool) async throws {
    // a word to one that sleeps wakes it: it goes in when its prompt is there, and before what stood in its field
    if book.naps[s]?.isGoing == nil && book.naps[s] != nil || lock.withLock({ rising[s] != nil }) {
      guard wakes else { throw PurrError(status: 409, message: "it sleeps") }
      lock.withLock { words[s, default: 0] += 1 }
      defer { lock.withLock { words[s]! -= 1 } }
      switch try await rouse(s).opened {
      case .ready, .signedOut: break
      case .trust: throw PurrError(status: 422, message: PurrError.trust)
      case .asks: throw PurrError(status: 409, message: PurrError.asks)
      }
      return try await types(text, files: files, into: s)
    }
    try await types(text, files: files, into: s, onlyFree: !now)
  }
  private func types(_ text: String, files: [String], into s: String, onlyFree: Bool = false) async throws {
    try await goes(text, files, s, onlyFree)
    // (what stood in the field of one that was woken comes after the words that woke it)
    if let d = lock.withLock({ (words[s] ?? 0) < 2 ? due.removeValue(forKey: s) : nil }), let b = try? pane(s) { await writes(d, b) }
  }
  private func goes(_ text: String, _ files: [String], _ s: String, _ onlyFree: Bool) async throws {
    let b = try pane(s)
    var paths: [String] = []
    // (status 0: the message counts as not sent, and goes out again when the person says so. In the line it would try for ever)
    for f in files { do { paths.append(try await place(try await known(f), in: b.account)) } catch let e as PurrError { throw e.status == 503 || e.status == 504 ? .noConnection : PurrError(status: 0, message: e.message) } }
    // (another agent than Claude Code knows nothing of paths on lines of their own)
    let pictures = b.can(.pictures) && paths.contains(where: SentFile.isPicture)
    func go(_ tries: Int = 0) async throws {
      do { _ = try await shell.run(Scripts.prompt(b, SentFile.words(text, paths, pictures: pictures), pictures: pictures, onlyFree: onlyFree), in: b.account, wait: pictures ? 50 : 25) } catch let e as PurrError where e.message.contains("agent_not_ready") && tries < 40 || e.message == PurrError.noField && tries < 6 {
        // (it has just come up: nothing went in)
        try await Task.sleep(for: .milliseconds(500)); try await go(tries + 1)
      }
    }
    do { try await go() } catch let e as PurrError {
      if e.message.contains("agent_blocked") { throw PurrError(status: 409, message: PurrError.asks) }
      // the words may stand in the terminal's field: a second try would put them there twice
      if e.message.contains(PurrError.noPicture) { throw PurrError(status: 0, message: PurrError.noPicture) }
      // (no field: perhaps because it asks something, and then that is to be shown)
      if e.message == PurrError.noField { await seesQuestion(s); if body(s)?.status == "blocked" { throw PurrError(status: 409, message: PurrError.asks) } }
      // (nothing went in. The line keeps the message, and tries it again)
      if PurrError.passing.contains(e.message) { throw PurrError(status: 409, message: e.message) }
      // the line broke while it was sent: it may be there all the same. Status 0 is "nobody knows", and it is not sent again by itself
      if e.status == 503 || e.status == 504 { throw PurrError.noConnection }
      throw e
    }
    Task { await look(b.account) }
  }

  // ── files ──
  /// What was sent from here, or came from an iPad: one copy of each, under its name. (With made-up computers nothing of it stays)
  let sent: URL
  private let room: SentRoom
  private static func folder(_ isMadeUp: Bool) -> URL {
    #if os(macOS)
    if let own = ProcessInfo.processInfo.environment["OC_NEXT_SENT"], !own.isEmpty { return URL(fileURLWithPath: own) }
    let to = isMadeUp ? FileManager.default.temporaryDirectory.appending(path: "sent-\(UUID().uuidString.prefix(8))") : FileManager.default.homeDirectoryForCurrentUser.appending(path: ".cache/oc-next/sent")
    #else
    let to = FileManager.default.temporaryDirectory.appending(path: "sent")
    #endif
    try? FileManager.default.createDirectory(at: to, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    return to
  }
  /// Only an app that lives in the folder that counts clears away what lies in the one that counts: one for a check knows nothing of the messages that wait there
  private static func room(_ sent: URL, _ notes: URL?, isMadeUp: Bool) -> SentRoom {
    #if os(macOS)
    let isOurs = isMadeUp || ProcessInfo.processInfo.environment["OC_NEXT_SENT"]?.isEmpty == false || notes.map { RealFolder.same($0.path, RealFolder.path) } == true
    #else
    let isOurs = true
    #endif
    return SentRoom(folder: sent, notes: isOurs ? notes : nil)
  }
  public func sentPictures() async throws -> SentShelf { let r = room; return await Task.detached { r.shelf() }.value }
  public func keepsSent(_ most: Int) async throws -> SentShelf { let r = room; return try await Task.detached { try r.keeps(most) }.value }
  public func clearsSent(_ names: [String]) async throws -> SentShelf { let r = room; return await Task.detached { r.clears(names) }.value }
  /// kept here under a name of its own, until a message takes it along, and after that until the person clears it away (SentShelf)
  func keep(_ d: Data, _ name: String, isLarge: Bool = false) throws -> String {
    guard isLarge || d.count <= SentFile.most else { throw PurrError.tooLarge }
    let (d, name) = SentFile.ready(d, name), mine = SentFile.name(name)
    try d.write(to: sent.appending(path: mine), options: .atomic)
    try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: sent.appending(path: mine).path)
    return mine
  }
  public func upload(_ file: URL, name: String, mediaType: String) async throws -> WireUpload {
    let size = try SentFile.size(file)
    if size > SentFile.most { let kept = try await Task.detached { [self] in try copies(file, name, size) }.value; return WireUpload(path: kept, mediaType: Transcript.mediaType(kept)) }
    let kept = try await Task.detached { [self] in guard let d = try? Data(contentsOf: file) else { throw PurrError.unreadable }; return try keep(d, name) }.value
    return WireUpload(path: kept, mediaType: Transcript.mediaType(kept))
  }
  /// a file that is kept here, by its name
  func sent(_ name: String) -> URL? { let u = sent.appending(path: name); return SentFile.isName(name) && FileManager.default.fileExists(atPath: u.path) ? u : nil }
  /// The name of a file that a message has. One that is sent again may be known only by its path in some account, or as a picture in a transcript
  private func known(_ f: String) async throws -> String {
    if f.hasPrefix("shot:") { return try keep(try await picture(f), "picture." + (f as NSString).pathExtension) }
    return (f as NSString).lastPathComponent
  }
  /// where a file lies in an account. It goes there once, however many chats there get it, also at the same moment
  private var placed: [String: Task<String, Error>] = [:]
  private var carrying: [Account: Int] = [:]
  /// A large one is on its way to the computer of this chat as soon as it is here: by the time the words are written it may be there
  func carries(_ name: String, for s: String) { if let b = body(s), !b.account.isHere, (try? SentFile.size(sent.appending(path: name))) ?? 0 > SentFile.most { Task { _ = try? await place(name, in: b.account) } } }
  private func place(_ name: String, in a: Account) async throws -> String {
    let mine = sent.appending(path: name)
    guard SentFile.isName(name), FileManager.default.fileExists(atPath: mine.path) else { throw PurrError(status: 404, message: PurrError.unreadable.message) }
    room.used(name)
    if a.isHere { return mine.path }
    let key = "\(a.target)/\(name)", way = lock.withLock { () -> Task<String, Error> in
      if let t = placed[key] { return t }
      let t = Task { [self] in
        // (a large one may fill the line for longer than a look at that computer waits: its chats stay in the list meanwhile)
        lock.withLock { carrying[a, default: 0] += 1 }
        defer { lock.withLock { carrying[a, default: 1] -= 1 } }
        // (read from the disk as it goes, however large it is. A megabyte a second at least)
        let d = try Data(contentsOf: mine, options: .mappedIfSafe), out = try await shell.run(Scripts.put(name, d.count), in: a, wait: 120 + Double(d.count) / 1_000_000, feed: d)
        let path = String(decoding: out, as: UTF8.self).split(separator: "\n").last.map(String.init) ?? ""
        guard path.hasPrefix("/"), path.hasSuffix(name) else { throw PurrError(status: 502, message: PurrError.notWhole) }
        return path
      }
      placed[key] = t
      return t
    }
    do { return try await way.value } catch { lock.withLock { if placed[key] == way { placed[key] = nil } }; throw error }
  }
  /// "shot:<chat>/<from>-<length>.png": a picture that stands in a transcript, one that was sent from anywhere, or that the oracle looked at.
  /// "disk:<chat>|<path>": one that lies on that chat's computer, and that the chat itself names
  public func picture(_ path: String) async throws -> Data {
    if let (id, file) = SentFile.onDisk(path) {
      guard let b = body(id), Scripts.isSession(b.session) else { throw PurrError(status: 404, message: "no picture") }
      do { if let p = Data(base64Encoded: try await shell.run(Scripts.disk(b.talk, file), in: b.account, wait: 60)) { return p } } catch let e as PurrError where e.status != 4 { throw e } catch {}
      throw PurrError(status: 404, message: "no picture")
    }
    if let (name, small) = SentRoom.asked(path) { let r = room; return try await Task.detached { try r.picture(name, small: small) }.value }
    guard path.hasPrefix("shot:"), let i = path.lastIndex(of: "/") else { throw PurrError(status: 404, message: "no picture") }
    let at = path[path.index(after: i)...].prefix { $0 != "." }.split(separator: "-").compactMap { Int($0) }
    guard let b = body(String(path[path.index(path.startIndex, offsetBy: 5)..<i])), Scripts.isSession(b.session), at.count == 2, at[0] > 8, (1...40_000_000).contains(at[1]) else { throw PurrError(status: 404, message: "no picture") }
    do { if let p = Data(base64Encoded: try await shell.run(Scripts.shot(b.session, at[0], at[1]), in: b.account, wait: 60)) { return p } } catch let e as PurrError where e.status != 4 { throw e } catch {}
    throw PurrError(status: 404, message: "no picture")
  }

  public func menu(_ s: String) async throws -> WireMenu? {
    guard let b = body(s), b.status == "blocked" else { return nil }
    let m = Reading.menu(try await screen(s), b.kind.field)?.wire
    if m == nil, lock.withLock({ shown.remove(s) != nil }) { publish() }
    // (a moment is given: the transcript is written before the question is drawn)
    if m == nil, lock.withLock({ () -> Bool in
      guard let a = asking[s], a.since.timeIntervalSinceNow < -5 else { return false }
      (asking[s], vain[s]) = (nil, a.tag)
      return true
    }) { await look(b.account) }
    return m
  }
  // Every key is seen on the screen before the next one, and each is pressed only while the pane shows the question that was answered, as it was seen there (Scripts.alone): nobody
  // says what they did not choose. (A question that counts down does not hear a Return that comes 100 ms after an arrow, either)
  private func press(_ b: Body, _ keys: [String], at m: Reading.Menu) async throws { if !keys.isEmpty { try await goes(Scripts.keys(b, keys, at: m), b, wait: 10) } }
  private func goes(_ script: String, _ b: Body, wait: Double) async throws {
    do { _ = try await shell.run(script, in: b.account, wait: wait) } catch let e as PurrError where e.message == PurrError.another.message { throw PurrError.another }
  }
  /// the menu as it stands, once it is as it should be
  private func seen(_ s: String, _ was: Reading.Menu, _ fits: (Reading.Menu) -> Bool) async throws -> Reading.Menu {
    for i in 0..<12 {
      if i > 0 { try await Task.sleep(for: .milliseconds(120)) }
      // (it may be drawn anew just now)
      guard let now = try await Reading.menu(screen(s), pane(s).kind.field) else { continue }
      guard now.wire.asks(was.wire), now.sends == was.sends else { throw PurrError.another }
      if fits(now) { return now }
    }
    throw PurrError.another
  }
  /// omp: a question that somebody left with an Esc gets the keys back
  private func held(_ s: String, _ b: Body, _ m: Reading.Menu) async throws -> Reading.Menu {
    guard m.isLeft else { return m }
    try await press(b, ["Up"], at: m)
    return try await seen(s, m) { !$0.isLeft }
  }
  /// the cursor onto line n; the line that sends is one after the last choice
  private func go(_ s: String, _ b: Body, _ m: Reading.Menu, to n: Int) async throws -> Reading.Menu {
    guard m.cursor != n else { return m }
    try await press(b, Reading.way(m.cursor, n), at: m)
    let now = try await seen(s, m) { $0.cursor == n }
    try await Task.sleep(for: .milliseconds(200))
    return now
  }
  /// The question as it stands there now. q: the one that is answered, and no other. Whoever answers has looked a moment ago, an iPad through the network: meanwhile somebody else may have answered it,
  /// and their first choice would go to a question that they have never seen
  private func asked(_ s: String, _ q: WireMenu?) async throws -> Reading.Menu {
    guard let m = try await Reading.menu(screen(s), pane(s).kind.field) else { throw PurrError(status: 409, message: "it does not ask any more") }
    guard q == nil || m.wire.asks(q) else { throw PurrError.another }
    return m
  }
  public func choose(_ s: String, option: Int?, text: String?, cancel: Bool) async throws { try await choose(s, option: option, text: text, cancel: cancel, of: nil) }
  public func choose(_ s: String, several: [Int], text: String?) async throws { try await choose(s, several: several, text: text, of: nil) }
  public func choose(_ s: String, option: Int?, several: [Int]?, text: String?, cancel: Bool, of q: WireMenu) async throws {
    if let several, !cancel { try await choose(s, several: several, text: text, of: q) } else { try await choose(s, option: option, text: text, cancel: cancel, of: q) }
  }
  private func choose(_ s: String, option: Int?, text: String?, cancel: Bool, of q: WireMenu?) async throws {
    let b = try pane(s); var m = try await asked(s, q)
    // (an Esc that comes too late would stop its work)
    if cancel {
      try await press(b, ["esc"], at: m)
      // omp: the first one takes the keys away from a question, and the next one ends it
      if b.kind.field == .corner, !m.isLeft, m.wire.options.last?.text == true, let left = try? await seen(s, m, \.isLeft) { try await press(b, ["esc"], at: left) }
    } else {
      m = try await held(s, b, m)
      guard let n = option, let o = m.wire.options.first(where: { $0.n == n }) else { throw PurrError(status: 409, message: "it does not ask any more") }
      // of several this one alone
      if m.sends { return try await choose(s, several: [n], text: text, of: m.wire) }
      // (in a field that is open the arrows belong to the words in it)
      guard m.notes == nil || m.cursor == n else { throw PurrError.another }
      var at = try await go(s, b, m, to: n)
      if o.text == true, let words = text.map(Self.line), !words.isEmpty {
        if at.hasNotes, at.notes == nil { try await press(b, ["Tab"], at: at); at = try await seen(s, m) { $0.notes != nil } }
        // (what somebody has begun to write there is not ours to send)
        guard (at.notes ?? "").isEmpty, b.kind.field != .corner || at.wire.options.last?.label == Reading.own else { throw PurrError.another }
        try await goes(Scripts.words(b, words, at: at), b, wait: 20)
      } else {
        // (omp goes on without an answer there, or calls it a mistake)
        guard o.text != true || b.kind.field != .corner else { throw PurrError(status: 409, message: "that one needs words") }
        try await press(b, ["Enter"], at: at)
      }
      if b.kind.field == .corner { try await sends(s, b) }
    }
    Task { await look(b.account) }
  }
  /// omp asks several questions in one box. With the last answer the cursor stands on the line that sends them all, and nothing is left to be asked
  private func sends(_ s: String, _ b: Body) async throws {
    for _ in 0..<8 {
      try await Task.sleep(for: .milliseconds(120))
      let now = try await screen(s)
      if Reading.isAnswered(now) { return try await press(b, ["Enter"], at: Reading.Menu(wire: WireMenu(question: nil, options: [], left: nil), cursor: 0, marks: ["❯ Submit"])) }
      if Reading.menu(now, b.kind.field) == nil { return }
    }
  }
  /// the boxes as they are wanted, words of one's own into theirs, and then the line that sends all of it
  private func choose(_ s: String, several: [Int], text: String?, of q: WireMenu?) async throws {
    let b = try pane(s), wanted = Set(several), words = Self.line(text ?? ""), m = try await held(s, b, asked(s, q))
    guard m.sends, let last = m.wire.options.last else { throw PurrError(status: 409, message: "it does not ask any more") }
    let own = last.text == true ? last.n : 0
    func right(_ m: Reading.Menu) -> Bool { m.wire.options.allSatisfy { $0.n == own || $0.on == wanted.contains($0.n) } }
    // (that box is ticked for as long as words are in it)
    func isOwn(_ m: Reading.Menu) -> Bool { own > 0 && m.wire.options.last?.on == true }
    var at = m
    let (keys, end) = Reading.ticks(m, wanted)
    if !keys.isEmpty { try await press(b, keys, at: m); at = try await seen(s, m) { $0.cursor == end && right($0) } }
    let writes = wanted.contains(own) && !words.isEmpty
    if writes || (isOwn(at) && !wanted.contains(own)) {
      at = try await go(s, b, at, to: own)
      // what somebody had typed there before goes first
      if isOwn(at) { try await press(b, Reading.wipe(at.wire.options.last?.label ?? ""), at: at); at = try await seen(s, m) { !isOwn($0) } }
      if writes {
        try await goes(Scripts.type(b, words, at: at), b, wait: 20)
        // (in a small terminal they can push the question off it: out with them again)
        do { at = try await seen(s, m, isOwn) } catch { _ = try? await shell.run(Scripts.keys(b, Reading.wipe(words)), in: b.account, wait: 10); throw error }
      }
    }
    // omp takes a Return at any choice for the end of it, and where nothing is ticked it ticks that one: so it is pressed at one that is wanted
    guard let end = b.kind.field == .corner ? (isOwn(at) ? own : wanted.subtracting([own]).min()) : last.n + 1 else { throw PurrError(status: 409, message: "nothing is ticked") }
    at = try await go(s, b, at, to: end)
    guard right(at), isOwn(at) == wanted.contains(own) else { throw PurrError.another }
    try await press(b, ["Enter"], at: at)
    if b.kind.field == .corner { try await sends(s, b) }
    Task { await look(b.account) }
  }
  /// a line break would send the words before they are all there
  private static func line(_ s: String) -> String { s.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: " ") }
  public func approvals() async throws -> [WireApproval] { lock.withLock { helpers.values.flatMap(\.asks) } }
  public func approve(_ id: String, allow: Bool, always: Bool, reason: String?) async throws {
    guard let h = lock.withLock({ helpers.first { $0.value.asks.contains { $0.id == id } } }) else { throw PurrError.late }
    try await h.value.api.approve(id, allow: allow, always: always, reason: reason)
    lock.withLock { helpers[h.key]?.asks.removeAll { $0.id == id } }
  }

  func pane(_ s: String) throws -> Body {
    guard let b = body(s) else { throw PurrError(status: 404, message: "it is not there any more") }
    guard !b.pane.isEmpty, Scripts.isWord(b.pane), Scripts.isWord(b.hsession), Scripts.isSession(b.session) else { throw PurrError(status: 409, message: "it sleeps") }
    return b
  }
  /// the purrbot that can wake it, or put it to sleep
  func helper(_ b: Body) throws -> PurrAPI {
    let h = lock.withLock { helpers.first { b.pane.isEmpty ? $0.key.absoluteString == b.account.target : $0.value.live.contains(b.session) }?.value.api }
    guard let h else { throw PurrError(status: 501, message: "needs a purrbot there") }
    return h
  }
  public func session(of b: Body) -> [Body] { lock.withLock { herd }.session(of: b) }
  public func canRest(_ s: String) -> Bool { body(s).map(rests) ?? false }
  /// Claude Code in a pane, one that sleeps, or one that a purrbot there knows how to wake
  private func rests(_ b: Body) -> Bool { b.slept != nil || (!b.pane.isEmpty && b.can(.sleeps)) || (try? helper(b)) != nil }
  public func wake(_ s: String) async throws {
    switch try await rouse(s).opened {
    case .ready, .signedOut: break
    case .trust: throw PurrError(status: 422, message: PurrError.trust)
    case .asks: throw PurrError(status: 409, message: PurrError.notReady)
    }
  }
  public func sleep(_ s: String) async throws { try await sleep(s, anyway: false) }
  public func turn(_ r: TurnRequest) -> AsyncThrowingStream<WireTurnEvent, Error> {
    guard let s = r.sessionId, let b = body(s), let h = try? helper(b) else { return AsyncThrowingStream { $0.finish(throwing: PurrError(status: 501, message: "needs a purrbot there")) } }
    guard r.attachments?.isEmpty != false else { return AsyncThrowingStream { $0.finish(throwing: PurrError(status: 0, message: PurrError.sleeps)) } }
    var r = r
    r.sessionId = b.session
    return h.turn(r)
  }
  public func stop(turn: String, session: String?) async throws {
    guard let s = session, let b = body(s) else { throw PurrError.late }
    try await helper(b).stop(turn: turn, session: b.session)
  }
  public func interrupt(_ s: String) async throws { let b = try pane(s); _ = try await shell.run(Scripts.keys(b, ["esc"]), in: b.account, wait: 10); await look(b.account) }

  // ── what a device beside this Mac is told (Door) ──
  func told() -> (herd: Herd, rest: Set<String>, asks: [WireApproval]) {
    let (h, asks) = lock.withLock { (herd, helpers.values.flatMap(\.asks)) }
    return (h, Set(h.all.values.filter(rests).map(\.id)), asks)
  }
}
