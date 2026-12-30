import Foundation
import ImageIO
import Observation
import UniformTypeIdentifiers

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
  /// tasks, and speakers' messages in a group, that a person stopped here: purrbot calls such a one failed
  public var stopped: [String] = []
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
    stopped = (try? c.decode([String].self, forKey: .stopped)) ?? []
  }
}

/// what a list needs of a transcript, kept so a start does not read them all again. ids: the newest answers, oldest first
public struct SavedLast: Codable, Equatable, Sendable {
  public var modified: Double
  public var last: LastLine
  public var ids: [String]?
  /// when the person wrote there last, ms, and the oracle's answer to it. What other agents write does not count
  public var hand: Double?
  public var reply: String?
  /// that answer in one line, or the person's own words while there is none
  public var answer: LastLine?
  /// the same as `hand`, without words that went to several chats at once
  public var direct: Double?
  /// when the newest message was written, ms. The file's own time also moves when nobody says anything
  public var at: Double?
  /// 3: an app that knows all of these has read it
  public var v: Int?
}
/// what purrbot's lists said last. A device that made its own list opens with it, at once and also when the computer is away
struct Known: Codable { var sessions: [WireSession]; var teams: [WireTeam]; var rooms: [WireRoom]; var looks: [String: WireLook] }
/// left: messages that went out of the line and are not known to have arrived. files, quotes: what lies in a text field beside its words.
/// said: the answers so far to a request that asks several things
struct LocalState: Codable { var said: [String: [String]]?; var queue: [ChatID: [Queued]] = [:]; var drafts: [ChatID: String] = [:]; var left: [ChatID: [Queued]]?; var files: [ChatID: [Attachment]]?; var quotes: [ChatID: Quote]? }

