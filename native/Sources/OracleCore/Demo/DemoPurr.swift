import CoreGraphics
import Foundation
import ImageIO

/// a purrbot that lives in memory. Turns really stream, approvals really wait, rooms really answer one by one.
public final class DemoPurr: PurrAPI, @unchecked Sendable {
  /// scenes for screenshots: hold = a live answer stops half way and stays; offline = no connection; bare = no oracles;
  /// fresh = one team, and nobody has written to anybody yet; crowd = many teams at once; long = the request that waits is
  /// a long script, and the terminal's question a page; late = somebody else has answered the request already
  public struct Options: Sendable {
    public var hold = false, offline = false, bare = false, fresh = false, crowd = false, long = false, late = false
    /// the made-up people and oracles write English, not Thai
    public var english = false
    public init(hold: Bool = false, offline: Bool = false, bare: Bool = false, fresh: Bool = false, crowd: Bool = false, long: Bool = false, late: Bool = false) { self.hold = hold; self.offline = offline; self.bare = bare; self.fresh = fresh; self.crowd = crowd; self.long = long; self.late = late }
    /// nothing was ever said
    var isSilent: Bool { bare || fresh }
  }
  public private(set) var options: Options
  public let folder: URL
  let lock = NSRecursiveLock()
  var talks: [String: [WireMessage]]
  var changed: [String: Double] = [:]
  var rows: [WireSessionState]
  var open: [WireApproval]
  var menus: [String: WireMenu]
  var chatRooms: [WireRoom]
  var jobs: [WireTask]
  var ears: [UUID: AsyncThrowingStream<WireEvent, Error>.Continuation] = [:]
  var verdicts: [String: Bool] = [:]
  var stopped: Set<String> = []
  var turning: Set<String> = []
  /// session -> the turn that runs in it: purrbot stops by either
  var turnOf: [String: String] = [:]

  public init(_ options: Options = Options()) {
    self.options = options
    DemoData.english = options.english
    folder = FileManager.default.temporaryDirectory.appending(path: "oc-next-demo-\(ProcessInfo.processInfo.processIdentifier)")
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    talks = DemoData.transcripts(picture: Self.paint(folder.appending(path: "warm.png")))
    let now = DemoData.ms(.now)
    rows = [
      WireSessionState(session: "d-homekeeper", state: "need", title: nil, bot: "homekeeper", cwd: DemoData.home("homekeeper"), pane: nil),
      WireSessionState(session: "d-petkeeper", state: "work", title: nil, bot: "petkeeper", cwd: DemoData.home("petkeeper"), pane: "w3:p1", hsession: "home", since: now - 102_000),
      WireSessionState(session: "d-pulse", state: "need", title: nil, bot: "pulse", cwd: DemoData.home("pulse"), pane: "w5:p1", hsession: "home"),
      WireSessionState(session: "d-viral", state: "idle", title: nil, bot: "viral", cwd: DemoData.home("viral"), pane: "w6:p1", hsession: "studio"),
      WireSessionState(session: "d-solis", state: "idle", title: nil, bot: "solis", cwd: DemoData.home("solis"), pane: nil),
    ] + DemoData.fleet.map { WireSessionState(session: $0.0, state: $0.3, title: $0.1, bot: nil, cwd: "\(DemoData.root)/demo-co/\($0.2)", pane: "w9:p\($0.0.suffix(1))", hsession: "work", since: now - 200_000) }
    open = [WireApproval(id: "ap-1", session: "d-homekeeper", cwd: DemoData.home("homekeeper"), tool: "Bash", input: .object(["command": .string(options.long ? DemoData.longCommand : "git push origin main")]), at: now - 95_000)]
    menus = ["d-pulse": WireMenu(question: options.long ? DemoData.longQuestion : [DemoData.T("เริ่มจากงานไหนก่อนดี", "Which job should come first?")], options: [
      WireAskOption(n: 1, label: DemoData.T("ปิดงานค้าง 4 ใบ", "Close 4 open issues"), sub: DemoData.T("ราว 20 นาที", "About 20 minutes")),
      WireAskOption(n: 2, label: DemoData.T("เตรียมสรุปให้ทีม", "Prepare the team summary"), sub: DemoData.T("ใช้ก่อนประชุมบ่ายสอง", "Needed before the 2 pm meeting")),
      WireAskOption(n: 3, label: DemoData.T("แก้หน้าชำระเงิน", "Fix the payment page"), sub: DemoData.T("งานที่ช้าที่สุด", "The slowest job")),
      WireAskOption(n: 4, label: DemoData.T("พิมพ์บอกเอง", "Type my own answer"), text: true),
    ])]
    chatRooms = DemoData.rooms()
    chatRooms[0].busy = "home-garden"
    jobs = DemoData.tasks()
  }
  public var contacts: [WireContact] { options.isSilent ? [] : DemoData.contacts }
  /// what a person did before: read marks, a pin, topics
  public func seed(_ files: Files) {
    files.update { s in
      guard s.marks.isEmpty && !options.isSilent else { return }
      s.marks = ["pigment": "", "viral": "v2·", "solis~bill": "", "g:cover": "c1"]
      s.pinned = ["solis", "homekeeper", "pigment"]
      s.topics = DemoData.topics
    }
  }

