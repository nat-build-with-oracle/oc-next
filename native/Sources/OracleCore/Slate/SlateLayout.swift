import Foundation

/// Where everything lies on a canvas: a pure function, the same on every device, and the oracle has no word in it. All pictures of a line are equally high, the first line
/// largest: near is new, far is old. Rows stand beside each other while they fit, and one that is too wide gets lower until it does; so nothing can overlap, and nothing is cut
public enum SlateLayout {
  public enum Thing: Equatable, Sendable { case picture(aspect: Double), box(width: Double) }
  public struct Row: Equatable, Sendable {
    public var things: [Thing], asks = false, took: Int?
    public init(_ things: [Thing], asks: Bool = false, took: Int? = nil) { (self.things, self.asks, self.took) = (things, asks, took) }
    public init(_ r: SlateRow) { self.init(r.things.map { $0.isPicture ? .picture(aspect: $0.aspect) : .box(width: SlateLayout.own($0)) }, asks: r.waits, took: r.ask == nil ? nil : r.took) }
  }
  /// a row in its line, or as much of it as has room there. x: from the left edge of the canvas; sizes: of each of its things, in the order in which they stand
  public struct Piece: Hashable, Sendable { public var row: Int, from: Int, x: Double, width: Double, sizes: [Double] }
  public struct Line: Equatable, Sendable { public var height: Double, width: Double, pieces: [Piece] }
  public struct Plan: Equatable, Sendable {
    public var lines: [Line], gap: Double, apart: Double, isSlim: Bool
    /// the edge round a question
    public var pad: Double
  }
  /// a few words are as wide as they are long
  static func own(_ t: SlateThing) -> Double {
    if let l = t.list { return l.contains { $0.words.count > 24 } ? 260 : 206 }
    let n = t.words?.count ?? 0
    return n <= 90 ? 168 : n <= 200 ? 240 : 320
  }

  public static func lay(_ all: [Row], width W: Double, tall: Double? = nil) -> Plan {
    let slim = W < 480, first = tall ?? (slim ? 300 : min(340, max(150, W * 0.42))), steps = slim ? [first, 110, 96] : [first, first * 0.55, first * 0.4]
    let g: Double = W < 420 ? 8 : 12, G: Double = W < 420 ? 16 : 28, edge: Double = W < 420 ? 10 : 14
    /// what does not grow with the pictures, and how much their height counts
    func parts(_ r: Row) -> (fixed: Double, high: Double) {
      var f = g * Double(r.things.count - 1) + (r.took != nil ? 8 : r.asks ? 2 * edge : 0), h = 0.0
      for (i, t) in r.things.enumerated() { switch t { case .picture(let a): h += a * (r.took != nil && r.took != i ? 0.5 : 1); case .box(let w): f += min(w, W) } }
      return (f, h)
    }
    func need(_ r: Row, _ h: Double) -> Double { let p = parts(r); return p.fixed + p.high * h }
    // (words cannot get lower: a row with more of them than have room goes on in the next line)
    var left: [(at: Int, from: Int, row: Row)] = []
    for (i, r) in all.enumerated() where !r.things.isEmpty {
      let hasWords = r.things.contains { if case .box = $0 { true } else { false } }, low = hasWords ? 60.0 : 100
      guard !r.asks, r.took == nil, r.things.count > 1, need(r, low) > W else { left.append((i, 0, r)); continue }
      // (pictures that would get too low stand in two halves, so both are equally large)
      if !hasWords { let n = (r.things.count + 1) / 2; left.append((i, 0, Row(Array(r.things[..<n])))); left.append((i, n, Row(Array(r.things[n...])))); continue }
      var part: [Thing] = [], from = 0
      for (k, t) in r.things.enumerated() {
        if !part.isEmpty, need(Row(part + [t]), low) > W { left.append((i, from, Row(part))); (part, from) = ([], k) }
        part.append(t)
      }
      left.append((i, from, Row(part)))
    }
    var lines: [Line] = []
    while !left.isEmpty {
      let one = left.removeFirst(), want = steps[min(lines.count, 2)], p = parts(one.row), h = need(one.row, want) > W && p.high > 0 ? max(1, (W - p.fixed) / p.high) : want
      var line = [one], w = need(one.row, h)
      func fits(_ r: Row) -> Bool { !r.asks && w + G + need(r, h) <= W + 0.5 }
      while let n = left.first, fits(n.row) { w += G + need(n.row, h); line.append(left.removeFirst()) }
      // a hole at the end takes the next small one, out of the following four
      var j = 0
      while j < min(left.count, 4) { if fits(left[j].row) { w += G + need(left[j].row, h); line.append(left.remove(at: j)) } else { j += 1 } }
      // a line that is nearly full is made full
      let fixed = line.reduce(G * Double(line.count - 1)) { $0 + parts($1.row).fixed }, k = w > fixed ? (W - fixed) / (w - fixed) : 1, grows = k > 1 && k <= 1.15, high = grows ? h * k : h
      var x = 0.0
      let pieces = line.map { l -> Piece in
        let wide = need(l.row, high)
        defer { x += wide + G }
        return Piece(row: l.at, from: l.from, x: x, width: wide, sizes: l.row.things.enumerated().map { i, t in switch t { case .picture(let a): a * high * (l.row.took != nil && l.row.took != i ? 0.5 : 1); case .box(let b): min(b, W) } })
      }
      lines.append(Line(height: high, width: grows ? W : w, pieces: pieces))
    }
    return Plan(lines: lines, gap: g, apart: G, isSlim: slim, pad: edge)
  }
}
