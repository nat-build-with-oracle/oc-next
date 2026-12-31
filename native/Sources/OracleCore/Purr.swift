import Foundation

/// a refusal with purrbot's own words; status 0: no connection
public struct PurrError: Error, Equatable, Sendable, LocalizedError {
  public var status: Int
  public var message: String
  public var writer: String?
  public var errorDescription: String? { message }
  /// purrbot did not answer at all. The kit has the words for a person (Say.problem)
  public static let noConnection = PurrError(status: 0, message: "no connection")
  /// a file that was picked, but cannot be read
  public static let unreadable = PurrError(status: 0, message: "no file")
  /// purrbot leaves out what comes after the tenth
  public static let tooMany = PurrError(status: 0, message: "too many files")
  /// purrbot's own words for it. Asked here first: nobody waits for a film to be sent, only to have it refused
  public static let tooLarge = PurrError(status: 0, message: "file over 20 MB")
  /// a yes that did nothing: somebody answered first, or it had waited too long
  public static let late = PurrError(status: 0, message: "answered already")
  /// the terminal asks something else by now: the answer was kept back
  public static let another = PurrError(status: 0, message: "another question")
  /// words for a chat whose terminal asks something: they would be taken for the answer
  public static let asks = "it asks something"
  /// what the scripts of Reach say when a file did not get to a computer, or a picture not into Claude Code
  public static let notWhole = "the file did not arrive whole", noPicture = "the picture did not arrive"
  /// somebody has begun to write in its terminal, and those words cannot be put aside; it shows a list or a dialog there, and no field
  public static let halfWritten = "half-written words stand in its field", noField = "its field is not there"
  /// what is over when that person sends their words, or closes the dialog. Nobody tells of it: a message that waits for it is tried again (OracleStore.pump)
  static let passing: Set<String> = [halfWritten, noField]
  /// a file for a chat that sleeps
  public static let sleeps = "it sleeps, files wait"
  /// what `message` says when purrbot wants this device to be paired (again)
  public static let unpaired = "not paired"
  /// and what it says when a person can do something about it (FarReach): the app is not open on the Mac, or Tailscale is off on this device
  public static let shut = "not open", noTailnet = "Tailscale is off"
  /// one that was woken comes up, and asks about its folder first
  public static let trust = "it asks about its folder"
  /// a new session: the herdr session or the account is not there (any more); and the Oracle One of the Mac is older than what is asked of it
  public static let noPlace = "no such place", oldMac = "the Mac's app is too old"
}

extension PurrAPI {
  /// a question with boxes: made-up data has none
  public func choose(_ session: String, several: [Int], text: String?) async throws { throw PurrError(status: 501, message: "not here") }
  /// (a purrbot takes no question along)
  public func choose(_ session: String, option: Int?, several: [Int]?, text: String?, cancel: Bool, of q: WireMenu) async throws {
    if let several, !cancel { try await choose(session, several: several, text: text) } else { try await choose(session, option: option, text: text, cancel: cancel) }
  }
  /// a pane takes only words: the files are named by where they lie
  public func type(_ text: String, files: [String], into session: String) async throws {
    try await type(text + (files.isEmpty ? "" : (text.isEmpty ? "" : "\n\n") + "(attached: \(files.joined(separator: ", ")))"), into: session)
  }
}

