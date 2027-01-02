import Foundation

// What an open chat, its cards and its tasks are made of.

// ── a conversation ──

public struct Attachment: Identifiable, Hashable, Codable, Sendable {
  public var id: String
  public var name: String
  /// purrbot's staged path; empty while it uploads
  public var path: String
  public var mediaType: String
  /// what this Mac can show: the original file, or a picture out of the transcript
  public var local: URL?
  public var isImage: Bool { mediaType.hasPrefix("image/") }
  public init(id: String = UUID().uuidString, name: String, path: String, mediaType: String, local: URL? = nil) {
    self.id = id; self.name = name; self.path = path; self.mediaType = mediaType; self.local = local
  }
}

/// one thing an oracle did on the way to its answer
public struct Step: Identifiable, Equatable, Sendable {
  public enum Kind: String, Sendable { case think, say, tool }
  /// denied: it never ran, because somebody or a rule did not allow it
  public enum State: String, Sendable { case running, ok, failed, denied }
  public var id: String
  /// say: words it wrote between two tools, not the final answer
  public var kind: Kind
  public var tool: String?
  /// one short line, as in Doing
  public var detail: String?
  /// a tool: everything it was given, as text (cut)
  public var input: String?
  /// think and say: the words; a tool: what came back (cut)
  public var text: String?
  /// the pictures that came back, by where they stand in the transcript: fetched when somebody looks at them
  public var pictures: [Attachment] = []
  public var state: State
  public init(id: String, kind: Kind, tool: String? = nil, detail: String? = nil, text: String? = nil, state: State = .ok) {
    self.id = id; self.kind = kind; self.tool = tool; self.detail = detail; self.text = text; self.state = state
  }
}

/// What one does now, in short, for a place with room for a few words: the tool and the file, never a command, for one may have a key in it and the screen may be shown to others
public struct Glance: Codable, Equatable, Sendable {
  public var doing: Doing
  /// of its own plan: so many are done, of so many
  public var done: Int?, of: Int?
  public init(_ d: Doing, done: Int? = nil, of: Int? = nil) {
    let hasFile = ["Read", "Edit", "MultiEdit", "NotebookEdit", "Write"].contains(d.tool ?? "")
    let name = hasFile ? d.detail.map { PluginText.short(($0 as NSString).lastPathComponent, most: 28) } : nil
    (doing, self.done, self.of) = (Doing(d.kind, tool: d.tool, detail: name), done, of)
  }
  /// the last thing in a talk that goes on
  public init?(_ all: [Message]) {
    guard let m = all.last else { return nil }
    let plan = all.last { !$0.plan.isEmpty }?.plan ?? [], done = plan.count { $0.state == .done }
    let s = m.steps.last, isTool = m.author == .oracle && s?.kind == .tool && s?.state == .running
    let d = isTool ? Doing(.tool, tool: s?.tool, detail: s?.detail) : Doing(m.author == .oracle && !m.text.isEmpty ? .write : .think)
    self.init(d, done: plan.isEmpty ? nil : done, of: plan.isEmpty ? nil : plan.count)
  }
}
/// one line of the oracle's own plan (its to-do list)
public struct Todo: Identifiable, Equatable, Sendable {
  public enum State: String, Sendable { case todo, doing, done }
  public var id: String
  public var text: String
  public var state: State
  public init(id: String, text: String, state: State) { self.id = id; self.text = text; self.state = state }
}

public enum FailKind: String, Sendable { case limit, login, model, stopped, offline, other }
/// why a turn gave no answer; the kit has words and a fix for each kind
public struct Failure: Equatable, Sendable {
  public var kind: FailKind
  /// what the engine said, as it said it
  public var detail: String
  /// a limit: when it opens again, as the engine wrote it ("Dec 26 at 2am")
  public var resets: String?
  public init(kind: FailKind, detail: String, resets: String? = nil) { self.kind = kind; self.detail = detail; self.resets = resets }
}

extension [Step] {
  /// the same when nothing runs any more
  var over: [Step] { contains { $0.state == .running } ? map { var s = $0; if s.state == .running { s.state = .ok }; return s } : self }
}

/// one finished bubble
public struct Message: Identifiable, Equatable, Sendable {
  public enum Delivery: String, Sendable { case sent, sending, notSent }
  public var id: String
  public var author: Author
  /// in a group: who
  public var name: String?
  /// Markdown
  public var text: String
  public var at: Date?
  /// an oracle's: when it wrote its last words. `at` is when it began, and hours may lie between them
  public var said: Date?
  public var files: [Attachment] = []
  /// an oracle's message: what it did first
  public var steps: [Step] = []
  /// how long the turn took, when known
  public var took: TimeInterval?
  public var plan: [Todo] = []
  public var failure: Failure?
  public var delivery: Delivery = .sent
  public init(id: String, author: Author, name: String? = nil, text: String, at: Date? = nil) { self.id = id; self.author = author; self.name = name; self.text = text; self.at = at }
}

/// the answer being made now
public struct LiveTurn: Identifiable, Equatable, Sendable {
  public var id: String
  public var since: Date
  public var doing: Doing
  /// the answer so far (Markdown)
  public var text = ""
  public var steps: [Step] = []
  public var plan: [Todo] = []
  /// true: this app started it, so its text streams. false: followed through the transcript
  public var own: Bool
  /// the session purrbot can stop a followed turn by (another app's turn, a group's round); nil: unknown, or a pane holds it
  public var stopBy: String?
  /// in a group: who answers
  public var name: String?
  public init(id: String, since: Date, doing: Doing, own: Bool) { self.id = id; self.since = since; self.doing = doing; self.own = own }
}

