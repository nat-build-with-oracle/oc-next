import Foundation

// What purrbot sends and takes (server/models/*.ts in purrbot). Every field that may be missing is optional.

public enum JSON: Codable, Sendable, Equatable {
  case string(String), number(Double), bool(Bool), object([String: JSON]), array([JSON]), null
  public init(from d: Decoder) throws {
    let c = try d.singleValueContainer()
    if c.decodeNil() { self = .null }
    else if let v = try? c.decode(String.self) { self = .string(v) }
    else if let v = try? c.decode(Bool.self) { self = .bool(v) }
    else if let v = try? c.decode(Double.self) { self = .number(v) }
    else if let v = try? c.decode([String: JSON].self) { self = .object(v) }
    else { self = .array(try c.decode([JSON].self)) }
  }
  public func encode(to e: Encoder) throws {
    var c = e.singleValueContainer()
    switch self {
    case .string(let v): try c.encode(v)
    case .number(let v): try c.encode(v)
    case .bool(let v): try c.encode(v)
    case .object(let v): try c.encode(v)
    case .array(let v): try c.encode(v)
    case .null: try c.encodeNil()
    }
  }
  public subscript(key: String) -> JSON? { if case .object(let o) = self { return o[key] }; return nil }
  public var string: String? { if case .string(let s) = self { return s }; return nil }
  public var array: [JSON]? { if case .array(let a) = self { return a }; return nil }
  /// all of it, for reading: a string as it is, a number without ".0", each field on a line of its own
  public var line: String {
    switch self {
    case .string(let s): return s
    // any size of number: 1e300 is no Int
    case .number(let n): return Int(exactly: n).map(String.init) ?? (n == n.rounded() && abs(n) < 1e21 ? String(format: "%.0f", n) : String(n))
    case .bool(let b): return String(b)
    case .null: return ""
    case .array(let a): return a.map(\.said).joined(separator: ", ")
    case .object(let o): return o.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value.said)" }.joined(separator: "\n")
    }
  }
  /// beside a name or in a list: what is empty says so, and what has fields of its own stands further in
  private var said: String {
    switch self {
    case .null: return "null"
    case .string(let s) where s.isEmpty: return "\"\""
    case .array(let a) where a.isEmpty: return "[]"
    case .object(let o) where o.isEmpty: return "{}"
    case .object: return "\n" + line.split(separator: "\n", omittingEmptySubsequences: false).map { "  " + $0 }.joined(separator: "\n")
    default: return line
    }
  }
}

public struct WireImage: Codable, Sendable, Equatable { public var src: String?; public var note: String? }
public struct WireBlock: Codable, Sendable, Equatable {
  public var type: String?
  public var text: String?
  public var id: String?
  public var name: String?
  public var input: JSON?
  public var toolUseId: String?
  public var isError: Bool?
  public var images: [WireImage]?
  public var src: String?
}
public struct WireMessage: Codable, Sendable, Equatable {
  public var role: String
  public var uuid: String?
  /// "<synthetic>": a line Claude Code wrote itself (a usage limit, a login error), not the model's answer
  public var model: String?
  /// how hard it thought: low, medium, high, xhigh, max
  public var effort: String?
  /// ms since epoch; purrbot does not send it yet
  public var at: Double?
  public var blocks: [WireBlock]
  /// somebody stopped it (omp writes that beside the answer itself). Only for whoever reads the line (Reading.messages)
  var isStopped = false
  private enum CodingKeys: String, CodingKey { case role, uuid, model, effort, at, blocks }
}

/// one line of the POST /api/turn stream
public struct WireTurnEvent: Codable, Sendable {
  public var type: String
  public var text: String?
  public var sessionId: String?
  public var model: String?
  public var phase: String?
  public var tool: String?
  public var id: String?
  public var input: JSON?
  public var allow: Bool?
  public var blocks: [WireBlock]?
  public var subtype: String?
  public var isError: Bool?
  public var ms: Double?
  public var message: String?
  /// as in WireError, when the turn is handed on by a Mac
  public var was: Int?
}

