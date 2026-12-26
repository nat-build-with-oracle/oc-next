import OracleCore
import SwiftUI

/// how much of a request a card shows
public enum Asked {
  /// a card shows this many lines of a part; more is read in the sheet
  public static let limit = 7
  static func lines(_ text: String) -> Int { text.split(separator: "\n", omittingEmptySubsequences: false).reduce(0) { $0 + max(1, Int((Double($1.count) / 34).rounded(.up))) } }
  /// how many lines a card leaves out of this part; 0 = the card shows all of it, whatever the text size
  public static func hidden(_ p: AskPart) -> Int { let n = lines(p.text); return n > limit + 1 ? n - limit : 0 }
  /// a question that is a whole plan: a card may show its beginning only, with a way to open the rest
  public static func isLong(question q: String) -> Bool { let t = q.trimmingCharacters(in: .whitespacesAndNewlines); return t.count > 420 || t.split(separator: "\n").count > 8 }
  /// some part does not fit on a card: it has to be read to its end first
  public static func isLong(_ a: Ask) -> Bool { if case .menu(let q, _) = a.kind { return isLong(question: q) }; return a.parts.contains { hidden($0) > 0 } }
  /// a part as it is shown: a file without the folder, which the card names already
  @MainActor public static func text(_ p: AskPart, in folder: String?) -> String { p.kind == .file ? Say.path(p.text, in: folder) : p.text }
}

/// Nothing is allowed half read, and no plan is agreed to by its first lines. A request that a card can only show in part must
/// be read to its end; only then may it get a yes, wherever its buttons are and whatever key is pressed. All looks ask this
/// one place.
@MainActor @Observable public final class AskGate {
  public static let shared = AskGate()
  private var read: Set<String> = []
  /// the sheet with a whole request lies over the chat: no key answers the card under it
  public internal(set) var isReading = false
  public func mayAllow(_ a: Ask) -> Bool { read.contains(a.id) || !Asked.isLong(a) }
  /// it was opened, or its end was on the screen
  public func finished(_ a: Ask) { if !read.contains(a.id) { read.insert(a.id) } }
}

extension Ask {
  /// where it happens. In a group or a task that is not the chat's own folder
  public func place(in c: Chat) -> Place? { cwd.flatMap { $0 == c.place?.cwd ? nil : Place(cwd: $0) } ?? c.place }
}
