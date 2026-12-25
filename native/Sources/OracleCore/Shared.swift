import Foundation

// What the three apps remember, in ~/.config/oc-next (OC_NEXT_DATA for a test; OC_NEXT_CONTACTS: another folder to read
// the oracles, topics and pictures from, in place of the live Oracle Chat's). state.json is shared by all of them, so a
// topic made in one app and a chat read in another show everywhere. The live Oracle Chat's folder is only read.

public struct Topic: Codable, Equatable, Sendable {
  public var id: ChatID
  public var oracle: ChatID
  public var title: String
  public var session: String?
  public var at: Double
}

public struct SharedState: Codable, Equatable, Sendable {
  /// chat -> the id of the last line that was read; "" puts the dot back
  public var marks: [ChatID: String] = [:]
  public var pinned: [ChatID] = []
  public var muted: [ChatID] = []
  public var hidden: [ChatID] = []
  public var topics: [Topic] = []
  /// chat -> the model a person chose for it
  public var models: [ChatID: String] = [:]
  /// an oracle or a team's bot whose chat started here -> its session
  public var sessions: [ChatID: String] = [:]
  /// a look the person chose: a picture, an emoji, a colour
  public var faces: [ChatID: Face] = [:]
  public init() {}
  /// a field that is missing (an older or newer app wrote the file) is its default, never a reason to lose the rest
  public init(from d: Decoder) throws {
    let c = try d.container(keyedBy: CodingKeys.self)
    marks = (try? c.decode([ChatID: String].self, forKey: .marks)) ?? [:]
    pinned = (try? c.decode([ChatID].self, forKey: .pinned)) ?? []
    muted = (try? c.decode([ChatID].self, forKey: .muted)) ?? []
    hidden = (try? c.decode([ChatID].self, forKey: .hidden)) ?? []
    topics = (try? c.decode([Topic].self, forKey: .topics)) ?? []
    models = (try? c.decode([ChatID: String].self, forKey: .models)) ?? [:]
    sessions = (try? c.decode([ChatID: String].self, forKey: .sessions)) ?? [:]
    faces = (try? c.decode([ChatID: Face].self, forKey: .faces)) ?? [:]
  }
}

/// what a list needs of a transcript, kept so a start does not read them all again. ids: the newest answers, oldest first
public struct SavedLast: Codable, Sendable { public var modified: Double; public var last: LastLine; public var ids: [String]? }
/// left: messages that went out of the line and are not known to have arrived
struct LocalState: Codable { var queue: [ChatID: [Queued]] = [:]; var drafts: [ChatID: String] = [:]; var left: [ChatID: [Queued]]? }

public final class Files: @unchecked Sendable {
  public let folder: URL
  let app: String
  /// the live Oracle Chat's folder: its oracles, topics and pictures (nil in a demo)
  let old: URL?
  private var seen: Date?
  public private(set) var state = SharedState()

  public init(app: String, folder: URL? = nil, old: URL? = nil) {
    let env = ProcessInfo.processInfo.environment
    #if os(macOS)
    let home = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".config")
    let list: URL? = home.appending(path: "oracle-chat")
    #else
    // a phone keeps its own marks and drafts; its list of oracles comes from purrbot (People.swift)
    let home = URL.applicationSupportDirectory
    let list: URL? = nil
    #endif
    self.app = app
    self.folder = folder ?? env["OC_NEXT_DATA"].map { URL(fileURLWithPath: $0) } ?? home.appending(path: "oc-next")
    self.old = old ?? (folder == nil ? env["OC_NEXT_CONTACTS"].map { URL(fileURLWithPath: $0) } ?? list : nil)
    try? FileManager.default.createDirectory(at: self.folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    reload()
  }

  private func read<T: Decodable>(_ name: String, in dir: URL? = nil) -> T? {
    guard let d = try? Data(contentsOf: (dir ?? folder).appending(path: name)) else { return nil }
    return try? JSONDecoder().decode(T.self, from: d)
  }
  private func write<T: Encodable>(_ value: T, _ name: String) {
    let e = JSONEncoder()
    e.outputFormatting = [.sortedKeys]
    guard let d = try? e.encode(value) else { return }
    let to = folder.appending(path: name)
    try? d.write(to: to, options: .atomic)
    try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: to.path)
  }
  private var stamp: Date? { (try? FileManager.default.attributesOfItem(atPath: folder.appending(path: "state.json").path))?[.modificationDate] as? Date }

  /// true when another app changed it
  @discardableResult public func reload() -> Bool {
    let now = stamp
    guard now != seen || seen == nil else { return false }
    seen = now
    guard let s: SharedState = read("state.json"), s != state else { return false }
    state = s
    return true
  }
  /// read what is there now, change it, write it back, with the other apps kept out meanwhile
  public func update(_ change: (inout SharedState) -> Void) {
    let lock = open(folder.appending(path: "state.lock").path, O_CREAT | O_RDWR, 0o600)
    if lock >= 0 { flock(lock, LOCK_EX) }
    defer { if lock >= 0 { flock(lock, LOCK_UN); close(lock) } }
    reload()
    let before = state
    change(&state)
    if state != before { write(state, "state.json"); seen = stamp }
  }

  func local() -> LocalState { read("local-\(app).json") ?? LocalState() }
  func save(_ l: LocalState) { write(l, "local-\(app).json") }
  func lasts() -> [String: SavedLast] { read("lasts.json") ?? [:] }
  func save(_ l: [String: SavedLast]) { write(l, "lasts.json") }

  func contacts() -> [WireContact] { old.flatMap { read("oracles.json", in: $0) } ?? [] }
  func oldTopics() -> [WireTopic] { old.flatMap { read("rooms.json", in: $0) } ?? [] }
  /// keep a copy of a picture a person chose
  func keepPicture(_ from: URL, for id: ChatID) -> URL? {
    let dir = folder.appending(path: "pictures")
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let safe = id.replacingOccurrences(of: #"[^A-Za-z0-9_-]"#, with: "-", options: .regularExpression)
    let to = dir.appending(path: "\(safe)-\(Int(Date.now.timeIntervalSince1970)).\(from.pathExtension.isEmpty ? "png" : from.pathExtension)")
    return (try? FileManager.default.copyItem(at: from, to: to)) == nil ? nil : to
  }
  func picture(_ id: String) -> URL? {
    [old?.appending(path: "avatars"), icons].compactMap { $0 }.flatMap { dir in ["png", "jpg", "jpeg", "webp"].map { dir.appending(path: "\(id).\($0)") } }.first { FileManager.default.fileExists(atPath: $0.path) }
  }
  /// icons that came from purrbot, for a list this device made itself
  private var icons: URL { folder.appending(path: "icons") }
  func keepIcon(_ d: Data, for id: ChatID) {
    try? FileManager.default.createDirectory(at: icons, withIntermediateDirectories: true)
    // the name says png; what draws it looks at the bytes
    try? d.write(to: icons.appending(path: "\(id).png"), options: .atomic)
  }
}