public struct TurnRequest: Codable, Sendable {
  public var prompt: String
  public var cwd: String
  public var sessionId: String?
  public var workspace: String?
  public var bot: String?
  public var model: String?
  public var engine: String?
  public var attachments: [TurnFile]?
  public var turnId: String
  public var origin = "human"
  public var via = "oc-next"
  public var queuedAt: Double?
}
public struct TurnFile: Codable, Sendable { public var path: String; public var mediaType: String }

public struct WireSession: Codable, Sendable {
  public var sessionId: String
  public var summary: String?
  public var customTitle: String?
  public var firstPrompt: String?
  public var cwd: String?
  public var gitBranch: String?
  public var lastModified: Double
  /// ms since epoch: its first line
  public var createdAt: Double?
  /// bytes of its transcript
  public var fileSize: Double?
  public var tag: String?
  public var title: String {
    let t = [customTitle, summary, firstPrompt].compactMap { $0 }.first { !$0.isEmpty } ?? ""
    return t.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
  }
}
extension WireSession {
  /// The words purrbot begins a session with that it opens for a task or for a group's round (its server/workspaces/rooms.ts). It names
  /// such a session itself only when the turn has ended well, and forgets it with the task or the group
  private func begins(_ with: String, _ then: String) -> String? { [firstPrompt, summary].lazy.compactMap { $0 }.first { $0.hasPrefix(with) && $0.contains(then) } }
  /// the id of the task it was opened for
  var task: String? { begins("Task from ", "(purrbot task ").flatMap { t in t.range(of: "(purrbot task ").map { String(t[$0.upperBound...].prefix { $0 != ")" }) } } }
  /// no chat of its own
  var isErrand: Bool { begins("Task from ", "(purrbot task ") != nil || begins("You are ", " in the purrbot room \"") != nil }
}
public struct WireSessionState: Decodable, Sendable {
  public var session: String; public var state: String; public var title: String?; public var bot: String?; public var cwd: String?; public var pane: String?; public var hsession: String?
  /// ms since epoch when this state began; purrbot does not send it yet
  public var since: Double?
}
public struct WireAgent: Decodable, Sendable { public var sessionId: String?; public var pane: String?; public var hsession: String?; public var status: String?; public var title: String?; public var cwd: String?; public var workspace: String? }
public struct WireApproval: Codable, Equatable, Sendable { public var id: String; public var session: String?; public var cwd: String?; public var tool: String; public var input: JSON?; public var at: Double }
public struct WireWriter: Decodable, Sendable { public var by: String; public var pane: String?; public var hsession: String? }
public struct WireWriterAnswer: Decodable, Sendable { public var writer: WireWriter? }
/// on: a box to tick, and whether it is
public struct WireAskOption: Codable, Equatable, Sendable { public var n: Int; public var label: String; public var sub: String?; public var text: Bool?; public var on: Bool? }
public struct WireMenu: Codable, Equatable, Sendable {
  public var question: [String]?
  public var options: [WireAskOption]
  /// seconds until Claude Code answers it with a no by itself
  public var left: Int?
  /// one may tick more than one of them
  public var takesSeveral: Bool { options.contains { $0.on != nil } }
  /// the same question, whatever is ticked by now, and wherever its lines break
  public func asks(_ m: WireMenu?) -> Bool {
    // (words of one's own are typed into their choice, and an answered question gets a tick: it is the same one)
    func words(_ m: WireMenu) -> String { ((m.question ?? []) + m.options.map { "\($0.n)\($0.text == true ? "" : $0.label)" }).joined().filter { !$0.isWhitespace && $0 != "✓" } }
    return m.map { $0.options.map(\.n) == options.map(\.n) && words($0) == words(self) } ?? false
  }
  /// Some questions count down to a no of their own, in a line that is another one every second: "⚠ Claude Code will automatically block this
  /// request in 1:52, to avoid holding up an unattended session". It is no part of what is asked: with it, no answer would ever be for the
  /// question that stands there now. So the time is told apart. Words we do not know stay, without their time.
  /// quoted: this line is a command's or a file's, and nothing in it is taken away
  static func clock(_ lines: [String], quoted: (Int) -> Bool = { _ in false }) -> (lines: [String], left: Int?) {
    guard let at = lines.indices.last(where: { !quoted($0) && lines[$0].hasPrefix("⚠") }) else { return (lines, nil) }
    let known = /⚠ ?Claude Code will automatically \w+ this \w+ in (\d+):(\d\d), to avoid holding up an unattended session\.?/
    var out = lines
    // on a narrow terminal it takes several lines
    for end in at..<min(lines.count, at + 6) where !quoted(end) {
      guard let m = lines[at...end].joined(separator: " ").wholeMatch(of: known) else { continue }
      out.removeSubrange(at...end)
      return (out, (Int(m.1) ?? 0) * 60 + (Int(m.2) ?? 0))
    }
    for i in at..<lines.count where !quoted(i) { out[i] = out[i].replacing(/\b\d+:\d\d\b/, with: "…") }
    return (out, nil)
  }
}
public struct WireAskAnswer: Codable, Sendable { public var ask: WireMenu? }
public struct WireHealthCheck: Decodable, Sendable { public var key: String; public var level: String; public var text: String; public var vars: [String: String]? }
public struct WireHealth: Decodable, Sendable { public var level: String; public var checks: [WireHealthCheck] }
public struct WireStatus: Decodable, Sendable { public var kind: String?; public var status: String?; public var model: String? }
public struct WireModel: Decodable, Sendable { public var value: String; public var displayName: String?; public var description: String? }
public struct WireBot: Codable, Sendable { public var id: String; public var name: String; public var title: String?; public var team: String?; public var chief: Bool?; public var model: String?; public var cwd: String?; public var mainSession: String? }
public struct WireTeam: Codable, Sendable { public var id: String; public var name: String; public var kind: String?; public var bots: [WireBot]?; public var teams: [WireTeamBrief]? }
public struct WireTeamBrief: Codable, Sendable { public var name: String?; public var brief: String? }
/// GET /api/workspaces gives counts, not bots
public struct WireTeamRow: Decodable, Sendable { public var id: String; public var name: String; public var kind: String?; public var bots: Int? }
public struct WireRoomMessage: Codable, Sendable { public var id: String; public var at: Double; public var from: String; public var name: String; public var text: String; public var error: Bool? }
public struct WireRoom: Codable, Sendable {
  public var id: String; public var name: String; public var workspace: String; public var members: [String]
  public var sessions: [String: String]?; public var busy: String?; public var createdAt: Double
  public var messages: [WireRoomMessage]?; public var last: WireRoomMessage?
}
public struct WireTask: Decodable, Sendable {
  public var id: String; public var title: String; public var detail: String?; public var workspace: String; public var bot: String
  public var status: String; public var by: String?; public var result: String?; public var sessionId: String?
  public var createdAt: Double; public var finishedAt: Double?
}
/// what purrbot shows for the bot of a folder
public struct WireLook: Codable, Sendable { public var name: String?; public var color: String?; public var iconUrl: String? }
public struct WireInfo: Decodable, Sendable { public var machine: String?; public var version: String? }
public struct WireUpload: Codable, Sendable { public var path: String; public var mediaType: String? }
/// one line of GET /api/events: a name and ids, never data
public struct WireEvent: Decodable, Sendable { public var type: String; public var ids: [String]?; public var id: String?; public var room: String? }
/// was: the number it had where it went wrong, when somebody else hands it on (Door). (purrbot has a `status` of its own there, a word)
public struct WireError: Decodable, Sendable { public var error: String?; public var writer: WireWriter?; public var was: Int? }

/// one oracle of the live Oracle Chat's list (~/.config/oracle-chat/oracles.json, read only)
public struct WireContact: Decodable, Sendable { public var id: String; public var name: String; public var emoji: String?; public var color: String?; public var cwd: String; public var session: String?; public var blurb: String? }
/// one topic of the live Oracle Chat (rooms.json, read only)
public struct WireTopic: Decodable, Sendable { public var id: String; public var oracle: String; public var title: String; public var session: String?; public var at: Double? }
