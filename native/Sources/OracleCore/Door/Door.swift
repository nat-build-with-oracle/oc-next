#if os(macOS)
import Foundation
import Network
import Observation

/// The way in for an iPad or an iPhone. It has no ssh, so it asks the Oracle One of a Mac, which is at every place already.
///
/// Only what the app itself does can be asked for: the list, the end of a transcript, a terminal's screen, words for a chat, a choice in a menu, what a plugin shows and a press there, what lies on a canvas, a chat for a friend.
/// No command and no file. It listens on this computer alone (127.0.0.1); Tailscale puts https before it, for the person's own network; and
/// every request has to carry a seal made with the key, which a device gets by scanning a code on this Mac (DoorSeal).
@MainActor @Observable public final class Door {
  public enum State: Equatable, Sendable { case closed, opening, open, failed(String) }
  public private(set) var state = State.closed
  /// devices that listen right now
  public private(set) var guests = 0
  public private(set) var key = ""
  /// where it listens on this computer, and the port of https before it. Two numbers: once Tailscale holds one, macOS gives it to nobody else,
  /// also not on 127.0.0.1
  public nonisolated let port: UInt16, outside: UInt16
  /// how the person has the app here
  @ObservationIgnored public var hello: () -> DoorHello = { DoorHello(app: "one", machine: "") }

  /// what plugins show, for a device: Oracle One gives both. The number is another one when there may be something else to see
  @ObservationIgnored public var plugins: (@MainActor @Sendable (PluginAsk) async -> Data)?
  @ObservationIgnored public var pluginNumber: () -> Int? = { nil }
  /// Who opens a chat to a friend here (Share/ShareKeeper.swift). A device has no ssh, so it says what the person wants, and this Mac does it. nil: nobody, and a device hears nothing of such a thing
  @ObservationIgnored public var sharing: () -> (any Sharing)? = { nil }

  @ObservationIgnored private let store: OracleStore
  @ObservationIgnored private let reach: Reach
  @ObservationIgnored private let file: URL
  @ObservationIgnored private var server: LocalServer?
  @ObservationIgnored private var again: Task<Void, Never>?
  @ObservationIgnored private var awake: NSObjectProtocol?
  private struct Kept: Codable { var key: String; var isOn: Bool }

  public init(store: OracleStore, reach: Reach, port: UInt16 = 4750, outside: UInt16 = 4749) {
    (self.store, self.reach, self.port, self.outside) = (store, reach, port, outside)
    file = store.files.folder.appending(path: "door.json")
    if let k = try? JSONDecoder().decode(Kept.self, from: Data(contentsOf: file)) { key = k.key; if k.isOn { open() } }
  }
  public var isOn: Bool { state != .closed }
  public func open() {
    if key.isEmpty { key = Self.fresh() }
    keep(true)
    state = .opening
    listen()
  }
  public func close() { keep(false); shut(); state = .closed }
  /// Every device has to be connected anew. A chat that one of them has opened to somebody closes with it: whoever has lost an iPad does not know what was begun on it since
  public func forgetAll() {
    key = Self.fresh(); if isOn { shut(); open() } else { keep(false) }
    if let s = sharing() { for n in s.shares where n.stand != .over { Task { try? await s.does(ShareDeed(.stops, n.id)) } } }
  }

  private func shut() { again?.cancel(); server?.stop(); server = nil }
  private static func fresh() -> String { Data((0..<32).map { _ in UInt8.random(in: 0...255) }).base64EncodedString().filter { $0.isLetter || $0.isNumber } }
  private func keep(_ on: Bool) {
    guard let d = try? JSONEncoder().encode(Kept(key: key, isOn: on)) else { return }
    // for this account only, from its first moment on
    if !FileManager.default.fileExists(atPath: file.path) { FileManager.default.createFile(atPath: file.path, contents: nil, attributes: [.posixPermissions: 0o600]) }
    try? d.write(to: file)
    try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
  }
  private func listen() {
    again?.cancel()
    // another word at every start: what was sealed for the last one opens nothing now
    let key = key, word = Self.fresh()
    server = try? LocalServer(port: port, state: { [weak self] s in Task { @MainActor in self?.became(s) } }, may: { Self.may($0, key, word) }, refused: .json(Trouble(error: PurrError.unpaired), 401)) { [weak self] ask in
      ask.path == "/one/door" ? .json(DoorWord(word: word, proof: DoorSeal.proof(key, word: word, nonce: ask.query["n"] ?? ""))) : await self?.reply(to: ask) ?? .json(Trouble(error: "closed"), 503)
    }
    if server == nil { late("port \(port)") }
  }
  private func became(_ s: NWListener.State) {
    guard isOn else { return }
    switch s {
    case .ready: state = .open
    // another copy of the app has it, or the one before has just let go of it
    case .failed(let e), .waiting(let e): late(e.localizedDescription)
    default: break
    }
  }
  private func late(_ why: String) {
    shut()
    state = .failed(why)
    again = Task { try? await Task.sleep(for: .seconds(3)); if !Task.isCancelled, isOn { listen() } }
  }

