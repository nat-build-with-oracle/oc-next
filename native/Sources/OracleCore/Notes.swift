import Foundation

// Notes: something the person or an oracle writes down in a second, and what became of it. They lie in notes.json beside the other shared files; Oracle One, Oracle Desk and
// every device have the same ones. An oracle the person chose (the reader) goes through those that wait, and makes each an issue or a task, joins it to an issue that is
// there, or asks back. The words of the note itself are never changed by it.

public struct Note: Codable, Identifiable, Equatable, Sendable {
  public enum State: String, Codable, Sendable {
    /// nobody has read it; the reader is at it; it asks the person something; it would open an issue others can see, and the person has to say yes first
    case waiting, reading, asking, proposed
    /// a task, or an issue (`issue` is set); done; thrown away
    case open, done, dropped
  }
  /// what the person wants of it, until Oracle One of the Mac has done it: `approve` a proposal, `undo` what the reader made (its issue is closed, and it waits again)
  public enum Wish: String, Codable, Sendable { case approve, undo }
  public var id: String
  /// as it was written
  public var text: String
  /// who wrote it: "" the person, else the id of an oracle ("demo-co/solis-oracle")
  public var by = ""
  /// ms since epoch, as all times here
  public var at: Double
  /// the last change: of two versions the later one counts
  public var changed: Double
  /// false: a task at once, no AI reads it
  public var reads = true
  public var state = State.waiting
  /// what the reader calls it; nil: its own words
  public var title: String?
  /// "owner/repo#12", when it is an issue
  public var issue: String?
  /// the note was added to an issue that was there before
  public var joined: Bool?
  /// what the reader asks, and what one may press; and what the person answered
  public var question: String?, choices: [String]?, answer: String?
  /// an issue in a repository that others can see: where, and its text. Its title is `title`
  public var repo: String?, body: String?
  /// whom it was given to: the place (`Body.spot`), which outlives a /clear; or a chat
  public var given: String?
  public var wish: Wish?
  /// it has a worktree of its own, or will have (Splitter.swift)
  public var split: Split?
  /// it waits in the box of somebody, and is no task (Box.swift)
  public var kept: KeptWords?
  public init(_ text: String, by: String = "", reads: Bool = true) {
    (id, self.text, self.by, self.reads) = (UUID().uuidString.lowercased(), text, by, reads)
    at = Note.now
    changed = at
    state = reads ? .waiting : .open
  }
  public static var now: Double { (Date.now.timeIntervalSince1970 * 1000).rounded() }
  public var isOpen: Bool { state != .done && state != .dropped }
  /// it stands under "just written": the reader is not through with it
  public var isNew: Bool { [.waiting, .reading, .asking, .proposed].contains(state) }
  /// nothing in it is longer than somebody could mean
  var isFine: Bool { !id.isEmpty && id.count <= 40 && !text.isEmpty && text.utf8.count <= 20_000 && (body?.utf8.count ?? 0) <= 60_000 && (title?.count ?? 0) <= 300 && (choices?.count ?? 0) <= 6 }
  static func merge(_ a: [String: Note], _ b: [Note]) -> [String: Note] { b.reduce(into: a) { if $1.isFine, $1.changed > $0[$1.id]?.changed ?? 0 { $0[$1.id] = $1 } } }
  /// what is done or dropped is kept for thirty days
  static func fresh(_ all: [String: Note]) -> [String: Note] { all.filter { $0.value.isOpen || $0.value.kept != nil || $0.value.changed > now - 30 * 86_400_000 } }
}

/// an open issue of a repository some oracle lives in, as GitHub tells it to the Mac
public struct Issue: Codable, Identifiable, Equatable, Sendable {
  /// "owner/repo#12"
  public var id: String
  public var title: String
  public var url: String
  public var at: Double
  /// a pull request that names it is open
  public var hasPR: Bool?
  // What the board is made of (Column). Any of it may be missing: an older app asked for less
  public var pr: Int?
  public var labels: [String]?
  /// who is assigned; and the oracle that said it took it (Cards.swift)
  public var who: [String]?, taker: String?
  /// why it waits for a person
  public var why: String?
  /// sub-issues that are done, and all of them
  public var sub: [Int]?
  public var changed: Double?, closed: Double?
  /// nil: nobody knows, and then it counts as private
  public var isPrivate: Bool?
  /// a card command changed it here at this time: GitHub's search tells it a little later
  public var told: Double?
  public var repo: String { String(id.split(separator: "#").first ?? "") }
  public init(id: String, title: String, url: String, at: Double, hasPR: Bool? = nil) { (self.id, self.title, self.url, self.at, self.hasPR) = (id, title, url, at, hasPR) }
}

/// Where something stands on the board. It follows from what is true, and nobody keeps it by hand
public enum Column: String, CaseIterable, Codable, Sendable { case waiting, todo, doing, review, done }
extension Issue {
  public static let waits = ["waiting", "approval"], doing = "doing"
  func has(_ label: String) -> Bool { labels?.contains { $0.lowercased() == label } == true }
  public var column: Column { closed != nil ? .done : Self.waits.contains(where: has) ? .waiting : hasPR == true ? .review : has(Self.doing) || who?.isEmpty == false ? .doing : .todo }
}

/// notes.json. reader: whom the notes are read by, the id of an oracle; nil: nobody yet
struct NoteBook: Codable, Equatable { var notes: [String: Note] = [:]; var reader: String? }
/// issues.json, written by Oracle One of the Mac, and by a card command for its one issue. closed: those of the last seven days, apart from the open ones because an older app
/// takes all of `issues` for open. at: when GitHub was asked; trouble: why it did not answer
public struct IssueBook: Codable, Equatable, Sendable { public var issues: [Issue] = []; public var closed: [Issue]?; public var at: Double = 0; public var trouble: String?; public init() {} }