/// everything the apps ask of purrbot. HTTPPurr is the real one; DemoPurr answers from made-up data.
public protocol PurrAPI: Sendable {
  func sessions() async throws -> [WireSession]
  /// nil: not changed since `etag`
  func transcript(_ session: String, etag: String?) async throws -> (messages: [WireMessage], etag: String?)?
  func states() async throws -> [WireSessionState]
  func agents() async throws -> [WireAgent]
  func approvals() async throws -> [WireApproval]
  func menu(_ session: String) async throws -> WireMenu?
  func writer(_ session: String) async throws -> WireWriter?
  func turn(_ r: TurnRequest) -> AsyncThrowingStream<WireTurnEvent, Error>
  func stop(turn: String, session: String?) async throws
  func type(_ text: String, into session: String) async throws
  /// files: as `upload` named them
  func type(_ text: String, files: [String], into session: String) async throws
  func approve(_ id: String, allow: Bool, always: Bool, reason: String?) async throws
  func choose(_ session: String, option: Int?, text: String?, cancel: Bool) async throws
  func choose(_ session: String, several: [Int], text: String?) async throws
  /// the same, and only for this question: another one may stand there when the answer gets there
  func choose(_ session: String, option: Int?, several: [Int]?, text: String?, cancel: Bool, of q: WireMenu) async throws
  func rename(_ session: String, to title: String) async throws
  func wake(_ session: String) async throws
  func sleep(_ session: String) async throws
  func health(_ session: String) async throws -> WireHealth
  func status(_ session: String) async throws -> WireStatus
  func models() async throws -> [WireModel]
  func teams() async throws -> [WireTeamRow]
  func team(_ id: String) async throws -> WireTeam
  func rooms() async throws -> [WireRoom]
  func room(_ id: String) async throws -> WireRoom
  func newRoom(team: String, members: [String], name: String) async throws -> WireRoom
  func post(_ text: String, room: String) async throws
  func tasks() async throws -> [WireTask]
  func newTask(team: String, bot: String, title: String, detail: String, run: Bool) async throws -> WireTask
  func runTask(_ id: String) async throws
  func upload(_ file: URL, name: String, mediaType: String) async throws -> WireUpload
  /// a picture on the computer purrbot runs on: a phone cannot read that disk
  func picture(_ path: String) async throws -> Data
  /// the name, colour and icon purrbot knows for these folders (folder -> look)
  func looks(_ folders: [String]) async throws -> [String: WireLook]
  /// the bytes behind a look's icon
  func icon(_ address: String) async throws -> Data
  /// a name and ids for everything that changes; ends when the connection does
  func events() -> AsyncThrowingStream<WireEvent, Error>
  /// drop every open line and begin with new ones
  func renew()
}
extension PurrAPI { public func renew() {} }

public final class HTTPPurr: PurrAPI, @unchecked Sendable {
  public let base: URL
  /// a device that is not the computer itself shows this pairing key with every request
  private let token: String?
  /// it is never shown the key itself, only seals made with it (DoorSeal): the Oracle One of a Mac
  private let sealer: DoorSealer?
  private var _quick: URLSession
  private var _long: URLSession
  /// PURRBOT_URL when it is an address, else this Mac's purrbot
  public static var home: URL { ProcessInfo.processInfo.environment["PURRBOT_URL"].flatMap { URL(string: $0) }.flatMap { $0.host == nil ? nil : $0 } ?? URL(string: "http://127.0.0.1:4747")! }
  public convenience init(base: URL = HTTPPurr.home, token: String? = nil) { self.init(base: base, token: token, seals: false) }
  init(base: URL, token: String?, seals: Bool) {
    self.base = base
    self.token = seals ? nil : token
    sealer = seals ? DoorSealer(token ?? "") : nil
    (_quick, _long) = Self.lines()
  }
  private static func lines() -> (URLSession, URLSession) {
    let q = URLSessionConfiguration.ephemeral
    q.timeoutIntervalForRequest = 30
    q.httpMaximumConnectionsPerHost = 8
    // a turn may be silent for many minutes while a command runs
    let l = URLSessionConfiguration.ephemeral
    l.timeoutIntervalForRequest = 24 * 3600
    l.timeoutIntervalForResource = 48 * 3600
    l.httpMaximumConnectionsPerHost = 40
    return (URLSession(configuration: q), URLSession(configuration: l))
  }
  private let lock = NSLock()
  private var quick: URLSession { lock.withLock { _quick } }
  private var long: URLSession { lock.withLock { _long } }
  public func renew() {
    sealer?.forget()
    let new = Self.lines(), old = lock.withLock { let o = (_quick, _long); (_quick, _long) = new; return o }
    for s in [old.0, old.1] { s.getAllTasks { $0.forEach { $0.cancel() } } }
    // closed a little later: a request that took the old lines in this very moment would end the app if they were closed already
    Task { try? await Task.sleep(for: .seconds(2)); old.0.invalidateAndCancel(); old.1.invalidateAndCancel() }
  }