  // ── answers ──
  private struct Trouble: Codable { var error: String; var was: Int? }
  private struct Fine: Codable { var ok = true }
  private struct Text: Codable { var text: String }
  /// asked while only the head of a request is there. A page in a browser has no business here, whatever it knows
  private nonisolated static func may(_ a: LocalServer.Ask, _ key: String, _ word: String) -> Bool {
    guard a.headers["origin"] == nil else { return false }
    if a.method == "GET", a.path == "/one/door" { return true }
    let said = (a.headers["authorization"] ?? "").split(separator: " ").map(String.init)
    guard said.count == 3, said[0] == "Door", said[1] == word else { return false }
    return DoorSeal.same(said[2], DoorSeal.seal(key, word: word, method: a.method, path: a.target, body: a.headers["x-door-body"] ?? ""))
  }
  private nonisolated func reply(to a: LocalServer.Ask) async -> LocalServer.Reply {
    // the seal is over the sum of the body: now that the body is there, is it that one?
    guard DoorSeal.sum(a.body) == a.headers["x-door-body"] else { return .json(Trouble(error: "not understood"), 400) }
    let id = a.query["id"] ?? ""
    func said<T: Decodable>() throws -> T { do { return try JSONDecoder().decode(T.self, from: a.body) } catch { throw PurrError(status: 400, message: "not understood") } }
    do {
      switch "\(a.method) \(a.path)" {
      case "GET /one/hello": return .json(await hello())
      case "POST /one/live": return .lines(await live(try said()))
      case "GET /one/talk": await isRead(id); return .json(try await talk(id, had: a.query["had"], after: a.query["after"], bytes: min(200_000_000, max(100_000, a.query["bytes"].flatMap { Int($0) } ?? Reach.usual))))
      case "GET /one/screen": return .json(Text(text: try await reach.screen(id)))
      case "GET /one/menu": return .json(WireAskAnswer(ask: try await reach.menu(id)))
      case "GET /one/face": guard let d = await picture(id) else { throw PurrError(status: 404, message: "no picture") }; return .data(200, d, "image/png")
      case "POST /one/file": let name = try reach.keep(a.body, a.query["name"] ?? "file"); return .json(WireUpload(path: name, mediaType: Transcript.mediaType(name)))
      case "GET /one/sent": return .json(try await reach.sentPictures())
      case "POST /one/sent": let k: DoorKeeps = try said(); return .json(try await reach.keepsSent(k.most))
      case "POST /one/sent/clear": let i: DoorIDs = try said(); return .json(try await reach.clearsSent(i.ids))
      case "GET /one/sent/picture": return .data(200, try await reach.picture("sent:\(a.query["small"] != nil ? "small/" : "")\(a.query["name"] ?? "")"), "application/octet-stream")
      // (a large one in pieces: BigFile.swift)
      case "GET /one/piece": return .json(DoorPiece(at: reach.had(a.query["key"] ?? "")))
      case "POST /one/piece":
        let p = try reach.takes(a.body, at: a.query["at"].flatMap { Int($0) } ?? -1, of: a.query["of"].flatMap { Int($0) } ?? 0, key: a.query["key"] ?? "", name: a.query["name"] ?? "file")
        if let n = p.path, !id.isEmpty { reach.carries(n, for: id) }
        return .json(p)
      // (a very large one gets smaller here: the line to a device may be a phone's)
      case "GET /one/shot": return .data(200, SentFile.ready(try await reach.picture("shot:\(id)/\(a.query["at"] ?? "").png"), "a.png").0, "application/octet-stream")
      case "GET /one/disk": return .data(200, SentFile.ready(try await reach.picture("disk:\(id)|\(a.query["path"] ?? "")"), "a.png").0, "application/octet-stream")
      case "POST /one/say": let w: DoorWords = try said(); try await reach.type(w.text ?? "", files: w.files ?? [], into: w.id)
      case "POST /one/choose":
        let c: DoorChoice = try said()
        // an answer may take many seconds to get here, and the terminal asks for something else by then
        guard c.menu.asks(try await reach.menu(c.id)) else { throw PurrError(status: 409, message: "it does not ask any more") }
        try await reach.choose(c.id, option: c.option, several: c.several, text: c.text, cancel: c.cancel, of: c.menu)
      case "GET /one/canvas": return .json(await canvas(a.query["of"] ?? ""))
      case "GET /one/canvas/picture": return .data(200, try await shot(a.query["sum"] ?? "", large: a.query["large"] != nil), "application/octet-stream")
      case "POST /one/canvas/put": return .json(try await put(try said()))
      case "GET /one/skills": return .json(try await reach.skills(of: Account(a.query["account"] ?? "")))
      case "GET /one/folders": return .json(try await reach.folders(of: Account(a.query["account"] ?? "")))
      case "GET /one/ways": return .json(try await reach.ways(of: Account(a.query["account"] ?? "")))
      case "POST /one/open": let o: DoorOpen = try said(); return .json(try await reach.open(Folder(path: o.folder, used: 0), in: o.session, of: Account(o.account), with: AgentKind.way(o.way).id))
      case "POST /one/settle": return .json(try await reach.settle(try said()))
      case "POST /one/trust": try await reach.trust(try said())
      case "POST /one/take": let t: DoorTake = try said(); try await reach.take(t.pane, t.words)
      case "POST /one/discard": try await reach.discard(try said())
      case "POST /one/branch": let w: DoorWords = try said(); return .json(try await reach.branch(off: w.id, called: w.text ?? ""))
      case "GET /one/unsaved": return .json(try await reach.unsaved(in: id))
      case "POST /one/close": let w: DoorWords = try said(); try await reach.close(w.id)
      case "POST /one/allow": let v: DoorVerdict = try said(); try await reach.approve(v.id, allow: v.allow, always: v.always, reason: v.reason)
      case "POST /one/esc": let w: DoorWords = try said(); try await reach.interrupt(w.id)
      case "POST /one/wake": let w: DoorWords = try said(); return .json(try await reach.rouse(w.id))
      case "POST /one/room": let i: DoorIDs = try said(); return .json(try await reach.rouse(room: Array(i.ids.prefix(24))))
      // (it goes to who listens on this Mac, and is not kept)
      case "POST /one/hear": return .json(try await reach.hear(a.body))
      case "POST /one/speak": let w: DoorSpeech = try said(); return .data(200, try await reach.speak(w.text), "audio/mpeg")
      case "POST /one/recall": let r: DoorRecall = try said(); return .json(try await reach.recall(r.id, r.words))
      case "POST /one/home": let w: DoorWords = try said(); return .json(try await reach.home(w.id))
      case "POST /one/home/read": let w: DoorWords = try said(); return .json(try await reach.homeRead(w.id, w.text ?? ""))
      case "POST /one/home/seek": let w: DoorWords = try said(); return .json(try await reach.homeSeek(w.id, w.text ?? ""))
      case "POST /one/home/map": let w: DoorWords = try said(); return .json(try await reach.homeMap(w.id))
      case "POST /one/home/mean": let w: DoorWords = try said(); return .json(try await reach.homeMean(w.id, w.text ?? ""))
      // (only of the repository that is its own)
      case "POST /one/home/work": let w: DoorWords = try said(); return .json(try await reach.homeWork(w.id, w.text ?? ""))
      case "POST /one/think": let m: DoorMind = try said(); return .json(try await reach.think(m.id, model: m.model, effort: m.effort))
      case "POST /one/gather": let g: DoorGather = try said(); try await reach.gather(Array(g.ids.prefix(24)), called: String(g.name.prefix(80)))
      case "POST /one/part": let i: DoorIDs = try said(); try await reach.part(Array(i.ids.prefix(24)))
      case "POST /one/sleep": let w: DoorWords = try said(); try await reach.sleep(w.id, anyway: w.anyway == true)
      case "POST /one/issue":
        // (nothing but what its board shows)
        let w: DoorWords = try said(), b = store.files.issues
        guard b.issues.contains(where: { $0.id == w.id }) || b.closed?.contains(where: { $0.id == w.id }) == true else { throw PurrError(status: 404, message: "no such issue on the board") }
        return .json(try await reach.issueText(w.id))
      case "POST /one/tokens": let w: DoorWords = try said(); return .json(try await reach.tokens(w.id))
      case "POST /one/restart": let w: DoorRestart = try said(); return .json(try await reach.restart(w.id, token: w.token, words: w.words.map { String($0.prefix(2000)) }))
      case "POST /one/stirs": let i: DoorIDs = try said(); return .json(try await reach.stirs(Array(i.ids.prefix(200))))
      case "POST /one/servers": let i: DoorIDs = try said(); return .json(try await reach.servers(Array(i.ids.prefix(200))))
      // (only what this Mac has just named to somebody, and it looks at each of them once more itself)
      case "POST /one/end": let e: DoorServers = try said(); return .json(try await reach.end(e.id, servers: Array(e.servers.prefix(50))))
      case "POST /one/weights": let i: DoorIDs = try said(); return .json(try await reach.weights(Array(i.ids.prefix(200))))
      case "POST /one/turns": let d: DoorDay = try said(); return .json(try await reach.turns(Array(d.ids.prefix(500)), from: d.from, to: d.to))
      case "POST /one/sweep": let w: DoorWords = try said(); return .json([try await reach.sweep(w.id)])
      case "POST /one/stop": let s: DoorStop = try said(); try await reach.stop(turn: s.turn, session: s.id)
      case "POST /one/turn": return .lines(try turn(try said()))
      case "POST /one/peek": let i: DoorIDs = try said(); await store.peek(i.ids.map { "s:" + $0 })
      case "POST /one/done": await take(try said())
      // a chat for a friend. (The link goes back to whoever asked, and nobody writes it down here)
      case "GET /one/share/start": return .json(try await begins(id))
      case "POST /one/share": return .json(try await shares(try said()))
      case "POST /one/share/do": return .json(try await does(try said()))
      // what the system wrote about the app on that device (OracleKit/Diary.swift): a report of numbers and addresses, kept as it is. The name is ours, and only so many of them stay
      case "POST /one/diary":
        guard a.body.count <= 3_000_000, (try? JSONSerialization.jsonObject(with: a.body)) is [String: Any] else { throw PurrError(status: 400, message: "not understood") }
        try await keepsDiary(a.body)
      case "POST /one/plugins":
        guard var q = try? PluginAsk.read(a.body) else { throw PurrError(status: 400, message: "not understood") }
        guard PluginAsk.atDoor.contains(q.do), let plugins = await plugins else { throw PurrError(status: 404, message: "not here") }
        // (whose folder somebody asks from is a word of this Mac)
        q.from = nil
        return .data(200, await plugins(q), "application/json")
      default: throw PurrError(status: 404, message: "not here")
      }
      return .json(Fine())
    } catch let e as PurrError {
      return .json(Trouble(error: e.message, was: e.status), (400...599).contains(e.status) ? e.status : e.status == 0 ? 504 : 422)
    } catch { return .json(Trouble(error: error.localizedDescription), 500) }
  }

