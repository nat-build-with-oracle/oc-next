import Foundation

// What a Mac's Oracle One and a device beside it say to each other: `Door` is the Mac's side, `FarReach` the device's.

/// One line of the stream POST /one/live. The first tells everything, each one after it only what has changed; one without anything says that
/// the line is alive
struct DoorNews: Codable, Sendable, Equatable {
  /// new ones and changed ones; what is not there any more; and in the first line all that there are
  var bodies: [Body]?
  var gone: [String]?
  var names: [String: String]?
  var kin: [Reading.Also]?
  var accounts: [AccountState]?
  /// an oracle's look, without the picture; and which picture it is (GET /one/face)
  var faces: [String: Face]?
  var pictures: [String: String]?
  /// those that can be woken or put to sleep
  var rest: [String]?
  var asks: [WireApproval]?
  /// what the list says of a chat, and what it does at this moment
  var lasts: [String: SavedLast]?
  var works: [String: DoorWork]?
  /// how far each chat was read, what is pinned, and where the person wrote last: the same on every device
  var marks: [String: String]?
  var pins: [String]?
  var talked: [String: Double]?
  /// what the person calls a work (Files.titles)
  var titles: [String: String]?
  /// whom the person wrote to last from one of the apps (Files.written)
  var written: [String: Double]?
  /// what was written down, by its id; who reads it ("": nobody); and the open issues, which only the Mac can ask for. The first line has all three, also when there
  /// is nothing in them: a Mac's app without them is older than notes are, and is told of none
  var notes: [String: Note]?
  var reader: String?
  var issues: IssueBook?
  /// Another number when something of the plugins is another one, for a device that shows them (`DoorKnown.plugins`): only then does it ask what (POST /one/plugins). An older Mac's app
  /// never says one. (Not `plugins`: a Lab of 29 Dec 2026 has a list there, and would lose the whole line over a number)
  var apps: Int?
  /// whose canvases there are, in a few words each. The first line has them, also when there are none: a Mac's app without them is older than canvases are, and is told of
  /// no deed. The rows are asked for when somebody looks (GET /one/canvas), a picture when it is on the screen
  var canvases: [String: SlateHead]?
  /// The chats that this Mac has open to friends (Share/Sharing.swift), all of them whenever one is another one. The first line has them, also when there are none: a Mac's app without them is
  /// older than that, and no chat can be shared through it
  var shares: [ShareNow]?
  /// what the oracles are after (Mission.swift). An older Mac's app tells of none
  var missions: [String: Mission]?
  var oldMissions: [String: [Mission]]?
  /// the first line
  var isAll: Bool?
}
struct DoorWork: Codable, Sendable, Equatable { var doing: Doing?; var since: Double? }
/// what the device knows already, so that only the rest is sent: session -> the time of the last line it has. every: it wants news no more often than that, in seconds.
/// plugins: it shows them
struct DoorKnown: Codable, Sendable { var lasts: [String: Double]; var every: Double?; var plugins: Bool? }
/// the end of a transcript. from: only what came after this message; same: nothing did
struct DoorTalk: Codable, Sendable { var same: Bool?; var etag: String?; var from: String?; var messages: [WireMessage]? }
/// files: as `/one/file` named them. anyway: let it sleep, also when something stops with it
struct DoorWords: Codable, Sendable { var id: String; var text: String?; var files: [String]?; var anyway: Bool? }
/// POST /one/end: servers of this one, by the ids that `/one/servers` gave them
struct DoorServers: Codable, Sendable { var id: String; var servers: [String] }
/// POST /one/restart. token: the name of one, never a key
struct DoorRestart: Codable, Sendable { var id: String; var token: String?; var words: String? }
/// menu: the question it answers. Another one may stand there when it arrives
struct DoorChoice: Codable, Sendable { var id: String; var menu: WireMenu; var option: Int?; var several: [Int]?; var text: String?; var cancel: Bool }
/// a new session: in which herdr session of which account, and in which of the folders that `/one/folders` told
/// way: with what. An older iPad does not say it: Claude Code
struct DoorOpen: Codable, Sendable { var account: String; var session: String; var folder: String; var way: String? }
struct DoorTake: Codable, Sendable { var pane: NewPane; var words: String }
struct DoorVerdict: Codable, Sendable { var id: String; var allow: Bool; var always: Bool; var reason: String? }
struct DoorStop: Codable, Sendable { var turn: String; var id: String? }
/// POST /one/sent: all pictures older than the last so many are offered to be cleared away, 0 for none
struct DoorKeeps: Codable, Sendable { var most: Int }
struct DoorIDs: Codable, Sendable { var ids: [String] }
/// POST /one/turns: who did how much between these two moments, seconds
struct DoorDay: Codable, Sendable { var ids: [String]; var from: Double; var to: Double }
struct DoorGather: Codable, Sendable { var ids: [String], name: String }
/// GET /one/canvas: all that lies on one, and the mark by which the news call it
struct DoorSlate: Codable, Sendable { var mark: String; var rows: [SlateRow] }
/// POST /one/canvas/put: a picture that `/one/file` took, onto this canvas ("": the person's own)
struct DoorPicture: Codable, Sendable { var of: String; var file: String; var thai: Bool }
/// something was read, pinned or written on the device
struct DoorDone: Codable, Sendable {
  var marks: [String: String]?
  /// pinned now, or no longer. Never the whole list: other pins may have come on the Mac meanwhile
  var pins: [String: Bool]?
  /// in which order they stand now, as far as they are known there. (An older Mac's app leaves them as they are)
  var order: [String]?
  var talked: [String: Double]?
  var titles: [String: String]?
  var written: [String: Double]?
  /// notes that were written, answered or given away there, and whom the person chose to read them. FarReach sends these on their own, and keeps them on the disk until then
  var notes: [Note]?
  var reader: String?
  /// what the person did on the canvases, one deed after the other. FarReach keeps these on the disk, too
  var deeds: [SlateDeed]?
  var isEmpty: Bool { marks == nil && pins == nil && order == nil && talked == nil && titles == nil && written == nil && notes == nil && reader == nil && deeds == nil }
  mutating func add(_ d: DoorDone) {
    if let m = d.marks { marks = (marks ?? [:]).merging(m) { $1 } }
    if let p = d.pins { pins = (pins ?? [:]).merging(p) { $1 } }
    if let o = d.order { order = o }
    if let t = d.titles { titles = (titles ?? [:]).merging(t) { $1 } }
    if let t = d.talked { talked = (talked ?? [:]).merging(t) { max($0, $1) } }
    if let w = d.written { written = (written ?? [:]).merging(w) { max($0, $1) } }
  }
}

/// GET /one/hello: who answers, and how the person has the app there. A new device starts the same way
public struct DoorHello: Codable, Sendable {
  public var app: String
  public var machine: String
  public var version: String?
  public var lang: String?
  public var tree: Bool?
  public var jobs: Bool?
  public init(app: String, machine: String, version: String? = nil, lang: String? = nil, tree: Bool? = nil, jobs: Bool? = nil) { (self.app, self.machine, self.version, self.lang, self.tree, self.jobs) = (app, machine, version, lang, tree, jobs) }
}