  /// pull the plug: every call fails and the event stream breaks
  public func goOnline() { lock.withLock { options.offline = false } }
  public func goOffline() { lock.withLock { options.offline = true; let all = ears.values; ears = [:]; for e in all { e.finish(throwing: PurrError.noConnection) } } }
  private func guarded<T>(_ body: () throws -> T) throws -> T {
    if options.offline { throw PurrError.noConnection }
    lock.lock(); defer { lock.unlock() }
    return try body()
  }
  func tell(_ type: String, ids: [String]? = nil, room: String? = nil) {
    lock.lock(); let all = Array(ears.values); lock.unlock()
    for e in all { e.yield(WireEvent(type: type, ids: ids, room: room)) }
  }
  private func at(_ s: String) -> Double { changed[s] ?? talks[s]?.last(where: { $0.at != nil })?.at ?? DemoData.ms(DemoData.ago(6000)) }

  public func sessions() async throws -> [WireSession] {
    try guarded {
      if options.isSilent { return [] }
      return talks.keys.map { id in WireSession(sessionId: id, summary: DemoData.fleet.first { $0.0 == id }?.1, gitBranch: "main", lastModified: at(id)) }
    }
  }
  public func transcript(_ s: String, etag: String?) async throws -> (messages: [WireMessage], etag: String?)? {
    try guarded {
      let m = talks[s] ?? []
      let tag = "\(m.count)-\(m.last?.uuid ?? "")"
      return tag == etag ? nil : (m, tag)
    }
  }
  public func states() async throws -> [WireSessionState] { try guarded { options.isSilent ? [] : rows } }
  public func agents() async throws -> [WireAgent] { try guarded { options.isSilent ? [] : rows.filter { $0.pane != nil }.map { WireAgent(sessionId: $0.session, pane: $0.pane, hsession: $0.hsession, status: $0.state == "work" ? "working" : "idle", title: $0.title, cwd: $0.cwd) } } }
  public func approvals() async throws -> [WireApproval] { try guarded { options.isSilent ? [] : open } }
  public func menu(_ s: String) async throws -> WireMenu? { try guarded { menus[s] } }
  public func writer(_ s: String) async throws -> WireWriter? {
    try guarded {
      if turning.contains(s) { return WireWriter(by: "chat") }
      return rows.first { $0.session == s && $0.pane != nil }.map { WireWriter(by: "herdr", pane: $0.pane, hsession: $0.hsession) }
    }
  }
  public func models() async throws -> [WireModel] { try guarded { DemoData.models } }
  private var allTeams: [WireTeam] { options.fresh ? DemoData.teams.prefix(1).map { var t = $0; t.bots = t.bots?.map { var b = $0; b.mainSession = nil; return b }; return t } : DemoData.teams + (options.crowd ? DemoData.crowd : []) }
  public func teams() async throws -> [WireTeamRow] { try guarded { options.bare ? [] : allTeams.map { WireTeamRow(id: $0.id, name: $0.name, kind: "team", bots: $0.bots?.count) } } }
  public func team(_ id: String) async throws -> WireTeam { try guarded { try allTeams.first { $0.id == id } ?? { throw PurrError(status: 404, message: "no team") }() } }
  public func rooms() async throws -> [WireRoom] { try guarded { options.isSilent ? [] : chatRooms.map { var r = $0; r.last = $0.messages?.last; r.messages = nil; return r } } }
  public func room(_ id: String) async throws -> WireRoom { try guarded { try chatRooms.first { $0.id == id } ?? { throw PurrError(status: 404, message: "no room") }() } }
  public func tasks() async throws -> [WireTask] { try guarded { options.isSilent ? [] : jobs } }
  public func health(_ s: String) async throws -> WireHealth {
    let limited = s == "d-argus"
    return WireHealth(level: limited ? "bad" : "ok", checks: [
      WireHealthCheck(key: "context", level: "ok", text: "", vars: ["pct": s == "d-petkeeper" ? "84" : "38", "used": s == "d-petkeeper" ? "840000" : "381000", "window": "1000000"]),
      WireHealthCheck(key: "quota", level: limited ? "bad" : "ok", text: DemoData.T("ครบโควตาสัปดาห์นี้แล้ว ใช้ได้อีกครั้ง 28 ธ.ค. 02:00", "This week's quota is used up. It works again on Dec 28 at 02:00"), vars: ["kind": "weekly", "resets": "Dec 28 at 2am"]),
    ])
  }
  public func picture(_ path: String) async throws -> Data { try guarded { try Data(contentsOf: URL(fileURLWithPath: path)) } }
  public func looks(_ folders: [String]) async throws -> [String: WireLook] { [:] }
  public func icon(_ address: String) async throws -> Data { throw PurrError(status: 404, message: "no icon") }
  public func status(_ s: String) async throws -> WireStatus { WireStatus(kind: "turn", status: nil, model: "claude-opus-5-6") }

}
