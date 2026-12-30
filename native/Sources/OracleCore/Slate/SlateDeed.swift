import Foundation

/// One thing the person did on a canvas. The Mac writes it down at once; a device writes it down for itself and tells the Mac these words, and no others: what the oracle then
/// hears in its chat is made where the row really lies. So what was done here and there meanwhile comes together deed by deed, and no clock has a say in it
public struct SlateDeed: Codable, Equatable, Sendable {
  public var id = String(UUID().uuidString.prefix(8))
  /// SlateRow.key; and whether the oracle hears Thai
  public var row: String, thai: Bool
  /// this one of the drafts; or none of them, and why
  public var takes: String?, none: String?
  /// a word about the thing `to`, and where they pointed
  public var says: String?, to: String?, at: [Double]?
  /// the sum of the picture they looked at: it may be one of those before. (An older app says none, and means the newest)
  public var about: String?
  /// what nobody knows of, whether it got there: it is told once more, or it is all right
  public var again: Bool?
  /// the row as it was at this time was on the screen; carried to the top, or let go; taken down, or put back
  public var seen: Double?, top: Bool?, isDown: Bool?
  public init(_ row: SlateRow, thai: Bool = false, _ what: (inout SlateDeed) -> Void) { (self.row, self.thai) = (row.key, thai); what(&self) }

  /// The person's part of the row after it. What makes no sense there (any more) changes nothing
  func done(to r: SlateRow) -> SlateMine {
    var m = r.mine ?? SlateMine()
    // (a later choice takes the place of one that was not heard yet)
    // (one that is on its way stays until that is known)
    func chose(_ words: String) { m.owed = (m.owed ?? []).filter { $0.isChoice != true || $0.claimed != nil } + [SlateOwed(words: words, isChoice: true)] }
    if let takes, r.ask != nil, m.took != takes, let t = r.things.first(where: { $0.id == takes }) {
      // (what it never heard is not taken back)
      let unheard = m.owed?.contains { $0.isChoice == true && $0.claimed == nil } == true, before = unheard ? nil : m.took.flatMap { r.letter(of: $0) }
      chose(SlateSays.takes(r, t, before: before, thai: thai))
      (m.took, m.none) = (t.id, nil)
    }
    if let none, r.ask != nil {
      let why = String(none.prefix(Slate.words))
      chose(SlateSays.none(r, why, thai: thai))
      (m.took, m.none) = (nil, why)
    }
    if let words = says.map({ String($0.prefix(2000)) }), !words.isEmpty, !r.of.isEmpty, let t = r.things.first(where: { $0.id == to }) {
      let at = at.flatMap { $0.count == 2 && $0.allSatisfy((0...1).contains) ? [$0] : nil }, old = about == t.sum ? nil : t.versions.firstIndex { $0.sum == about }, sum = old == nil ? t.sum : about
      // (under the newest one stands which one was meant, and no ring: that place was on another picture)
      m.said = (m.said ?? [:]).merging([t.id: SlateSaid(words: (old.map { SlateSays.about($0 + 1, thai) } ?? "") + words, at: old == nil ? at : nil, sum: t.sum)]) { $1 }
      m.owed = (m.owed ?? []) + [SlateOwed(words: SlateSays.says(t, words, ringed: at != nil, version: old.map { $0 + 1 }, thai: thai), sum: sum, at: at)]
    }
    if let again, var o = m.owed {
      if again { for i in o.indices where o[i].stuck == true { (o[i].stuck, o[i].unsure, o[i].claimed) = (nil, nil, nil) } } else { o.removeAll { $0.stuck == true } }
      m.owed = o.isEmpty ? nil : o
    }
    if let seen { m.seen = max(m.seen ?? 0, min(seen, r.changed)) }
    if let top { m.top = top ? Note.now : nil }
    if let isDown { m.isDown = isDown ? true : nil }
    return m
  }
}

/// A canvas in a few words: when its oracle put something last, whether it asks, whether something is new. mark: another one stands for other rows (Door)
public struct SlateHead: Codable, Equatable, Sendable {
  public var at: Double; public var asks: Bool?; public var isNew: Bool?; public var mark: String?
}
extension Slate {
  /// all on which something lies
  static func heads(_ all: some Collection<SlateRow>) -> [String: SlateHead] {
    Dictionary(grouping: all.filter(\.isShown), by: \.of).mapValues { r in
      // (an answer of the person moves nobody)
      SlateHead(at: r.map { $0.isMine == true ? 0 : $0.at }.max() ?? 0, asks: r.contains(where: \.waits) ? true : nil, isNew: r.contains(where: \.isNew) ? true : nil)
    }
  }
}