/// A view that reads `state` (the order of the pins, a chosen model, an own look) hears when it changes
@Observable public final class Files: @unchecked Sendable {
  public let folder: URL
  let app: String
  /// the live Oracle Chat's folder: its oracles, topics and pictures (nil in a demo)
  let old: URL?
  @ObservationIgnored private var seen: Date?
  @ObservationIgnored private var knownBefore = Data()
  @ObservationIgnored private var avatars: [String: URL] = [:]
  @ObservationIgnored private var looked = Date.distantPast
  /// chat -> the address its icon came from
  @ObservationIgnored private lazy var icons: [ChatID: String] = read("icons.json") ?? [:]
  public private(set) var state = SharedState()
  /// Oracle One: when the person last wrote in a place or opened it, ms. By place and not by session: after a /clear another session goes on
  /// in the same pane, and to the person that is the same chat
  public private(set) var talked: [String: Double] = [:]
  /// something was changed here, not read from the disk (FarReach tells the Mac)
  @ObservationIgnored var onChange: ((_ old: SharedState, _ new: SharedState) -> Void)?
  @ObservationIgnored var onTalk: (([String: Double]) -> Void)?
  /// Oracle Desk: when the person last wrote to somebody from one of the apps, ms, by place as in `talked`. What is typed in a terminal is not in it, nor what went to
  /// several at once
  public private(set) var written: [String: Double] = [:]
  @ObservationIgnored private var writtenAt: Date?
  /// every time of the last three days at which the person wrote to somebody, ms, by place, the oldest first: who is talked to a lot (Talks.swift)
  public private(set) var talks: [String: [Double]] = [:]
  @ObservationIgnored private var talksAt: Date?
  @ObservationIgnored var onWrote: (([String: Double]) -> Void)?
  /// Oracle Desk: what the person calls the work of an owner of repositories; owners with one name are one work. "": its own name again. In a file of its own,
  /// because an older app that writes state.json would drop what it does not know
  public private(set) var titles: [String: String] = [:]
  @ObservationIgnored private var titled: Date?
  @ObservationIgnored var onTitle: (([String: String]) -> Void)?
  /// what was written down, by its id, and which oracle reads it (Notes.swift); and the open issues, as Oracle One of the Mac last heard of them
  public private(set) var notes: [String: Note] = [:]
  public private(set) var reader: String?
  public private(set) var issues = IssueBook()
  @ObservationIgnored private var notedAt: Date?
  @ObservationIgnored private var issuedAt: Date?
  /// changed here, not told by the other side. nil reader: not changed; "": nobody
  @ObservationIgnored var onNote: (([Note], _ reader: String?) -> Void)?
  /// what lies on the canvases, by SlateRow.key (Slate/Slate.swift). On a device: of those that somebody looked at
  public private(set) var slates: [String: SlateRow] = [:] { didSet { head() } }
  /// whose canvases there are, each in a few words
  public private(set) var slateHeads: [String: SlateHead] = [:]
  @ObservationIgnored private var slatedAt: Date?
  /// on a device: the heads as the Mac tells them, and how each canvas stood when its rows were read
  @ObservationIgnored private var toldHeads: [String: SlateHead]?
  @ObservationIgnored private var readMarks: [String: String] = [:]
  /// on a device: counts the lines to the Mac. What did not come over the last one is asked for again
  public private(set) var slateLine = 0
  /// something the person did there, on this device
  @ObservationIgnored var onDeed: ((SlateDeed) -> Void)?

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
    talked = read("talked.json") ?? [:]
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
  private var stamp: Date? { stamp("state.json") }
  private func stamp(_ name: String) -> Date? { (try? FileManager.default.attributesOfItem(atPath: folder.appending(path: name).path))?[.modificationDate] as? Date }
  private func rereadTitles() {
    let now = stamp("works.json")
    guard now != titled else { return }
    titled = now
    if let t: [String: String] = read("works.json"), t != titles { titles = t }
  }
  private func rereadNotes() {
    let now = stamp("notes.json"), issued = stamp("issues.json")
    if now != notedAt { notedAt = now; if let b: NoteBook = read("notes.json"), b != NoteBook(notes: notes, reader: reader) { (notes, reader) = (b.notes, b.reader) } }
    if issued != issuedAt { issuedAt = issued; if let i: IssueBook = read("issues.json"), i != issues { issues = i } }
  }
  /// New notes and changed ones: the later version of each counts. told: they come from the other side, which knows them already
  public func note(_ new: [Note], told: Bool = false) { book(told: told, new) { $0.notes = Note.merge($0.notes, new) } }
  /// one is changed, and its time with it. false: it is not there
  @discardableResult public func note(_ id: String, _ change: (inout Note) -> Void) -> Bool {
    reload()
    guard var n = notes[id] else { return false }
    let was = n
    change(&n)
    guard n != was else { return true }
    n.changed = max(Note.now, was.changed + 1)
    note([n])
    return true
  }
  /// which oracle reads them; nil: nobody
  public func reads(_ soul: String?, told: Bool = false) { book(told: told, reader: soul ?? "") { $0.reader = soul?.isEmpty == false ? soul : nil } }
  private func book(told: Bool, _ new: [Note] = [], reader said: String? = nil, _ change: (inout NoteBook) -> Void) {
    alone {
      rereadNotes()
      let was = NoteBook(notes: notes, reader: reader)
      var b = was
      change(&b)
      b.notes = Note.fresh(b.notes)
      guard b != was else { return }
      (notes, reader) = (b.notes, b.reader)
      write(b, "notes.json")
      notedAt = stamp("notes.json")
      if !told { onNote?(new.filter { b.notes[$0.id] == $0 }, said) }
    }
  }
  // ── canvases ──
  private func rereadSlates() {
    let now = stamp("canvases.json")
    guard now != slatedAt else { return }
    slatedAt = now
    if let b: SlateBook = read("canvases.json"), b.rows != slates { slates = b.rows }
  }
  /// New rows and changed ones. Of what the oracle said and of what the person did the later one counts, each by itself
  public func slate(_ new: [SlateRow]) { alone { rereadSlates(); keepSlates(Slate.tidy(Slate.merge(slates, new))) } }
  private func keepSlates(_ next: [String: SlateRow]) {
    guard next != slates else { return }
    slates = next
    var b = SlateBook()
    b.rows = next
    write(b, "canvases.json")
    slatedAt = stamp("canvases.json")
  }
  /// the person takes one, says something, takes a row down, has seen it. false: it is not there
  @discardableResult public func slate(_ d: SlateDeed) -> Bool {
    // (on a device a row that was taken down is not here any more, and may be wished back)
    guard let was = slates[d.row]?.mine ?? (slates[d.row] == nil ? nil : SlateMine()) else { onDeed?(d); return false }
    guard slate(d.row, { m in if let r = slates[d.row] { m = d.done(to: r) } }) else { return false }
    if (slates[d.row]?.mine ?? SlateMine()) != was { onDeed?(d) }
    return true
  }
  /// the person's part of a row is changed. false: it is not there
  @discardableResult public func slate(_ key: String, _ change: (inout SlateMine) -> Void) -> Bool {
    var isThere = true
    alone {
      rereadSlates()
      guard var r = slates[key] else { isThere = false; return }
      var m = r.mine ?? SlateMine()
      let was = m
      change(&m)
      guard m != was else { return }
      m.touched = max(Note.now, was.touched + 1)
      r.mine = m
      keepSlates(Slate.tidy(Slate.merge(slates, [r])))
    }
    return isThere
  }
  private func head() {
    var all = Slate.heads(slates.values)
    // (rows that are read count, for what was done here is in them; of the others the Mac's word)
    if let toldHeads { all = toldHeads.reduce(into: [:]) { out, h in out[h.key] = isRead(h.key) ? all[h.key] : h.value } }
    if all != slateHeads { slateHeads = all }
  }
  /// on a device: the rows of this canvas are here, as they lie on the Mac now
  func isRead(_ of: String) -> Bool { toldHeads?[of]?.mark.map { readMarks[of] == $0 } ?? false }
  /// On a device: what the Mac says of the canvases. One that is not among them is gone. isNew: the line began with it
  func tell(_ heads: [String: SlateHead], isNew: Bool) {
    toldHeads = heads
    alone { rereadSlates(); keepSlates(slates.filter { heads[$0.value.of] != nil }) }
    head()
    if isNew { slateLine += 1 }
  }
  /// On a device: a canvas as the Mac has it, whatever stood here. again: what was done here and the Mac does not know yet
  func take(_ rows: [SlateRow], of: String, mark: String, again: [SlateDeed]) {
    readMarks[of] = mark
    alone {
      rereadSlates()
      var next = slates.filter { $0.value.of != of }
      for r in rows where r.of == of { next[r.key] = r }
      for d in again { if var r = next[d.row] { r.mine = d.done(to: r); next[d.row] = r } }
      keepSlates(next)
    }
    head()
  }
  #if os(macOS)
  @ObservationIgnored private var vain: [String: String] = [:]
  @ObservationIgnored private var isLooking = false
  /// what the oracles of this Mac put into their folders since the last look. Beside the screen's own work
  @MainActor public func lookForSlates() async {
    guard !isLooking else { return }
    isLooking = true
    defer { isLooking = false }
    let root = SlateFolder.root(self), pictures = SlatePictures.folder(self), known = slates, was = vain
    guard !known.isEmpty || FileManager.default.fileExists(atPath: root.path) else { return }
    let (new, vain) = await Task.detached(priority: .utility) { var v = was; return (SlateFolder.look(root, known: known, pictures: pictures, vain: &v), v) }.value
    self.vain = vain
    if !new.isEmpty { slate(new) }
  }
  /// one row that a command has laid down at `at`: it is read at once, and what is wrong with it is told
  @MainActor public func takeSlate(_ at: URL, id: String, of: String, chat: String?) async throws -> SlateRow {
    rereadSlates()
    let known = slates, pictures = SlatePictures.folder(self), home = SlateFolder.root(self).appending(path: of), key = SlateRow.key(of, id)
    let r = try await Task.detached(priority: .userInitiated) { try SlateFolder.read(at, id: id, of: of, was: known[key], among: Array(known.values), lines: SlateFolder.lines(home) { $0.hasPrefix(id) }, pictures: pictures, strict: true, chat: chat) }.value
    // (two may have come at the same moment)
    if let why = Slate.no(r, among: Array(slates.values)) { throw SlateNo(why) }
    // (it is a row from now on, and no look at the folders finds it half there)
    let to = home.appending(path: id)
    if at.lastPathComponent != id, (try? FileManager.default.moveItem(at: at, to: to)) == nil { throw SlateNo("the disk did not take it") }
    slate([r])
    return slates[key] ?? r
  }
  #endif
  /// Pictures of the person's own, onto their canvas or an oracle's: that one gets them in its chat
  @MainActor public func putSlate(_ files: [URL], on of: String, thai: Bool) async throws -> SlateRow {
    let pictures = SlatePictures.folder(self), id = Slate.fresh()
    var r = SlateRow(id: id, of: of)
    r.things = try await Task.detached(priority: .userInitiated) {
      try files.prefix(Slate.things).enumerated().map { i, u in
        var t = SlateThing(id: id + SlateRow.letter(i))
        let v = try SlatePictures.take(try SlateGiven.picture(u), in: pictures)
        (t.sum, t.w, t.h) = (v.sum, v.w, v.h)
        return t
      }
    }.value
    r.isMine = true
    if !of.isEmpty { var m = SlateMine(); (m.owed, m.touched) = (r.things.map { SlateOwed(words: SlateSays.puts($0, thai: thai), sum: $0.sum) }, Note.now); r.mine = m }
    slate([r])
    return r
  }
  public func sweepSlates() { let all = Array(slates.values), f = SlatePictures.folder(self); Task.detached(priority: .background) { SlatePictures.sweep(all, in: f) } }
  public func issue(_ i: IssueBook) { issue { $0 = i } }
  /// what is there now is changed: Oracle One and Oracle Desk of this Mac both write it
  public func issue(_ change: (inout IssueBook) -> Void) {
    alone {
      rereadNotes()
      var b = issues
      change(&b)
      guard b != issues else { return }
      issues = b
      write(b, "issues.json")
      issuedAt = stamp("issues.json")
    }
  }
  private func rereadWritten() {
    let now = stamp("written.json")
    readTalks()
    guard now != writtenAt else { return }
    writtenAt = now
    if let w: [String: Double] = read("written.json"), w != written { written = w }
  }
  private func readTalks() {
    let t = stamp("talks.json")
    if t != talksAt { talksAt = t; if let all: [String: [Double]] = read("talks.json"), all != talks { talks = all } }
  }
  /// what is there now is read, changed and written back, with the other apps kept out meanwhile
  private func alone(_ change: () -> Void) {
    let lock = open(folder.appending(path: "state.lock").path, O_CREAT | O_RDWR, 0o600)
    if lock >= 0 { flock(lock, LOCK_EX) }
    defer { if lock >= 0 { flock(lock, LOCK_UN); close(lock) } }
    change()
  }
  /// Only what is new, by owner: other names may have come from elsewhere meanwhile. told: it comes from the other side, which knows it already
  public func title(_ new: [String: String], told: Bool = false) {
    alone {
      rereadTitles()
      let new = new.filter { !$0.key.isEmpty && $0.key.count <= 100 && $0.value.count <= 60 && titles[$0.key] ?? "" != $0.value }
      guard !new.isEmpty, titles.count + new.count <= 500 else { return }
      titles.merge(new) { $1 }
      write(titles, "works.json")
      titled = stamp("works.json")
      if !told { onTitle?(new) }
    }
  }
  /// the person wrote to this one, or answered it, from this app
  public func wrote(to b: Body) { wrote([b.spot: Date.now.timeIntervalSince1970 * 1000]) }
  /// the later time counts. told: as above
  func wrote(_ now: [String: Double], told: Bool = false) {
    alone {
      rereadWritten()
      let new = now.filter { $0.value > written[$0.key] ?? 0 }
      guard !new.isEmpty else { return }
      written = Self.latest(written.merging(new) { $1 })
      write(written, "written.json")
      writtenAt = stamp("written.json")
      talks = Talks.adding(new, to: talks)
      write(talks, "talks.json")
      talksAt = stamp("talks.json")
      if !told { onWrote?(new) }
    }
  }
  /// for a check: written so many times, an hour apart, the last time so many days ago
  public func pretends(_ spot: String, _ n: Int, daysAgo: Double) { let at = Date.now.timeIntervalSince1970 * 1000 - daysAgo * Talks.day - 1000; talks[spot] = (0..<n).reversed().map { at - Double($0) * 3_600_000 } }
  /// as if nothing had been said: it is no longer one that is talked to a lot
  public func forgetsTalks(_ spot: String) { alone { rereadWritten(); talks[spot] = nil; write(talks, "talks.json"); talksAt = stamp("talks.json") } }
  /// what lies months back is of no use
  private static func latest(_ all: [String: Double]) -> [String: Double] {
    guard all.count > 300 else { return all }
    let old = all.values.sorted()[all.count - 300]
    return all.filter { $0.value >= old }
  }

