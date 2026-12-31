import Foundation
import Observation

/// a message being answered: shown above the text field, and sent as a Markdown quote
public struct Quote: Codable, Equatable, Sendable {
  public var name: String
  public var text: String
  public init(name: String, text: String) { self.name = name; self.text = text }
}

/// one open chat: what its screen shows. The store fills it; the text field writes `draft`, `files` and `quote`.
@MainActor @Observable public final class Conversation: Identifiable {
  public enum Phase: Equatable { case loading, ready, failed(String) }
  public let id: ChatID
  public internal(set) var phase: Phase = .loading
  /// finished messages, oldest first, then the ones on their way
  public internal(set) var messages: [Message] = []
  public internal(set) var hasOlder = false
  /// the answer being made now
  public internal(set) var turn: LiveTurn?
  /// waiting in line: it goes out by itself when the oracle is free
  public internal(set) var queue: [Queued] = []
  /// the first message that came since this chat was last read: the "new" line goes above it
  public internal(set) var newFrom: String?
  /// one line above the text field when something could not be done, in purrbot's words
  public var problem: String?

  // who changes the message after Send takes the wish to send back: else half a sentence would go out as soon as a photo is up
  public var draft = "" { didSet { if draft != oldValue { sendsWhenUp = false; changed?() } } }
  public var files: [Attachment] = [] { didSet { if files.map(\.id) != oldValue.map(\.id) { sendsWhenUp = false }; if files != oldValue { changed?() } } }
  public var quote: Quote? { didSet { if quote != oldValue { changed?() } } }

  @ObservationIgnored var changed: (() -> Void)?
  @ObservationIgnored var all: [Message] = []
  @ObservationIgnored var pending: [Message] = []
  /// the newest own message that was here when one went out: only a later one can be that one
  @ObservationIgnored var after: [String: String] = [:]
  /// what Claude Code answered by itself (/context, /cost, /help), under the message it came after. It is no answer in the
  /// transcript, and of /help not even the question is there: kept here as long as the app runs
  @ObservationIgnored var asides: [String: [Message]] = [:]
  /// the files of own messages as they were picked: in the transcript a picture has no name, and a PDF is only a word
  @ObservationIgnored var sent: [String: [Attachment]] = [:]
  @ObservationIgnored var window = 60 { didSet { if window < oldValue { from = nil } } }
  /// the first message on the screen
  @ObservationIgnored private var from: String?
  @ObservationIgnored var etag: String?
  @ObservationIgnored var took: [String: TimeInterval] = [:]
  @ObservationIgnored var seen: [String: Date] = [:]
  /// its line is not tried before that, for as long as `problem` stands there
  @ObservationIgnored var rests = Date.distantPast
  /// typed into a pane and not answered yet: it counts as working until the pane says so itself
  @ObservationIgnored var expecting: Date?
  /// when the transcript last had something new
  @ObservationIgnored var grew: Date?
  /// its session works, or waits for a person: a tool without a result has not run yet
  @ObservationIgnored var goesOn = false
  /// the transcript's last message while it is shown as the live answer of a followed turn: not also as a finished one
  @ObservationIgnored var liveFrom: String?
  @ObservationIgnored var syncing = false
  /// the line was away since the last look: nobody knows when the new messages were said
  @ObservationIgnored var missed = false
  @ObservationIgnored var again = false
  /// in a group: who answers now, and how long the talk was then
  @ObservationIgnored var speaks: (who: String, from: Int)?
  /// The speaker a person stopped. One who speaks in a group for the first time has no known session for a moment: purrbot is told of
  /// the Stop as soon as there is one. Until that speaker has ended there is nothing more to stop
  struct Cut { var who: String; var from: Int; var told: Date? }
  var cut: Cut?

  init(id: ChatID) { self.id = id }

  public var isBusy: Bool { turn != nil }
  /// the last thing in the transcript is that somebody stopped it
  var isStopped: Bool { all.last.map { $0.author == .note && $0.text == "stopped" } == true }
  /// Stop works for every answer purrbot runs as a chat turn, whoever started it: this app, another one, a group's round.
  /// Not for an answer made in a pane: purrbot cannot stop that one.
  public var canStop: Bool { cut == nil && turn.map { $0.own || $0.stopBy != nil || id.hasPrefix("g:") } == true }
  public var isEmpty: Bool { phase == .ready && messages.isEmpty && turn == nil && queue.isEmpty }
  public var canSend: Bool { !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !files.isEmpty }
  /// a file of the next message is still on its way to purrbot
  public var isUploading: Bool { files.contains { $0.path.isEmpty } }
  /// the person pressed Return while a file was uploading: the message goes out by itself when all files are there
  public internal(set) var sendsWhenUp = false