  func request(_ method: String, _ path: String, _ body: Data? = nil, type: String = "application/json") -> URLRequest {
    var r = URLRequest(url: URL(string: path, relativeTo: base)!)
    r.httpMethod = method
    r.cachePolicy = .reloadIgnoringLocalCacheData
    if let token { r.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
    if let body { r.httpBody = body; r.setValue(type, forHTTPHeaderField: "Content-Type") }
    return r
  }
  static func refusal(_ status: Int, _ data: Data) -> PurrError {
    let e = try? JSONDecoder().decode(WireError.self, from: data)
    if status == 401 { return PurrError(status: 401, message: PurrError.unpaired) }
    return PurrError(status: e?.was ?? status, message: e?.error ?? "purrbot HTTP \(status)", writer: e?.writer?.by)
  }
  private func send(_ r: URLRequest) async throws -> (Data, HTTPURLResponse) { try await sealed(r) { try await self.plain($0) } }
  /// 401: the Mac's app was started anew, and has another word by now. Asked for once more; a second no is a no
  private func sealed<T>(_ r: URLRequest, _ go: (URLRequest) async throws -> T) async throws -> T {
    guard let sealer else { return try await go(r) }
    let word: @Sendable (String) async throws -> DoorWord = { [self] n in try JSONDecoder().decode(DoorWord.self, from: await plain(request("GET", "/one/door?n=\(n)")).0) }
    do { return try await go(try await sealer.seal(r, word)) } catch let e as PurrError where e.status == 401 {
      sealer.forget()
      return try await go(try await sealer.seal(r, word))
    }
  }
  /// the line is gone: whoever answers next has to prove who it is before it is asked for anything
  func doubt() { sealer?.forget() }
  private func plain(_ r: URLRequest) async throws -> (Data, HTTPURLResponse) {
    do {
      let (d, resp) = try await quick.data(for: r)
      Traffic.shared.counts(1, d.count + (r.httpBody?.count ?? 0))
      let h = resp as! HTTPURLResponse
      guard (200..<300).contains(h.statusCode) || h.statusCode == 304 else { throw Self.refusal(h.statusCode, d) }
      return (d, h)
    } catch let e as PurrError { throw e } catch { throw PurrError.noConnection }
  }
  func fetch(_ path: String, wait: Double = 30) async throws -> Data { var r = request("GET", path); r.timeoutInterval = wait; return try await send(r).0 }
  func get<T: Decodable>(_ path: String, wait: Double = 30) async throws -> T { var r = request("GET", path); r.timeoutInterval = wait; return try JSONDecoder().decode(T.self, from: await send(r).0) }
  struct Empty: Encodable {}
  /// wait: a yes or a no is given from the lock screen too, and there iOS gives about half a minute for all of it
  @discardableResult func post<B: Encodable>(_ path: String, _ body: B, method: String = "POST", wait: Double = 30) async throws -> Data {
    var r = try request(method, path, JSONEncoder().encode(body))
    r.timeoutInterval = wait
    return try await send(r).0
  }
  func send<T: Decodable>(_ d: Data, to path: String, wait: Double) async throws -> T {
    var r = request("POST", path, d, type: "application/octet-stream")
    r.timeoutInterval = wait
    return try JSONDecoder().decode(T.self, from: await send(r).0)
  }
  func esc(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(.init(charactersIn: "-_.~"))) ?? s }