  /// true when another app changed it
  @discardableResult public func reload() -> Bool {
    rereadTitles()
    rereadWritten()
    rereadNotes()
    rereadSlates()
    let now = stamp
    guard now != seen || seen == nil else { return false }
    seen = now
    guard let s: SharedState = read("state.json"), s != state else { return false }
    state = s
    return true
  }
  /// read what is there now, change it, write it back, with the other apps kept out meanwhile
  public func update(_ change: (inout SharedState) -> Void) {
    alone {
      reload()
      var next = state
      change(&next)
      // nobody is told of a change that is none: a read chat is marked as read every few seconds
      guard next != state else { return }
      let old = state
      state = next
      write(next, "state.json")
      seen = stamp
      onChange?(old, next)
    }
  }
  /// the later time counts. told: it comes from the other side, which knows it already
  public func talk(_ now: [String: Double], told: Bool = false) {
    let new = now.filter { $0.value > talked[$0.key] ?? 0 }
    guard !new.isEmpty else { return }
    talked = Self.latest(talked.merging(new) { $1 })
    write(talked, "talked.json")
    if !told { onTalk?(new) }
  }

  func local() -> LocalState { read("local-\(app).json") ?? LocalState() }
  func save(_ l: LocalState) { write(l, "local-\(app).json") }
  func lasts() -> [String: SavedLast] { read("lasts.json") ?? [:] }
  func save(_ l: [String: SavedLast]) { write(l, "lasts.json") }

