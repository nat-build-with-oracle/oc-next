import Foundation
import Observation

/// a message being answered: shown above the text field, and sent as a Markdown quote
public struct Quote: Equatable, Sendable {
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

  public var draft = "" { didSet { if draft != oldValue { changed?() } } }
  public var files: [Attachment] = []
  public var quote: Quote?

  @ObservationIgnored var changed: (() -> Void)?
  @ObservationIgnored var all: [Message] = []
  @ObservationIgnored var pending: [Message] = []
  @ObservationIgnored var window = 60 { didSet { if window < oldValue { from = nil } } }
  /// the first message on the screen
  @ObservationIgnored private var from: String?
  @ObservationIgnored var etag: String?
  @ObservationIgnored var took: [String: TimeInterval] = [:]
  @ObservationIgnored var seen: [String: Date] = [:]
  /// typed into a pane and not answered yet: it counts as working until the pane says so itself
  @ObservationIgnored var expecting: Date?
  /// when the transcript last had something new
  @ObservationIgnored var grew: Date?
  /// the transcript's last message while it is shown as the live answer of a followed turn: not also as a finished one
  @ObservationIgnored var liveFrom: String?
  @ObservationIgnored var syncing = false
  @ObservationIgnored var again = false

  init(id: ChatID) { self.id = id }

  public var isBusy: Bool { turn != nil }
  /// Stop works for every answer purrbot runs as a chat turn, whoever started it: this app, another one, a group's round.
  /// Not for an answer made in a pane: purrbot cannot stop that one.
  public var canStop: Bool { turn.map { $0.own || $0.stopBy != nil } ?? false }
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
    if let liveFrom, turn != nil, out.last?.id == liveFrom { out.removeLast() }
    for i in out.indices {
      if out[i].took == nil { out[i].took = took[out[i].id] }
      if out[i].at == nil { out[i].at = seen[out[i].id] }
    }
    out += pending
    if out != messages { messages = out }
    if hasOlder != (first > 0) { hasOlder = first > 0 }
  }
  /// messages on their way that the transcript has by now. True when it found some
  func settle() -> Bool {
    guard !pending.isEmpty else { return false }
    let mine = all.suffix(40).filter { $0.author == .me }, before = pending.count
    pending.removeAll { p in
      guard p.author == .me, !p.text.isEmpty else { return false }
      // one that counts as not sent may have arrived after all: the line broke, or the app was closed. The same words said
      // earlier are no proof, so it has to be a message from then on (the two clocks may differ by a minute); where
      // purrbot gives no time, one of the last three
      let known = p.delivery != .notSent ? mine : mine.enumerated().filter { i, m in m.at.map { $0 >= (p.at ?? .distantPast) - 60 } ?? (i >= mine.count - 3) }.map(\.element)
      let words = Self.norm(p.text)
      return known.contains { Self.norm($0.text).contains(words) }
    }
    return pending.count != before
  }
  static func norm(_ s: String) -> String { s.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ") }
}