  public func sessions() async throws -> [WireSession] { try await get("/api/sessions?limit=500") }
  public func transcript(_ session: String, etag: String?) async throws -> (messages: [WireMessage], etag: String?)? {
    var r = request("GET", "/api/sessions/\(esc(session))")
    r.timeoutInterval = 60
    if let etag { r.setValue(etag, forHTTPHeaderField: "If-None-Match") }
    let (d, h) = try await send(r)
    if h.statusCode == 304 { return nil }
    return (try JSONDecoder().decode([WireMessage].self, from: d), h.value(forHTTPHeaderField: "Etag"))
  }
  public func states() async throws -> [WireSessionState] { try await get("/api/session-states") }
  public func agents() async throws -> [WireAgent] { try await get("/api/herdr") }
  public func approvals() async throws -> [WireApproval] { try await get("/api/approvals") }
  public func menu(_ s: String) async throws -> WireMenu? { (try await get("/api/sessions/\(esc(s))/ask", wait: 10) as WireAskAnswer).ask }
  public func writer(_ s: String) async throws -> WireWriter? { (try await get("/api/sessions/\(esc(s))/writer") as WireWriterAnswer).writer }
  public func turn(_ t: TurnRequest) -> AsyncThrowingStream<WireTurnEvent, Error> { lines("/api/turn", t) }
  /// an answer that comes line by line, each one a JSON value. silence: so many seconds without a line, and the connection counts as dead
  func lines<B: Encodable, T: Decodable & Sendable>(_ path: String, _ body: B, silence: Double? = nil) -> AsyncThrowingStream<T, Error> {
    let body = try? JSONEncoder().encode(body)
    return AsyncThrowingStream { c in
      let task = Task {
        do {
          var r = request("POST", path, body)
          if let silence { r.timeoutInterval = silence }
          let bytes = try await sealed(r) { r in
            let (bytes, resp) = try await self.long.bytes(for: r)
            let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
            guard status == 200 else {
              var d = Data()
              for try await b in bytes { d.append(b) }
              throw Self.refusal(status, d)
            }
            return bytes
          }
          // at the line feed alone: `bytes.lines` also breaks at U+2028 and its kin, and those may stand in a JSON string as they are
          var line = Data()
          for try await b in bytes {
            if b != 10 { line.append(b); continue }
            Traffic.shared.counts(0, line.count + 1)
            if let e = try? JSONDecoder().decode(T.self, from: line) { c.yield(e) }
            line.removeAll(keepingCapacity: true)
          }
          c.finish()
        } catch let e as PurrError { c.finish(throwing: e) } catch { c.finish(throwing: PurrError.noConnection) }
      }
      c.onTermination = { _ in task.cancel() }
    }
  }
  private struct Stop: Encodable { var turnId: String; var sessionId: String? }
  public func stop(turn: String, session: String?) async throws { try await post("/api/turn/stop", Stop(turnId: turn, sessionId: session)) }
  private struct Typed: Encodable { var text: String; var origin = "human"; var via = "oc-next" }
  public func type(_ text: String, into s: String) async throws { try await post("/api/sessions/\(esc(s))/send", Typed(text: text)) }
  private struct Verdict: Encodable { var allow: Bool; var always: Bool?; var reason: String? }
  public func approve(_ id: String, allow: Bool, always: Bool, reason: String?) async throws { try await post("/api/approvals/\(esc(id))", Verdict(allow: allow, always: always ? true : nil, reason: reason), wait: 15) }
  private struct Choice: Encodable { var choose: Int?; var several: [Int]?; var text: String?; var cancel: Bool? }
  public func choose(_ s: String, option: Int?, text: String?, cancel: Bool) async throws { try await post("/api/sessions/\(esc(s))/ask", Choice(choose: option, text: text, cancel: cancel ? true : nil), wait: 15) }
  public func choose(_ s: String, several: [Int], text: String?) async throws { try await post("/api/sessions/\(esc(s))/ask", Choice(several: several, text: text), wait: 20) }
  private struct Title: Encodable { var title: String }
  public func rename(_ s: String, to title: String) async throws { try await post("/api/sessions/\(esc(s))/rename", Title(title: title)) }
  private struct Summon: Encodable { var show = false }
  public func wake(_ s: String) async throws { try await post("/api/sessions/\(esc(s))/summon", Summon()) }
  public func sleep(_ s: String) async throws { try await post("/api/sessions/\(esc(s))/release", Empty()) }
  public func health(_ s: String) async throws -> WireHealth { try await get("/api/sessions/\(esc(s))/health") }
  public func status(_ s: String) async throws -> WireStatus { try await get("/api/sessions/\(esc(s))/status") }
  public func models() async throws -> [WireModel] { try await get("/api/models") }
  public func teams() async throws -> [WireTeamRow] { try await get("/api/workspaces") }
  public func team(_ id: String) async throws -> WireTeam { try await get("/api/workspaces/\(esc(id))") }
  public func rooms() async throws -> [WireRoom] { try await get("/api/rooms") }
  public func room(_ id: String) async throws -> WireRoom { try await get("/api/rooms/\(esc(id))") }
  private struct NewRoom: Encodable { var workspace: String; var members: [String]; var name: String }
  public func newRoom(team: String, members: [String], name: String) async throws -> WireRoom { try JSONDecoder().decode(WireRoom.self, from: await post("/api/rooms", NewRoom(workspace: team, members: members, name: name))) }
  private struct Said: Encodable { var text: String }
  public func post(_ text: String, room: String) async throws { try await post("/api/rooms/\(esc(room))/messages", Said(text: text)) }
  public func tasks() async throws -> [WireTask] { try await get("/api/tasks") }
  private struct NewTask: Encodable { var workspace: String; var bot: String; var title: String; var detail: String; var run: Bool }
  public func newTask(team: String, bot: String, title: String, detail: String, run: Bool) async throws -> WireTask { try JSONDecoder().decode(WireTask.self, from: await post("/api/tasks", NewTask(workspace: team, bot: bot, title: title, detail: detail, run: run))) }
  public func runTask(_ id: String) async throws { try await post("/api/tasks/\(esc(id))/run", Empty()) }
  public func upload(_ file: URL, name: String, mediaType: String) async throws -> WireUpload {
    guard let size = (try? FileManager.default.attributesOfItem(atPath: file.resolvingSymlinksInPath().path))?[.size] as? Int else { throw PurrError.unreadable }
    guard size <= 20 << 20 else { throw PurrError.tooLarge }
    guard let d = try? Data(contentsOf: file) else { throw PurrError.unreadable }
    return try JSONDecoder().decode(WireUpload.self, from: await send(request("POST", "/api/upload?name=\(esc(name))&type=\(esc(mediaType))", d, type: "application/octet-stream")).0)
  }
  public func picture(_ path: String) async throws -> Data { try await send(request("GET", "/api/file?path=\(esc(path))")).0 }
  private struct Bot: Encodable { var key: String; var folder: String }
  public func looks(_ folders: [String]) async throws -> [String: WireLook] {
    let keys = folders.map { f in (f as NSString).lastPathComponent.hasSuffix("-oracle") ? "oracle:\((f as NSString).lastPathComponent)" : f }
    let got = try JSONDecoder().decode([String: WireLook].self, from: await post("/api/bots/identities", zip(keys, folders).map { Bot(key: $0, folder: $1) }))
    return Dictionary(zip(folders, keys).compactMap { f, k in got[k].map { (f, $0) } }, uniquingKeysWith: { a, _ in a })
  }
  public func icon(_ address: String) async throws -> Data { try await send(request("GET", address)).0 }
  /// who answers at this address, and does it take this key? For the screen that connects a phone.
  public func info() async throws -> WireInfo { try await get("/api/info") }
  public func events() -> AsyncThrowingStream<WireEvent, Error> {
    AsyncThrowingStream { c in
      let task = Task {
        do {
          var r = request("GET", "/api/events")
          // purrbot pings every 15 s: 45 s of silence is a dead connection
          r.timeoutInterval = 45
          let (bytes, resp) = try await long.bytes(for: r)
          let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
          guard status == 200 else { throw PurrError(status: status, message: status == 401 ? PurrError.unpaired : "purrbot HTTP \(status)") }
          for try await line in bytes.lines where line.hasPrefix("data:") {
            if let e = try? JSONDecoder().decode(WireEvent.self, from: Data(line.dropFirst(5).utf8)) { c.yield(e) }
          }
          c.finish()
        } catch let e as PurrError { c.finish(throwing: e) } catch { c.finish(throwing: PurrError.noConnection) }
      }
      c.onTermination = { _ in task.cancel() }
    }
  }
}