  private nonisolated func talk(_ id: String, had: String?, after: String?, bytes: Int) async throws -> DoorTalk {
    guard let r = try await reach.read(id, etag: had, bytes: bytes) else { return DoorTalk(same: true) }
    var all = r.messages, from: String?
    if let after, let i = all.lastIndex(where: { $0.uuid == after }) { all.removeFirst(i + 1); from = after }
    return DoorTalk(etag: r.etag, from: from, messages: all.map(\.lean))
  }
  private nonisolated func turn(_ r: TurnRequest) throws -> AsyncStream<Data> {
    let all = reach.turn(r)
    return AsyncStream { c in
      let run = Task {
        do { for try await e in all { if let d = try? JSONEncoder().encode(e) { c.yield(d) } } } catch {
          var e = WireTurnEvent(type: "error")
          (e.message, e.was) = (error.localizedDescription, (error as? PurrError)?.status)
          if let d = try? JSONEncoder().encode(e) { c.yield(d) }
        }
        c.finish()
      }
      c.onTermination = { _ in run.cancel() }
    }
  }
  private func keepsDiary(_ d: Data) throws {
    let f = store.files.folder.appending(path: "diary"), m = FileManager.default
    try m.createDirectory(at: f, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    try d.write(to: f.appending(path: "\(Int(Date.now.timeIntervalSince1970 * 1000)).json"), options: .atomic)
    for old in ((try? m.contentsOfDirectory(atPath: f.path)) ?? []).filter({ $0.wholeMatch(of: /[0-9]+\.json/) != nil }).sorted().dropLast(200) { try? m.removeItem(at: f.appending(path: old)) }
  }
  private func picture(_ soul: String) async -> Data? {
    guard let u = reach.board.faces[soul]?.image else { return nil }
    return await Task.detached { try? Data(contentsOf: u) }.value
  }
  // ── a chat for a friend ──
  private func sharer() throws -> any Sharing { guard let s = sharing(), s.canShare else { throw PurrError(status: 404, message: "not here") }; return s }
  /// One of this Mac's own, awake, and Claude Code: what a friend is shown is made out of its transcript, and what they say must wake nobody
  private func opens(_ chat: String) throws -> Body {
    guard let b = reach.body(chat), b.can(.shares) else { throw PurrError.noShare }
    guard !b.pane.isEmpty, b.slept == nil else { throw PurrError(status: 409, message: PurrError.sleepsNow) }
    return b
  }
  /// a device does not know what its person is called
  private static var person: String { NSFullUserName().split(separator: " ").first.map(String.init) ?? NSUserName() }
  private func begins(_ chat: String) async throws -> ShareStart {
    let s = try sharer(), b = try opens(chat)
    var at = try await s.start(of: b.id)
    if at.host == nil { at.host = Self.person }
    return at
  }
  /// What a device calls everybody goes into the link and onto the friend's page: short, without what cannot be seen, and with this Mac's own words where nothing is left
  private func shares(_ a: ShareAsk) async throws -> ShareNow {
    let s = try sharer(), b = try opens(a.chat)
    func or(_ said: String, _ own: String) -> String { said.contains { $0.isLetter || $0.isNumber } ? said : own }
    let title = ShareWords.short(or(a.title, reach.board.soul(of: b.chat)?.name ?? "")), letters = ShareWords.short(or(a.letters, String(title.prefix(2))), 3)
    return try await s.share(ShareAsk(chat: b.id, title: title, letters: letters, colour: a.colour.wholeMatch(of: /#[0-9A-Fa-f]{6}/) == nil ? "#5B6472" : a.colour, host: ShareWords.name(or(a.host, Self.person)), friend: ShareWords.name(a.friend), suggests: a.suggests, at: a.at))
  }
  /// Answers with all of them as they are now: a press that has done something is seen at once, and not with the next line
  private func does(_ d: ShareDeed) async throws -> [ShareNow] {
    let s = try sharer()
    guard d.id.utf8.count <= 100, (d.said?.utf8.count ?? 0) <= 100 else { throw PurrError(status: 400, message: "not understood") }
    try await s.does(d)
    return s.shares.map(Self.told)
  }
  /// (once the friend is in, the link opens nothing any more, and goes no further)
  private static func told(_ n: ShareNow) -> ShareNow { var n = n; if n.stand != .waits, n.stand != .knocks { n.link = "" }; return n }

  // ── canvases ──
  /// The heads with their marks, made anew when a row is another one. A device needs nothing of how a row came here
  @ObservationIgnored private var slated: (from: [String: SlateRow], heads: [String: SlateHead]) = ([:], [:])
  private func heads() -> [String: SlateHead] {
    let now = store.files.slates
    if slated.from != now { slated = (now, Dictionary(uniqueKeysWithValues: store.files.slateHeads.map { of, h in var h = h; h.mark = Self.mark(rows(of)); return (of, h) })) }
    return slated.heads
  }
  private func rows(_ of: String) -> [SlateRow] { Slate.rows(store.files.slates.values, of: of).map { var r = $0; (r.sign, r.from) = (nil, nil); for i in r.things.indices { r.things[i].file = nil }; return r } }
  private static func mark(_ r: [SlateRow]) -> String { let e = JSONEncoder(); e.outputFormatting = .sortedKeys; return String(DoorSeal.sum((try? e.encode(r)) ?? Data()).prefix(16)) }
  private func canvas(_ of: String) -> DoorSlate { let r = rows(of); return DoorSlate(mark: Self.mark(r), rows: r) }
  /// one of our two copies of a picture, and only of one that lies on a canvas now
  private func shot(_ sum: String, large: Bool) async throws -> Data {
    let folder = SlatePictures.folder(store.files)
    guard store.files.slates.values.contains(where: { $0.isShown && $0.things.contains { $0.versions.contains { $0.sum == sum } } }), let u = SlatePictures.url(sum, large: large, in: folder),
      let d = await Task.detached(operation: { try? Data(contentsOf: u) }).value else { throw PurrError(status: 404, message: "no picture") }
    return d
  }
  private func put(_ p: DoorPicture) async throws -> SlateRow {
    guard p.of.isEmpty || store.files.slateHeads[p.of] != nil || reach.board.souls.contains(where: { Slate.folder(of: $0.id) == p.of }), let u = reach.sent(p.file) else { throw PurrError(status: 404, message: "no such canvas") }
    do { let r = try await store.files.putSlate([u], on: p.of, thai: p.thai); tellSlates(); return r } catch let e as SlateNo { throw PurrError(status: 422, message: e.why) }
  }
  /// Deeds that are done already: a line that broke may bring them twice
  @ObservationIgnored private var done: [String] = []
  private func follow(_ deeds: [SlateDeed]) {
    for d in deeds.prefix(100) where !done.contains(d.id) { done = done.suffix(300) + [d.id]; store.files.slate(d) }
    tellSlates()
  }
  /// What was done from a device goes into the oracle's chat from here, because Oracle Desk may not be open. Tried again until it got there; with nothing to tell nothing runs
  @ObservationIgnored private var telling: Task<Void, Never>?
  private func tellSlates() {
    guard telling == nil else { return }
    telling = Task { [store, reach] in
      while !Task.isCancelled, store.files.owesSlates {
        _ = await store.files.tellSlates(through: reach) { r in reach.board.hears(r) { store.said($0.id) ?? store.said($0.session) ?? $0.changed } } heard: { store.files.wrote(to: $0) }
        guard store.files.owesSlates else { break }
        try? await Task.sleep(for: .seconds(30))
        store.files.reload()
      }
      telling = nil
    }
  }
  /// read, pinned or written there: the same is true here
  private func take(_ d: DoorDone) {
    let marks = (d.marks ?? [:]).filter { $0.key.hasPrefix("s:") }
    store.files.update { s in
      s.marks.merge(marks) { $1 }
      for (k, on) in d.pins ?? [:] { if !on { s.pinned.removeAll { $0 == k } } else if !s.pinned.contains(k) { s.pinned.append(k) } }
      // (one that was pinned here meanwhile, and that the device did not know of, stands behind them)
      if let o = d.order, o.count <= 500 { let at = Dictionary(o.enumerated().map { ($1, $0) }) { a, _ in a }; s.pinned = s.pinned.enumerated().sorted { (at[$0.element] ?? .max, $0.offset) < (at[$1.element] ?? .max, $1.offset) }.map(\.element) }
    }
    if let t = d.talked { store.files.talk(t) }
    if let t = d.titles { store.files.title(t) }
    if let w = d.written { store.files.wrote(w) }
    if let n = d.notes { store.files.note(n.compactMap(allowed), told: true) }
    if let r = d.reader, r.count <= 200 { store.files.reads(r, told: true) }
    if let d = d.deeds { follow(d) }
    store.setNeedsRebuild()
    // the device has read an answer that may be news here: without it the chat would look unread
    store.peek(Array(marks.keys))
  }

  /// What a device may say of a note is what a person does: write one, answer, put it somewhere, give it to an oracle, wish for something. What the reader made of it (its
  /// title, its issue, what it asks) stays as it is here: with `undo` an issue is closed, and a device must not name just any
  private func allowed(_ said: Note) -> Note? {
    guard Clerk.isID(said.id), (said.answer?.utf8.count ?? 0) <= 20_000, (said.given?.count ?? 0) <= 300 else { return nil }
    var n = said
    // a clock that is far ahead there would win for ever
    n.changed = min(n.changed, Note.now)
    guard let mine = store.files.notes[n.id] else {
      n.at = min(n.at, n.changed)
      (n.by, n.title, n.issue, n.joined, n.question, n.choices, n.repo, n.body, n.wish) = ("", nil, nil, nil, nil, nil, nil, nil, nil)
      if [.reading, .asking, .proposed].contains(n.state) { n.state = n.reads ? .waiting : .open }
      // (a new piece of work: from which chat, and nothing else is believed)
      if let s = n.split { guard s.home.count <= 300 else { return nil }; var new = Split(home: s.home); new.isOpen = s.isOpen; if s.wish == .start { new.wish = .start }; new.pictures = s.pictures.map { $0.prefix(10).filter { $0.count <= 200 } }; n.split = new; n.reads = false; n.state = .open }
      if var k = n.kept {
        guard n.split == nil, k.to.count <= 300, k.files.count <= 10, k.files.allSatisfy({ $0.count <= 200 }) else { return nil }
        (k.going, k.why, n.kept, n.reads, n.state) = (nil, nil, nil, false, .dropped); n.kept = k
      }
      return n
    }
    // (how far it is this Mac knows best. From there comes what the person wants)
    if var s = mine.split { if let w = n.split?.wish { s.agreed = w == .merge || w == .tidy ? n.split?.agreed.map { String($0.prefix(64)) } : nil; (s.wish, s.more) = (w, w == .more ? n.split?.more.map { String($0.prefix(20_000)) } : s.more) }; n.split = s; if n.state != mine.state { n.state = mine.state } } else { n.split = nil }
    // (a device takes one out of a box, or says that it may go by itself. For whom it is, and what is in it, stays as it was written)
    if var k = mine.kept { if let there = n.kept { k.whenFree = there.whenFree; if there.why == nil { k.why = nil }; n.kept = k }; n.state = .dropped } else { n.kept = nil }
    // a yes is for the words that stood there
    if n.wish == .approve, (n.title, n.repo, n.body) != (mine.title, mine.repo, mine.body) { n.wish = nil }
    (n.text, n.by, n.at, n.title, n.issue, n.joined, n.repo, n.body) = (mine.text, mine.by, mine.at, mine.title, mine.issue, mine.joined, mine.repo, mine.body)
    // (an answered question may go, but no other one comes from there)
    if n.question != nil { n.question = mine.question }
    if n.choices != nil { n.choices = mine.choices }
    if [.reading, .asking, .proposed].contains(n.state) { n.state = mine.state }
    return n
  }

  // ── the stream ──
  /// Looked at once a second, and what differs from the last line goes out: nothing can be missed that way, whoever changed it. The next line is
  /// made when the last one has gone: a device that does not listen fills no memory here
  private func live(_ known: DoorKnown) -> AsyncStream<Data> {
    let line = Line(self, known)
    return AsyncStream { await line.next() }
  }
  private final class Line: Sendable {
    private let door: Door
    @MainActor private var known: DoorKnown?, last = DoorNews(), isFirst = true
    /// a device on a phone's line wants its news in bundles
    private let every: Double, showsApps: Bool
    private var quiet: Double { every > 1 ? 20 : 10 }
    @MainActor init(_ d: Door, _ k: DoorKnown) { every = min(30, max(1, k.every ?? 1)); showsApps = k.plugins == true; (door, known) = (d, k); d.came(1) }
    deinit { Task { @MainActor [door] in door.came(-1) } }
    @MainActor func next() async -> Data? {
      var waited = 0.0
      while true {
        if !isFirst { try? await Task.sleep(for: .seconds(every)); waited += every }
        isFirst = false
        if Task.isCancelled { return nil }
        var line = DoorNews()
        // until this Mac has looked around itself there is nothing to tell
        if door.store.isListed {
          var now = door.snapshot()
          // (nobody else is told of them, or looks for what is new in them)
          if showsApps { now.apps = door.pluginNumber() }
          line = Door.changes(now, since: last)
          // what nobody would see goes with the next line that says something, or with the next sign of life: each line wakes the radio of a phone
          if known == nil, waited < quiet, door.plain(now, every > 1) == door.plain(last, every > 1) { continue }
          if known != nil { (line.notes, line.canvases) = (now.notes, now.canvases) }
          if let k = known { line.lasts = now.lasts?.filter { k.lasts[$0.key] != $0.value.modified || $0.value.v != 3 }; line.isAll = true; known = nil }
          last = now
        }
        // (a sign of life; a device gives the line up after 35 seconds without one)
        if line != DoorNews() || waited >= quiet { return try? JSONEncoder().encode(line) }
      }
    }
  }
  /// while somebody listens macOS must not put the app to rest, although its window may lie behind others
  private func came(_ n: Int) {
    guests += n
    if guests > 0, awake == nil { awake = ProcessInfo.processInfo.beginActivity(options: [.userInitiatedAllowingIdleSystemSleep], reason: "an iPad is connected") }
    if guests == 0, let a = awake { ProcessInfo.processInfo.endActivity(a); awake = nil }
  }
  private func snapshot() -> DoorNews {
    // (another app of this Mac may have pinned somebody meanwhile, or read a chat: then the dot here goes, too)
    if store.files.reload() { store.setNeedsRebuild() }
    let (herd, rest, asks) = reach.told(), ids = Set(herd.all.keys), state = store.files.state
    var n = DoorNews()
    n.bodies = herd.all.values.sorted { $0.id < $1.id }
    n.names = herd.names
    n.kin = herd.kin
    n.accounts = reach.board.accounts
    n.faces = reach.board.faces.mapValues { Face(emoji: $0.emoji, color: $0.color) }
    n.pictures = reach.board.faces.compactMapValues { $0.image?.lastPathComponent }
    n.missions = reach.board.missions
    n.oldMissions = reach.board.oldMissions
    n.rest = rest.sorted()
    n.asks = asks.sorted { $0.id < $1.id }
    n.lasts = store.lasts.filter { ids.contains($0.key) }
    n.works = Dictionary(uniqueKeysWithValues: store.states.values.filter { $0.state == "work" }.map { ($0.session, DoorWork(doing: store.doing[$0.session], since: store.since[$0.session].flatMap { $0 == .distantPast ? nil : $0.timeIntervalSince1970 * 1000 })) })
    n.marks = state.marks.filter { $0.key.hasPrefix("s:") && ids.contains(String($0.key.dropFirst(2))) || $0.key == SharedState.start }
    n.pins = state.pinned
    n.talked = store.files.talked
    n.titles = store.files.titles
    n.written = store.files.written
    n.notes = store.files.notes
    n.reader = store.files.reader ?? ""
    n.issues = store.files.issues
    n.canvases = heads()
    n.shares = sharing()?.shares.map(Self.told)
    return n
  }
  /// Chats a device reads: that one of these grew it has to know at once
  @ObservationIgnored private var reads: [String: Date] = [:]
  private func isRead(_ id: String) { reads[id] = .now }
  /// What of it somebody sees. That a transcript grew is no news by itself, unless the chat is read there; and a device that saves can wait for the words of those
  /// that are still at work: none of these is unread
  private func plain(_ n: DoorNews, _ saves: Bool) -> DoorNews {
    var n = n
    n.bodies = n.bodies?.map { b in var b = b; if (reads[b.id]?.timeIntervalSinceNow ?? -.infinity) < -600 { (b.size, b.changed) = (0, 0) }; return b }
    n.lasts = n.lasts?.filter { !saves || n.works?[$0.key] == nil }.mapValues { l in var l = l; (l.modified, l.ids, l.at) = (0, nil, nil); return l }
    if saves { n.works = n.works?.mapValues { DoorWork(doing: nil, since: $0.since) } }
    // (the link of a share stays the same one, and how many messages a friend has seen is told at the end. That they are writing is over before a device that saves would hear of it)
    n.shares = n.shares?.map { s in var s = s; s.link = ""; if s.stand != .over { s.seen = nil }; if saves { s.types = nil }; return s }
    return n
  }
  private static func changes(_ now: DoorNews, since old: DoorNews) -> DoorNews {
    /// what is new in a list by name; the names that went need no word: whoever is gone is not asked for
    func more<V: Equatable>(_ a: [String: V]?, _ b: [String: V]?) -> [String: V]? { let m = (a ?? [:]).filter { b?[$0.key] != $0.value }; return m.isEmpty ? nil : m }
    func whole<V: Equatable>(_ a: V?, _ b: V?) -> V? { a == b ? nil : a }
    var n = DoorNews()
    let was = Dictionary(uniqueKeysWithValues: (old.bodies ?? []).map { ($0.id, $0) }), there = Set((now.bodies ?? []).map(\.id))
    let new = (now.bodies ?? []).filter { was[$0.id] != $0 }, gone = was.keys.filter { !there.contains($0) }.sorted()
    n.bodies = new.isEmpty ? nil : new
    n.gone = gone.isEmpty ? nil : gone
    n.names = whole(now.names, old.names)
    n.kin = whole(now.kin, old.kin)
    n.accounts = whole(now.accounts, old.accounts)
    n.faces = whole(now.faces, old.faces)
    n.pictures = whole(now.pictures, old.pictures)
    n.missions = whole(now.missions, old.missions)
    n.oldMissions = whole(now.oldMissions, old.oldMissions)
    n.rest = whole(now.rest, old.rest)
    n.asks = whole(now.asks, old.asks)
    n.lasts = more(now.lasts, old.lasts)
    // here a name that is missing says that the work has ended
    n.works = whole(now.works, old.works)
    n.marks = more(now.marks, old.marks)
    n.pins = whole(now.pins, old.pins)
    n.talked = more(now.talked, old.talked)
    n.titles = more(now.titles, old.titles)
    n.written = more(now.written, old.written)
    n.notes = more(now.notes, old.notes)
    n.reader = whole(now.reader, old.reader)
    n.apps = whole(now.apps, old.apps)
    n.issues = whole(now.issues, old.issues)
    n.canvases = whole(now.canvases, old.canvases)
    n.shares = whole(now.shares, old.shares)
    return n
  }
}
#endif