/// a message in line: it goes out by itself when the oracle is free
public struct Queued: Identifiable, Equatable, Codable, Sendable {
  public var id: String
  public var text: String
  public var files: [Attachment]
  public var at: Date
  /// the newest own message that was there when this one went out (Conversation.after)
  var after: String?
  public init(id: String = UUID().uuidString, text: String, files: [Attachment], at: Date = Date()) { self.id = id; self.text = text; self.files = files; self.at = at }
}

public struct AskOption: Identifiable, Equatable, Sendable {
  public var id: Int
  public var label: String
  public var sub: String?
  /// this choice takes words
  public var takesText: Bool
  /// a box to tick, one of several: whether it is ticked in the terminal. nil: the choice is the answer
  public var isOn: Bool?
  public init(id: Int, label: String, sub: String? = nil, takesText: Bool = false, isOn: Bool? = nil) { self.id = id; self.label = label; self.sub = sub; self.takesText = takesText; self.isOn = isOn }
}

/// one part of what a tool wants to do, as a person reads it
public struct AskPart: Identifiable, Equatable, Sendable {
  public enum Kind: Sendable {
    /// the command, the address, or everything a tool we do not know was given
    case main
    /// the file it is about, with its whole path
    case file
    /// a change: the words before and after it; words that go without new ones; all of a new file
    case before, after, removed, content
    /// what else was set, as "name: value" lines
    case more
  }
  public var id: Int
  public var kind: Kind
  public var text: String
  public init(id: Int, kind: Kind, text: String) { self.id = id; self.kind = kind; self.text = text }
}

/// something waits for a person
public struct Ask: Identifiable, Equatable, Sendable {
  public enum Kind: Equatable, Sendable {
    /// a tool call that waits for Allow or Deny. whole: `detail` shows all there is, so it may be allowed from the list
    case approval(tool: String, detail: String, input: String, whole: Bool)
    /// a menu its herdr pane stopped at
    case menu(question: String, options: [AskOption])
  }
  public var id: String
  public var kind: Kind
  public var at: Date
  /// an approval, taken apart for reading. What a card does not show of these has to be opened before it may be allowed.
  /// Left out are only a command's own description and time limit, and known switches that are off
  public var parts: [AskPart]
  /// the purrbot session it waits in ("": one so new that it has no id yet), and the folder it works in
  public var session = ""
  public var cwd: String?
  /// nobody has answered by then: Claude Code says no by itself
  public var until: Date?
  /// the request in purrbot that takes the answer. nil: a menu on a terminal's screen
  public var request: String?
  /// it came up in a group's round: the name of the oracle that asks
  public var from: String?
  /// it came up in a task: the task's title
  public var job: String?
  public init(id: String, kind: Kind, at: Date, parts: [AskPart] = []) { self.id = id; self.kind = kind; self.at = at; self.parts = parts }
  public var isApproval: Bool { if case .approval = kind { return true }; return false }
  /// its short line says all there is: it may be allowed wherever that line stands, and there the line is never cut
  public var isWhole: Bool { if case .approval(_, _, _, true) = kind { return true }; return false }
}

public enum AskAnswer: Equatable, Sendable {
  case allow
  /// allow this tool for the rest of the session
  case allowAlways
  case deny(reason: String?)
  case choose(Int, text: String?)
  /// a question with boxes: those that shall be ticked, and the words for the one that takes some
  case several([Int], text: String?)
  case cancel
  /// something happens because of it
  public var isYes: Bool { switch self { case .allow, .allowAlways, .choose, .several: true; case .deny, .cancel: false } }
}

// ── around a conversation ──

public struct Health: Equatable, Sendable {
  public var level: String
  /// 0...1
  public var context: Double?
  public var used: Int?
  public var window: Int?
  public var limit: String?
  public var login: String?
  public var model: String?
  public init(level: String, context: Double? = nil, used: Int? = nil, window: Int? = nil, limit: String? = nil, login: String? = nil, model: String? = nil) {
    self.level = level; self.context = context; self.used = used; self.window = window; self.limit = limit; self.login = login; self.model = model
  }
}

public struct ModelChoice: Identifiable, Hashable, Sendable {
  public var id: String
  public var name: String
  public var about: String?
  public init(id: String, name: String, about: String? = nil) { self.id = id; self.name = name; self.about = about }
}

public struct Job: Identifiable, Equatable, Sendable {
  public enum State: String, Sendable, CaseIterable { case todo, doing, done, failed }
  public var id: String
  public var title: String
  public var detail: String
  public var state: State
  /// a chat id: "b:<team>/<bot>"
  public var bot: ChatID
  public var by: String?
  public var result: String?
  public var session: String?
  public var created: Date
  public var ended: Date?
  /// a running task stops by its session (store.stop(job)); known a moment after it starts
  public var canStop: Bool { state == .doing && session != nil }
  public init(id: String, title: String, detail: String, state: State, bot: ChatID, by: String? = nil, result: String? = nil, session: String? = nil, created: Date, ended: Date? = nil) {
    self.id = id; self.title = title; self.detail = detail; self.state = state; self.bot = bot; self.by = by; self.result = result; self.session = session; self.created = created; self.ended = ended
  }
}

public enum Connection: Equatable, Sendable {
  case connecting
  case online
  /// what the last try said
  case offline(String)
  public var isOnline: Bool { self == .online }
  public var isOff: Bool { if case .offline = self { true } else { false } }
}
