import Foundation

/// a refusal with purrbot's own words; status 0: no connection
public struct PurrError: Error, Equatable, Sendable, LocalizedError {
  public var status: Int
  public var message: String
  public var writer: String?
  public var errorDescription: String? { message }
  /// purrbot did not answer at all. The kit has the words for a person (Say.problem)
  public static let noConnection = PurrError(status: 0, message: "no connection")
  /// what `message` says when purrbot wants this device to be paired (again)
  public static let unpaired = "not paired"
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
  func approve(_ id: String, allow: Bool, always: Bool, reason: String?) async throws
  func choose(_ session: String, option: Int?, text: String?, cancel: Bool) async throws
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
}

public final class HTTPPurr: PurrAPI, @unchecked Sendable {
  public let base: URL
  /// a device that is not the computer itself shows this pairing key with every request
  private let token: String?
  private let quick: URLSession
  private let long: URLSession
  /// PURRBOT_URL when it is an address, else this Mac's purrbot
  public static var home: URL { ProcessInfo.processInfo.environment["PURRBOT_URL"].flatMap { URL(string: $0) }.flatMap { $0.host == nil ? nil : $0 } ?? URL(string: "http://127.0.0.1:4747")! }
  public init(base: URL = HTTPPurr.home, token: String? = nil) {
    self.base = base
    self.token = token
    let q = URLSessionConfiguration.ephemeral
    q.timeoutIntervalForRequest = 30
    q.httpMaximumConnectionsPerHost = 8
    quick = URLSession(configuration: q)
    // a turn may be silent for many minutes while a command runs
    let l = URLSessionConfiguration.ephemeral
    l.timeoutIntervalForRequest = 24 * 3600
    l.timeoutIntervalForResource = 48 * 3600
    l.httpMaximumConnectionsPerHost = 40
    long = URLSession(configuration: l)
  }

  private func request(_ method: String, _ path: String, _ body: Data? = nil, type: String = "application/json") -> URLRequest {
    var r = URLRequest(url: URL(string: path, relativeTo: base)!)
    r.httpMethod = method
    r.cachePolicy = .reloadIgnoringLocalCacheData
    if let token { r.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
    if let body { r.httpBody = body; r.setValue(type, forHTTPHeaderField: "Content-Type") }
    return r
  }
  private static func refusal(_ status: Int, _ data: Data) -> PurrError {
    let e = try? JSONDecoder().decode(WireError.self, from: data)
    if status == 401 { return PurrError(status: 401, message: PurrError.unpaired) }
    return PurrError(status: status, message: e?.error ?? "purrbot HTTP \(status)", writer: e?.writer?.by)
  }
  private func send(_ r: URLRequest) async throws -> (Data, HTTPURLResponse) {
    do {
      let (d, resp) = try await quick.data(for: r)
      let h = resp as! HTTPURLResponse
      guard (200..<300).contains(h.statusCode) || h.statusCode == 304 else { throw Self.refusal(h.statusCode, d) }
      return (d, h)
    } catch let e as PurrError { throw e } catch { throw PurrError.noConnection }
  }
  private func get<T: Decodable>(_ path: String) async throws -> T { try JSONDecoder().decode(T.self, from: await send(request("GET", path)).0) }
  private struct Empty: Encodable {}
  @discardableResult private func post<B: Encodable>(_ path: String, _ body: B, method: String = "POST") async throws -> Data {
    try await send(request(method, path, JSONEncoder().encode(body))).0
  }
  private func esc(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(.init(charactersIn: "-_.~"))) ?? s }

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
  public func menu(_ s: String) async throws -> WireMenu? { (try await get("/api/sessions/\(esc(s))/ask") as WireAskAnswer).ask }
  public func writer(_ s: String) async throws -> WireWriter? { (try await get("/api/sessions/\(esc(s))/writer") as WireWriterAnswer).writer }
  public func turn(_ t: TurnRequest) -> AsyncThrowingStream<WireTurnEvent, Error> {
    AsyncThrowingStream { c in
      let task = Task {
        do {
          let r = request("POST", "/api/turn", try JSONEncoder().encode(t))
          let (bytes, resp) = try await long.bytes(for: r)
          let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
          guard status == 200 else {
            var d = Data()
            for try await b in bytes { d.append(b) }
            throw Self.refusal(status, d)
          }
          for try await line in bytes.lines {
            if let e = try? JSONDecoder().decode(WireTurnEvent.self, from: Data(line.utf8)) { c.yield(e) }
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
  public func approve(_ id: String, allow: Bool, always: Bool, reason: String?) async throws { try await post("/api/approvals/\(esc(id))", Verdict(allow: allow, always: always ? true : nil, reason: reason)) }
  private struct Choice: Encodable { var choose: Int?; var text: String?; var cancel: Bool? }
  public func choose(_ s: String, option: Int?, text: String?, cancel: Bool) async throws { try await post("/api/sessions/\(esc(s))/ask", Choice(choose: option, text: text, cancel: cancel ? true : nil)) }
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
    let d = try Data(contentsOf: file)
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