  func known() -> Known? { read("known.json") }
  func save(_ k: Known) {
    let e = JSONEncoder()
    e.outputFormatting = [.sortedKeys]
    guard let d = try? e.encode(k), d != knownBefore else { return }
    knownBefore = d
    write(k, "known.json")
  }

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
  /// a chat's picture. Every row of every list asks for one, so the disk is not asked each time
  func picture(_ id: String) -> URL? {
    if let old, Date.now.timeIntervalSince(looked) > 60 {
      looked = .now
      let all = (try? FileManager.default.contentsOfDirectory(at: old.appending(path: "avatars"), includingPropertiesForKeys: nil)) ?? []
      avatars = Dictionary(all.filter { ["png", "jpg", "jpeg", "webp"].contains($0.pathExtension) }.map { ($0.deletingPathExtension().lastPathComponent, $0) }, uniquingKeysWith: { a, b in a.pathExtension == "png" ? a : b })
    }
    return avatars[id] ?? icons[id].map { iconFile(id, $0) }
  }

  // ── icons that came from purrbot, for a list this device made itself ──
  /// Its address carries a picture's version: the same address is the same picture, and it is fetched once, not at every
  /// start. One that is gone from the disk is fetched again.
  func hasIcon(_ id: ChatID, from: String) -> Bool { icons[id] == from && FileManager.default.fileExists(atPath: iconFile(id, from).path) }
  func keepIcon(_ d: Data, for id: ChatID, from: String) {
    let had = icons[id].map { iconFile(id, $0) }, to = iconFile(id, from)
    try? FileManager.default.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true)
    guard (try? d.write(to: to, options: .atomic)) != nil else { return }
    icons[id] = from
    write(icons, "icons.json")
    if let had, had != to { try? FileManager.default.removeItem(at: had) }
  }
  private func iconFile(_ id: ChatID, _ from: String) -> URL { folder.appending(path: "icons/\(id)-\(People.sum(from)).png") }
  /// some oracles have a picture of megabytes; a face is never drawn larger than this
  static func small(_ d: Data) -> Data? {
    let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 512]
    let out = NSMutableData()
    guard let from = CGImageSourceCreateWithData(d as CFData, nil), let img = CGImageSourceCreateThumbnailAtIndex(from, 0, options as CFDictionary),
      let to = CGImageDestinationCreateWithData(out, UTType.png.identifier as CFString, 1, nil) else { return nil }
    CGImageDestinationAddImage(to, img, nil)
    return CGImageDestinationFinalize(to) ? out as Data : nil
  }
}
