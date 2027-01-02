import Foundation

/// The one rule of layout: the host takes the parts in their order, and what has no room is not shown. small: the first, and a light one under it when the first is one number. wide: the first
/// left, the next ones right; a list or a way has all of it. tall: under each other. The drawing (PartsTile) and `check` both ask here, so what check says is true
public struct PartsRoom: Equatable, Sendable {
  /// numbers of parts, in their order: in the one column there is, or the left one; and in the right one
  public private(set) var left: [Int] = [], right: [Int] = []
  /// those that are not shown in this size
  public private(set) var out: [Int] = []
  /// a list has as many lines as there is room for, and a long text two when the buttons after it would have none: part, how many
  public private(set) var lines: [Int: Int] = [:]

  /// points between the head and the foot of a tile, and from side to side, in the smallest cell there is
  public static func height(_ s: PackSize) -> CGFloat { s == .tall ? 278 : 98 }
  public static func width(_ s: PackSize) -> CGFloat { s == .wide ? 296 : 128 }
  /// between two parts that stand under each other
  public static let gap: CGFloat = 8
  public init(_ p: Parts, _ s: PackSize) {
    let all = p.parts, room = Self.height(s)
    guard !all.isEmpty else { return }
    guard s != .round else { let i = Self.round(p); left = i.map { [$0] } ?? []; out = all.indices.filter { $0 != i }; return }
    let isWhole: Bool = switch all[0] { case .steps, .rows, .text, .numbers, .ticks, .buttons: true; default: false }
    let isWay = if case .steps = all[0] { true } else { false }
    left = [0]
    if case .rows(let r) = all[0] { lines[0] = Self.lines(r, s, room) }
    var used = min(room, Self.needs(all[0], s, isAlone: all.count == 1))
    for i in all.indices.dropFirst() {
      if s == .small { if left.count == 1, Self.isLight(all[i], under: all[0]) { left.append(i) } else { out.append(i) }; continue }
      let isBeside = s == .wide && !isWhole, gap = s == .wide && isWay ? Self.gap / 2 : Self.gap, isFirst = isBeside && right.isEmpty, free = isFirst ? room : room - used - gap, n = Self.needs(all[i], s, beside: isBeside ? all[0] : nil)
      if n > free, case .buttons = all[i], let t = (isBeside ? right : left).last, case .text(let words, let l, _) = all[t], lines[t] == nil {
        let saved = Self.needs(all[t], s, beside: isBeside ? all[0] : nil) - 2 * Self.high(l)
        if words.count > 0, saved > 0, n <= free + saved { lines[t] = 2; used += gap + n - saved; if isBeside { right.append(i) } else { left.append(i) }; continue }
      }
      guard n <= free else { out.append(i); continue }
      if case .rows(let r) = all[i] { lines[i] = Self.lines(r, s, free) }
      let takes = lines[i].map { CGFloat($0) * Self.line(all[i], s) } ?? n
      used = isFirst ? takes : used + gap + takes
      if isBeside { right.append(i) } else { left.append(i) }
    }
  }
  /// what a round one shows: the first number or ring, else the first steps or face, else (nil) its icon
  public static func round(_ p: Parts) -> Int? {
    p.parts.firstIndex { switch $0 { case .big, .ring: true; default: false } } ?? p.parts.firstIndex { switch $0 { case .steps, .faces: true; default: false } }
  }
  /// what a small tile has room for under its first part: under a number a flat chart, faces or strokes, and under a number or a few words the first buttons
  private static func isLight(_ p: Parts.Part, under first: Parts.Part) -> Bool {
    switch (first, p) { case (.big, .chart(let c)): c.look != .squares; case (.big, .faces), (.big, .ticks), (.big, .buttons), (.text, .buttons): true; default: false }
  }
  /// a line of a list: with a button in it, it is as high as that one
  public static func line(_ p: Parts.Part, _ s: PackSize) -> CGFloat { if case .rows(let r) = p, s != .small, r.contains(where: { $0.button != nil }) { 32 } else { 22 } }
  private static func lines(_ r: [Parts.Row], _ s: PackSize, _ room: CGFloat) -> Int { min(r.count, max(1, Int(room / line(.rows(r), s)))) }
  /// squares: a week in each line, and from six weeks on a week in each column
  public static func squares(_ n: Int) -> (columns: Int, rows: Int) { n > 35 ? ((n + 6) / 7, 7) : n > 10 || n % 7 == 0 ? (7, (n + 6) / 7) : (n, 1) }
  /// How many buttons stand in each line, guessed by their letters: about twelve of them are as wide as a small tile
  public static func lines(_ b: [Parts.Button], _ width: CGFloat) -> [Int] {
    var all = [0], x: CGFloat = 0
    for w in b.map({ 28 + 7.4 * CGFloat($0.words.count(where: { $0.unicodeScalars.first!.properties.generalCategory != .nonspacingMark })) }) { if x > 0, x + w > width { all.append(0); x = 0 }; x += w + 8; all[all.count - 1] += 1 }
    return all
  }
  /// the least it takes, in points. beside: what stands left of it in a wide tile. isAlone: there is nothing else, so a ring says beside itself what its colours mean
  private static func needs(_ p: Parts.Part, _ s: PackSize, beside: Parts.Part? = nil, isAlone: Bool = false) -> CGFloat {
    let isTall = s == .tall, isBeside = beside != nil, wide = width(s) - (beside.map { if case .ring = $0 { 112 } else { 146 } } ?? 0)
    switch p {
    case .big(let b): return s == .small ? 46 : 46 + (b.about == nil ? 0 : 17) + (b.change == nil ? 0 : 17)
    case .ring(let r): return isTall ? 134 + (isAlone ? CGFloat(r.count) * 46 : 0) : 94
    case .chart(let c):
      if c.look == .squares { let g = squares(c.all.count); return isTall || isBeside ? min(isTall ? 116 : 94, CGFloat(g.rows) * min(20, (wide + 4) / CGFloat(g.columns))) : 94 }
      return isTall ? 74 : isBeside ? 60 : 94
    case .faces(let f): return f.count > 2 ? 30 : CGFloat(f.count) * 46 - 4
    case .steps(let x): return (isTall ? CGFloat(x.all.count) * (x.all.count > 4 ? 32 : 42) - 10 : 46) + (x.title == nil ? 0 : isTall ? 30 : 26)
    case .numbers(let n): return isTall ? CGFloat(n.count) * 52 : 50
    case .rows: return line(p, s)
    case .ticks: return 18
    case .text(let t, let l, _): return min(3, (CGFloat(t.count) * (l == .title ? 8.6 : 7) / wide).rounded(.up)) * high(l)
    case .buttons(let b): return CGFloat(lines(b, wide).count) * 38 - 8
    case .section, .table, .say, .mascot: return .infinity
    }
  }
  /// a line of a text
  private static func high(_ l: Parts.Look) -> CGFloat { l == .small || l == .mono ? 17 : 21 }
  /// for `check`: what does not show in which size
  public static func missing(_ p: Parts) -> [String] {
    PackSize.first.compactMap { s in
      let r = PartsRoom(p, s), o = r.out.map { "parts[\($0)] (\(p.parts[$0].kind))" }
      // (of a small tile everybody knows that it has room for one thing: no word about the lines there)
      let few = s == .small ? [] : r.lines.sorted { $0.key < $1.key }.compactMap { i, n -> String? in if case .rows(let all) = p.parts[i], n < all.count { "parts[\(i)] (rows) shows \(n) of \(all.count)" } else { nil } }
      return o.isEmpty && few.isEmpty ? nil : "\(s.rawValue): " + ((o.isEmpty ? [] : ["no room for " + o.joined(separator: ", ")]) + few).joined(separator: "; ")
    }
  }
}
extension Parts.Part {
  /// its word in the contract
  public var kind: String {
    switch self {
    case .text: "text"; case .numbers: "numbers"; case .ticks: "ticks"; case .rows: "rows"; case .buttons: "buttons"; case .big: "big"; case .ring: "ring"; case .chart: "chart"
    case .faces: "faces"; case .steps: "steps"; case .mascot: "mascot"; case .section: "section"; case .table: "table"; case .say: "say"
    }
  }
}
