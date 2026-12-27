import Foundation

// The shapes every app draws. No JSON here: Wire.swift holds what purrbot sends, Transcript.swift turns it into these.

/// "solis" an oracle · "solis~k3x9" a topic with it · "b:<team>/<bot>" a team's bot · "g:<room>" a group ·
/// "s:<session>" any agent session that runs on this Mac
public typealias ChatID = String

public enum ChatKind: String, Codable, Sendable { case oracle, topic, bot, group, session }

/// how someone looks: a picture when there is one, else the emoji on the colour
public struct Face: Hashable, Codable, Sendable {
  public var emoji: String
  /// "#C9A227"
  public var color: String
  public var image: URL?
  public init(emoji: String, color: String, image: URL? = nil) { self.emoji = emoji; self.color = color; self.image = image }
}

/// what a running turn does at this moment
public struct Doing: Codable, Equatable, Sendable {
  public enum Kind: String, Codable, Sendable { case think, write, tool }
  public var kind: Kind
  /// the tool's name (Bash, Read, Edit, mcp__x__y)
  public var tool: String?
  /// one short line: the command, the file, the search words
  public var detail: String?
  public init(_ kind: Kind, tool: String? = nil, detail: String? = nil) { self.kind = kind; self.tool = tool; self.detail = detail }
}

public enum ChatState: Equatable, Sendable {
  /// it waits for a person: an approval or a menu
  case needsYou
  /// its last turn gave no answer (a limit, a login)
  case failed
  case working(Doing, since: Date)
  /// a herdr pane holds it and it is idle
  case awake
  /// nothing runs; it wakes when a message comes
  case asleep
  public var isWorking: Bool { if case .working = self { return true }; return false }
}

public enum Author: String, Codable, Sendable {
  /// the person
  case me
  case oracle
  /// a line of the system: a summary of the older part, "you stopped this"
  case note
}

public struct LastLine: Codable, Equatable, Sendable {
  public var id: String
  public var author: Author
  /// in a group: who
  public var name: String?
  public var text: String
  public var failed: Bool
  public init(id: String, author: Author, name: String? = nil, text: String, failed: Bool = false) {
    self.id = id; self.author = author; self.name = name; self.text = text; self.failed = failed
  }
}

public struct Member: Identifiable, Hashable, Sendable {
  public var id: String
  public var name: String
  public var face: Face
  public init(id: String, name: String, face: Face) { self.id = id; self.name = name; self.face = face }
}

/// where a session runs
public struct Place: Equatable, Sendable {
  public var cwd: String
  public var branch: String?
  /// the herdr pane that holds it, "wT2:p1"
  public var pane: String?
  public var hsession: String?
  /// "demo-co/solis-oracle"
  public var folder: String {
    let parts = cwd.split(separator: "/").map(String.init)
    if let i = parts.firstIndex(of: "github.com"), parts.count > i + 2 { return parts[(i + 1)...min(i + 2, parts.count - 1)].joined(separator: "/") }
    return parts.suffix(2).joined(separator: "/")
  }
  public init(cwd: String, branch: String? = nil, pane: String? = nil, hsession: String? = nil) { self.cwd = cwd; self.branch = branch; self.pane = pane; self.hsession = hsession }
}

/// one line of a list: everything a row needs, nothing it has to ask for
public struct Chat: Identifiable, Equatable, Sendable {
  public var id: ChatID
  public var kind: ChatKind
  public var name: String
  /// a topic: its oracle's id
  public var parent: ChatID?
  public var face: Face
  /// what this oracle does, one line
  public var about: String?
  /// a group's oracles
  public var members: [Member] = []
  public var state: ChatState = .asleep
  public var last: LastLine?
  /// last activity
  public var at: Date?
  /// when the person wrote there last; other agents write to an oracle, too. Only where rows are read (`readsRows`)
  public var hand: Date?
  /// the same, without words that went to several chats at once
  public var direct: Date?
  /// the oracle's answer to that (or the person's own words, without an answer yet): what a chat was about for the person
  public var answer: LastLine?
  public var unread = false
  /// how many answers came since it was read (at least 1 when unread)
  public var news = 0
  /// words typed and not sent yet, when the chat is not open
  public var draft: String?
  public var pinned = false
  public var muted = false
  /// messages waiting in line
  public var queued = 0
  /// what waits for a person; the first one can be answered from the list
  public var asks: [Ask] = []
  /// the purrbot session behind it (nil: it starts with the first message)
  public var session: String?
  public var place: Place?
  /// a team's bot: the team's id, and whether it leads
  public var team: String?
  /// its name in purrbot's teams, "b:<team>/<bot>": it can take tasks and sit in groups. An oracle that is also in a
  /// team keeps its own id and has this too, so it is one chat and not two
  public var bot: ChatID?
  public var leads = false
  public init(id: ChatID, kind: ChatKind, name: String, parent: ChatID? = nil, face: Face, about: String? = nil) {
    self.id = id; self.kind = kind; self.name = name; self.parent = parent; self.face = face; self.about = about
  }
  public var needsYou: Bool { state == .needsYou || !asks.isEmpty }
}

public struct Team: Identifiable, Equatable, Sendable {
  public var id: String
  public var name: String
  public var brief: String?
  /// chat ids, the lead first
  public var bots: [ChatID]
  public init(id: String, name: String, brief: String? = nil, bots: [ChatID]) { self.id = id; self.name = name; self.brief = brief; self.bots = bots }
}
