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
  /// a value on one line: a string as it is, a number without ".0"
  public var line: String {
    switch self {
    case .string(let s): return s
    case .number(let n): return n == n.rounded() ? String(Int(n)) : String(n)
    case .bool(let b): return String(b)
    case .null: return ""
    case .array(let a): return a.map(\.line).joined(separator: ", ")
    case .object(let o): return o.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value.line)" }.joined(separator: "\n")
    }
  }
}

public struct WireImage: Decodable, Sendable, Equatable { public var src: String?; public var note: String? }
public struct WireBlock: Decodable, Sendable, Equatable {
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
public struct WireMessage: Decodable, Sendable, Equatable {
  public var role: String
  public var uuid: String?
  /// "<synthetic>": a line Claude Code wrote itself (a usage limit, a login error), not the model's answer
  public var model: String?
  /// ms since epoch; purrbot does not send it yet
  public var at: Double?
  public var blocks: [WireBlock]
}

/// one line of the POST /api/turn stream
public struct WireTurnEvent: Decodable, Sendable {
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
}

public struct TurnRequest: Encodable, Sendable {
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
public struct TurnFile: Encodable, Sendable { public var path: String; public var mediaType: String }

public struct WireSession: Decodable, Sendable {
  public var sessionId: String
  public var summary: String?
  public var customTitle: String?
  public var firstPrompt: String?
  public var cwd: String?
  public var gitBranch: String?
  public var lastModified: Double
  public var tag: String?
  public var title: String {
    let t = [customTitle, summary, firstPrompt].compactMap { $0 }.first { !$0.isEmpty } ?? ""
    return t.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
  }
}
public struct WireSessionState: Decodable, Sendable {
  public var session: String; public var state: String; public var title: String?; public var bot: String?; public var cwd: String?; public var pane: String?; public var hsession: String?
  /// ms since epoch when this state began; purrbot does not send it yet
  public var since: Double?
}
public struct WireAgent: Decodable, Sendable { public var sessionId: String?; public var pane: String?; public var hsession: String?; public var status: String?; public var title: String?; public var cwd: String?; public var workspace: String? }
public struct WireApproval: Decodable, Sendable { public var id: String; public var session: String?; public var cwd: String?; public var tool: String; public var input: JSON?; public var at: Double }
public struct WireWriter: Decodable, Sendable { public var by: String; public var pane: String?; public var hsession: String? }
public struct WireWriterAnswer: Decodable, Sendable { public var writer: WireWriter? }
public struct WireAskOption: Decodable, Sendable { public var n: Int; public var label: String; public var sub: String?; public var text: Bool? }
public struct WireMenu: Decodable, Sendable { public var question: [String]?; public var options: [WireAskOption] }
public struct WireAskAnswer: Decodable, Sendable { public var ask: WireMenu? }
public struct WireHealthCheck: Decodable, Sendable { public var key: String; public var level: String; public var text: String; public var vars: [String: String]? }
public struct WireHealth: Decodable, Sendable { public var level: String; public var checks: [WireHealthCheck] }
public struct WireStatus: Decodable, Sendable { public var kind: String?; public var status: String?; public var model: String? }
public struct WireModel: Decodable, Sendable { public var value: String; public var displayName: String?; public var description: String? }
public struct WireBot: Decodable, Sendable { public var id: String; public var name: String; public var title: String?; public var team: String?; public var chief: Bool?; public var model: String?; public var cwd: String?; public var mainSession: String? }
public struct WireTeam: Decodable, Sendable { public var id: String; public var name: String; public var kind: String?; public var bots: [WireBot]?; public var teams: [WireTeamBrief]? }
public struct WireTeamBrief: Decodable, Sendable { public var name: String?; public var brief: String? }
/// GET /api/workspaces gives counts, not bots
public struct WireTeamRow: Decodable, Sendable { public var id: String; public var name: String; public var kind: String?; public var bots: Int? }
public struct WireRoomMessage: Decodable, Sendable { public var id: String; public var at: Double; public var from: String; public var name: String; public var text: String; public var error: Bool? }
public struct WireRoom: Decodable, Sendable {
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
public struct WireLook: Decodable, Sendable { public var name: String?; public var color: String?; public var iconUrl: String? }
public struct WireInfo: Decodable, Sendable { public var machine: String?; public var version: String? }
public struct WireUpload: Decodable, Sendable { public var path: String; public var mediaType: String? }
/// one line of GET /api/events: a name and ids, never data
public struct WireEvent: Decodable, Sendable { public var type: String; public var ids: [String]?; public var id: String?; public var room: String? }
public struct WireError: Decodable, Sendable { public var error: String?; public var writer: WireWriter? }

/// one oracle of the live Oracle Chat's list (~/.config/oracle-chat/oracles.json, read only)
public struct WireContact: Decodable, Sendable { public var id: String; public var name: String; public var emoji: String?; public var color: String?; public var cwd: String; public var session: String?; public var blurb: String? }
/// one topic of the live Oracle Chat (rooms.json, read only)
public struct WireTopic: Decodable, Sendable { public var id: String; public var oracle: String; public var title: String; public var session: String?; public var at: Double? }
