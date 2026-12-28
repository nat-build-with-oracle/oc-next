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

  // ── a question with boxes: what is ticked on its card, wherever that stands, and the words of one's own. Nothing of it is sent yet ──
  private var ticks: [String: Set<Int>] = [:]
  public var own: [String: String] = [:]
  public func ticked(_ a: Ask) -> Set<Int> { ticks[a.id] ?? Set(a.boxes.filter { $0.isOn == true }.map(\.id)) }
  public func tick(_ n: Int, _ a: Ask) { ticks[a.id] = ticked(a).symmetricDifference([n]) }
  private func words(_ a: Ask) -> String { (own[a.id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
  /// what goes out: nil while nothing is ticked, or while the box for words has none
  public func several(_ a: Ask) -> AskAnswer? {
    let all = ticked(a), takes = a.boxes.first { $0.takesText }?.id
    guard !all.isEmpty, takes.map({ !all.contains($0) || !words(a).isEmpty }) ?? true else { return nil }
    return .several(all.sorted(), text: takes.map { all.contains($0) } == true ? words(a) : nil)
  }
}

extension AskOption {
  /// as a person reads it: a terminal's own words for "none of these" are English, wherever it stands
  @MainActor public var words: String { takesText && label.lowercased().hasPrefix("type something") ? L("อย่างอื่น พิมพ์เอง", "Something else, in your own words") : label }
}
extension Ask {
  /// the choices, when several of them may be ticked
  public var boxes: [AskOption] { if case .menu(_, let o) = kind, o.contains(where: { $0.isOn != nil }) { return o }; return [] }
  /// where it happens. In a group or a task that is not the chat's own folder
  public func place(in c: Chat) -> Place? { cwd.flatMap { $0 == c.place?.cwd ? nil : Place(cwd: $0) } ?? c.place }
}

/// Some questions answer themselves with a no when nobody does: how long there is still time
public struct AskClock: View {
  let ask: Ask
  public init(_ ask: Ask) { self.ask = ask }
  @Environment(\.colorScheme) private var scheme
  // orange alone is too pale for words on a light card
  private var ink: Color { scheme == .dark ? .orange : Color(red: 0.58, green: 0.32, blue: 0) }
  public var body: some View {
    if let end = ask.until {
      TimelineView(.periodic(from: end, by: 1)) { t in
        let left = Int(end.timeIntervalSince(t.date).rounded()), time = String(format: "%d:%02d", max(0, left) / 60, max(0, left) % 60)
        Label { Txt(left > 0 ? L("ไม่ตอบใน \(time) นาที จะถือว่าไม่อนุญาต", "No answer in \(time) counts as a no") : L("หมดเวลาตอบแล้ว", "The time to answer is over"), .init(13, .medium, line: 18, thai: 21), ink).monospacedDigit() } icon: { Image(systemName: "timer").font(.system(size: 13, weight: .medium)).foregroundStyle(ink) }
          .labelStyle(.titleAndIcon).accessibilityElement(children: .combine)
      }
    }
  }
}