  /// what is on the screen, from everything known
  func show() {
    // the window grows at its lower end. If its first message went with every new one, the words would move under the eyes of
    // somebody who reads further up. Opening the chat again cuts it back.
    if let from, let i = all.firstIndex(where: { $0.id == from }), all.count - i <= 600 { window = max(window, all.count - i) }
    let first = max(0, all.count - window)
    from = all.indices.contains(first) ? all[first].id : nil
    var out = Array(all[first...])
    if !goesOn, let i = out.indices.last { out[i].steps = out[i].steps.over }
    if let liveFrom, turn != nil, out.last?.id == liveFrom { out.removeLast() }
    for i in out.indices {
      if out[i].took == nil { out[i].took = took[out[i].id] }
      if out[i].at == nil { out[i].at = seen[out[i].id] }
      if let f = sent[out[i].id] { out[i].files = f }
    }
    // (the transcript was only slow, and has the answer after all)
    if !asides.isEmpty { asides = asides.filter { _, v in !all.suffix(8).contains { $0.author == .oracle && $0.text == v.last?.text } } }
    if !asides.isEmpty { out = (first == 0 ? asides[""] ?? [] : []) + out.flatMap { [$0] + (asides[$0.id] ?? []) } }
    out += pending
    if out != messages { messages = out }
    if hasOlder != (first > 0) { hasOlder = first > 0 }
  }
  /// messages on their way that the transcript has by now. True when it found some
  @discardableResult func settle() -> Bool {
    guard !pending.isEmpty else { return false }
    let mine = all.suffix(40).filter { $0.author == .me }, before = pending.count
    pending.removeAll { p in
      guard p.author == .me, let m = arrived(p, in: mine) else { return false }
      if !p.files.isEmpty { sent[m.id, default: []] += p.files }
      after[p.id] = nil
      return true
    }
    return pending.count != before
  }
  /// one that counts as not sent may be there after all: the line broke, or the app was closed. The same words said earlier
  /// are no proof, so it has to be a message from then on.
  private func arrived(_ p: Message, in mine: [Message]) -> Message? {
    let words = Self.norm(p.text)
    func same(_ m: Message) -> Bool { words.isEmpty ? !m.files.isEmpty : Self.norm(m.text).contains(words) }
    if let last = after[p.id] { return mine[(mine.lastIndex { $0.id == last }.map { $0 + 1 } ?? 0)...].first(where: same) }
    // from before the app was opened: by the time (the two clocks may differ by a minute), and where purrbot gives none,
    // one of the last three
    return mine.enumerated().last { i, m in (m.at.map { $0 >= (p.at ?? .distantPast) - 60 } ?? (i >= mine.count - 3)) && same(m) }?.element
  }
  /// `a` was this chat until now, as a running session's own row. whole: its transcript is the one of this chat too
  func take(from a: Conversation, whole: Bool) {
    // A row whose session went to somebody else's work (a task, a group): what waits there was meant for that work. It goes back into the
    // text field, for the person to decide; nothing goes out into another talk by itself. (A bot's older id is the same talk)
    let same = whole || !a.id.hasPrefix("s:")
    let back = same ? [] : a.pending.filter { $0.author == .me && $0.delivery != .sent }.map { ($0.text, $0.files) } + a.queue.map { ($0.text, $0.files) }
    var words = a.draft
    // two quotes: the second stands before its own words, as it would have been sent
    if quote == nil { quote = a.quote } else if let q = a.quote, !words.isEmpty { words = q.text.split(separator: "\n", omittingEmptySubsequences: false).prefix(6).map { "> \($0)" }.joined(separator: "\n") + "\n\n" + words }
    draft = ([draft] + back.map(\.0) + [words]).filter { !$0.isEmpty }.joined(separator: "\n\n")
    files += back.flatMap(\.1) + a.files
    problem = problem ?? a.problem
    if same { queue += a.queue; pending += a.pending; after.merge(a.after) { $1 } }
    // (a card in a list makes a conversation that nobody has read)
    if whole, a.phase == .ready {
      (phase, all, etag, window, from, missed) = (a.phase, a.all, a.etag, a.window, a.from, a.missed)
      (turn, expecting, grew, goesOn, liveFrom, newFrom) = (a.turn, a.expecting, a.grew, a.goesOn, a.liveFrom, a.newFrom)
      took.merge(a.took) { $1 }; seen.merge(a.seen) { $1 }; sent.merge(a.sent) { $1 }; asides.merge(a.asides) { $1 }
    }
    show()
  }
  static func norm(_ s: String) -> String { s.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ") }
}
