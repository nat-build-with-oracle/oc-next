import Foundation

// Words that wait: written for somebody, and not sent yet. A note carries each (`Note.kept`), so all devices have the same box, and it is there after a new start. For every list of notes such a one is put
// away (`dropped`): it is no task, and nobody reads it but the person. They send it, or, where they said so, Oracle One of the Mac does, as soon as that one has nothing to do.

public struct KeptWords: Codable, Equatable, Sendable {
  /// for whom (`Body.spot`): it outlives a /clear
  public var to: String
  /// what lies with it, as `upload` called it
  public var files: [String]
  /// it goes by itself when that one is free
  public var whenFree: Bool?
  /// Oracle One began to send it then; and why it did not get there
  public var going: Double?, why: String?
  public init(to: String, files: [String] = [], whenFree: Bool? = nil) { (self.to, self.files, self.whenFree) = (to, files, whenFree) }
}
extension Note {
  public init(_ text: String, for k: KeptWords) { self.init(text, reads: false); (kept, state) = (k, .dropped) }
  /// several as one message, in the order in which they were written
  public static func joined(_ all: [Note]) -> (text: String, files: [String]) { (all.map(\.text).filter { $0 != "·" }.joined(separator: "\n\n"), all.flatMap { $0.kept?.files ?? [] }) }
}

#if os(macOS)
@MainActor public final class BoxPost {
  private let files: Files, reach: Reach, look: Double, calm: Double, T: (String, String) -> String
  private var loop: Task<Void, Never>?, since: [String: Double] = [:], busy: Set<String> = []
  /// calm: so long, in seconds, it has to have nothing to do: between two steps of a piece of work it looks free for a moment, too
  public init(files: Files, reach: Reach, look: Double = 3, calm: Double = 8, T: @escaping (String, String) -> String) { (self.files, self.reach, self.look, self.calm, self.T) = (files, reach, look, calm, T) }
  public func start() { loop?.cancel(); loop = Task { [weak self, look] in while !Task.isCancelled { self?.round(); try? await Task.sleep(for: .seconds(look)) } } }
  private func round() {
    let all = Dictionary(grouping: files.notes.values.filter { $0.kept?.whenFree == true && !$0.text.isEmpty }) { $0.kept!.to }
    since = since.filter { all[$0.key] != nil }
    guard !all.isEmpty, reach.board.looked != nil else { return }
    let bodies = reach.board.souls.flatMap(\.bodies)
    for (to, some) in all where !busy.contains(to) {
      // (the app was ended while it sent: nobody knows whether it got there, and nothing is said twice)
      if some.contains(where: { $0.kept?.going != nil }) { for n in some where n.kept?.going != nil { stops(n, T("อาจส่งไปแล้ว ดูในแชทก่อน", "It may have been sent. Look at the chat first")) }; continue }
      guard let b = bodies.first(where: { $0.spot == to && !$0.pane.isEmpty }), ["idle", "done"].contains(b.status) else { since[to] = nil; continue }
      let from = since[to] ?? Note.now
      since[to] = from
      guard Note.now - from >= calm * 1000 else { continue }
      busy.insert(to); since[to] = nil
      let mine = some.sorted { ($0.at, $0.id) < ($1.at, $1.id) }, one = Note.joined(mine)
      for n in mine { files.note(n.id) { $0.kept?.going = Note.now } }
      Task {
        do { try await reach.type(one.text, files: one.files, into: b.id); for n in mine { files.note(n.id) { $0.kept = nil } } } catch { for n in mine { stops(n, String(error.localizedDescription.prefix(200))) } }
        busy.remove(to)
      }
    }
  }
  private func stops(_ n: Note, _ why: String) { files.note(n.id) { $0.kept?.going = nil; $0.kept?.whenFree = nil; $0.kept?.why = why } }
}
#endif
