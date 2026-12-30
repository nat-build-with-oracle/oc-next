import CoreGraphics
import Foundation

/// Where the satellites of whoever is held stand (Satellites.swift): on a circle round its face, what one can do above it and its places below, each in the direction in which it always is.
/// Near an edge only a part of that circle is inside the window: there all of them stand on this part, from the top down or from the left to the right, and those at its sides have their
/// names beside them. In a corner the whole of it moves in a little. Nothing here knows of a view, so a check can ask for any place in any window.
struct MoonRing: Equatable {
  /// what shall stand there: how wide its name would be, in how many lines
  struct Item: Equatable { let id: String, wide: CGFloat, lines: Int }
  /// where the name of a satellite stands
  enum Side { case over, under, left, right }
  struct Moon: Equatable {
    let id: String, at: CGPoint
    /// in which direction it is (0: right, 90: down)
    let angle: Double, side: Side
    /// so much room its name has
    let name: CGSize
  }
  /// How large everything is: a satellite, one and two lines of a name, the most room for a name over or under one and beside one, and the least and the widest circle
  struct Size { let moon: CGFloat, line: CGFloat, two: CGFloat, name: CGFloat, beside: CGFloat, least: CGFloat, most: CGFloat }
  /// the middle: where one pressed, or not far from there; and whether it is not there
  let c: CGPoint, r: CGFloat, moons: [Moon], size: Size, isMoved: Bool
  /// as far out as a satellite goes
  var reach: CGFloat { r + size.moon / 2 }
  /// all of them with their names
  var box: CGRect { moons.reduce(CGRect.null) { let b = Self.boxes($1, size); return $0.union(b.0).union(b.1) } }

  static func == (a: MoonRing, b: MoonRing) -> Bool { a.c == b.c && a.moons == b.moons }

  /// The best there is: near where one pressed, and not far to go. nil: the window is too small for any
  static func find(_ deeds: [Item], _ places: [Item], round p: CGPoint, in room: CGRect, _ z: Size) -> MoonRing? {
    let all = deeds + places
    guard !all.isEmpty else { return nil }
    // (the nearest place where a whole circle would have room: if it has to move, it goes that way)
    let far = CGRect(x: -5000, y: -5000, width: 10000, height: 10000), own = stride(from: z.least, through: z.most, by: 6).first { whole(deeds, places, .zero, $0, far, z) != nil } ?? z.least
    let wide = own + max(z.name, z.moon) / 2 + 2, high = own + z.moon / 2 + z.two + 2, inner = room.insetBy(dx: min(wide, room.width / 2), dy: min(high, room.height / 2))
    let to = CGPoint(x: min(max(p.x, inner.minX), inner.maxX), y: min(max(p.y, inner.minY), inner.maxY)), way = hypot(to.x - p.x, to.y - p.y)
    var best: MoonRing?, price = CGFloat.infinity
    for s in stride(from: 0, through: way + 11, by: 12) where s * 1.5 < price {
      let k = way > 0 ? min(1, s / way) : 0, c = CGPoint(x: p.x + (to.x - p.x) * k, y: p.y + (to.y - p.y) * k)
      for r in stride(from: z.least, through: z.most, by: 6) {
        // (to move the face away from the finger is worse than a wider circle, a part of one a little worse than the whole, and one that comes up right under the finger the worst)
        let costs = s * 1.5 + r - z.least
        guard costs < price else { break }
        func offers(_ moons: [Moon], _ more: CGFloat) { let all = costs + more + (free(moons, p, z) ? 0 : 90); if all < price { (best, price) = (MoonRing(c: c, r: r, moons: moons, size: z, isMoved: s > 0), all) } }
        if let moons = whole(deeds, places, c, r, room, z) { offers(moons, 0); break }
        if costs + 8 < price, let moons = part(all, c, r, room, z) { offers(moons, 8) }
      }
    }
    return best
  }

  private static func moon(_ i: Item, _ c: CGPoint, _ r: CGFloat, _ a: Double, _ side: Side, _ z: Size) -> Moon {
    let at = CGPoint(x: c.x + r * CGFloat(cos(a * .pi / 180)), y: c.y + r * CGFloat(sin(a * .pi / 180))), isBeside = side == .left || side == .right
    return Moon(id: i.id, at: at, angle: a, side: side, name: CGSize(width: min(i.wide, isBeside ? z.beside : z.name), height: i.lines > 1 ? z.two : z.line))
  }
  /// what one can do in a bow over the face, the places in one below it, from the right to the left as their dots stand on the face
  private static func whole(_ deeds: [Item], _ places: [Item], _ c: CGPoint, _ r: CGFloat, _ room: CGRect, _ z: Size) -> [Moon]? {
    let s = min(36, 360 / Double(max(1, deeds.count + places.count)))
    let all = deeds.enumerated().map { i, d in moon(d, c, r, -90 + s * (Double(i) - Double(deeds.count - 1) / 2), .over, z) } + places.enumerated().map { i, d in moon(d, c, r, 90 + s * (Double(i) - Double(places.count - 1) / 2), .under, z) }
    return fits(all, room, z) && clear(all, z) ? all : nil
  }
  private static func side(_ a: Double) -> Side { let x = cos(a * .pi / 180); return x > 0.5 ? .right : x < -0.5 ? .left : sin(a * .pi / 180) < 0 ? .over : .under }
  /// all of them on that part of the circle that is inside
  private static func part(_ ids: [Item], _ c: CGPoint, _ r: CGFloat, _ room: CGRect, _ z: Size) -> [Moon]? {
    let n = ids.count, least = 2 * asin(min(1, Double(z.moon + 8) / 2 / Double(r))) * 180 / .pi, bare = z.moon / 2 + 2, inner = room.insetBy(dx: bare, dy: bare)
    // every three degrees: is there room for one? The longest piece without a gap is the one. (All round there is room: then it is a whole one, if a wider one)
    let ok = (0..<120).map { let a = Double($0) * 3 * .pi / 180; return inner.contains(CGPoint(x: c.x + r * CGFloat(cos(a)), y: c.y + r * CGFloat(sin(a)))) }
    guard let first = ok.firstIndex(of: false) else { return nil }
    var many = 0, at = 0, best = (at: 0, many: 0)
    for i in 1...120 { if ok[(first + i) % 120] { if many == 0 { at = first + i }; many += 1; if many > best.many { best = (at, many) } } else { many = 0 } }
    let from = Double(best.at) * 3, span = Double(best.many - 1) * 3
    guard best.many > 0, least * Double(n - 1) <= span else { return nil }
    // (close together, else further and further apart until no name touches another. As far up as they get: below there is the hand)
    for one in stride(from: least, through: n > 1 ? min(36, span / Double(n - 1)) : least, by: 1.5) {
      let used = one * Double(n - 1), low = from + used / 2, high = from + span - used / 2
      for mid in stride(from: low, through: high, by: 3).sorted(by: { abs(remainder($0 + 90, 360)) < abs(remainder($1 + 90, 360)) }) {
        let x = cos(mid * .pi / 180), turns = x > 0.4 || (x > -0.4 && sin(mid * .pi / 180) < 0)
        let all = ids.enumerated().map { i, d in let a = mid - used / 2 + one * Double(turns ? i : n - 1 - i); return moon(d, c, r, a, side(a), z) }
        if fits(all, room, z), clear(all, z) { return all }
      }
    }
    return nil
  }
  /// a satellite and its name, as boxes
  private static func boxes(_ m: Moon, _ z: Size) -> (CGRect, CGRect) {
    let own = CGRect(x: m.at.x - z.moon / 2, y: m.at.y - z.moon / 2, width: z.moon, height: z.moon), w = m.name.width, h = m.name.height
    switch m.side {
    case .over: return (own, CGRect(x: m.at.x - w / 2, y: own.minY - h, width: w, height: h))
    case .under: return (own, CGRect(x: m.at.x - w / 2, y: own.maxY, width: w, height: h))
    case .left: return (own, CGRect(x: own.minX - 8 - w, y: m.at.y - h / 2, width: w, height: h))
    case .right: return (own, CGRect(x: own.maxX + 8, y: m.at.y - h / 2, width: w, height: h))
    }
  }
  /// none of them right under the finger
  private static func free(_ all: [Moon], _ p: CGPoint, _ z: Size) -> Bool { all.allSatisfy { hypot($0.at.x - p.x, $0.at.y - p.y) > z.moon / 2 + 12 } }
  private static func fits(_ all: [Moon], _ room: CGRect, _ z: Size) -> Bool { all.allSatisfy { let b = boxes($0, z); return room.contains(b.0) && room.contains(b.1) } }
  private static func clear(_ all: [Moon], _ z: Size) -> Bool {
    let b = all.map { boxes($0, z) }
    for i in b.indices { for k in b.indices where k > i {
      if b[i].0.insetBy(dx: -2, dy: -2).intersects(b[k].0) || b[i].0.insetBy(dx: 1, dy: 1).intersects(b[k].1) || b[i].1.intersects(b[k].0.insetBy(dx: 1, dy: 1)) || b[i].1.insetBy(dx: -3, dy: 0).intersects(b[k].1) { return false }
    } }
    return true
  }

  /// Which one a finger means that is there: the direction counts, from half of the way on. Farther out than they are it means none of them. (The finger is not in the middle of one that
  /// has moved: there it means the one it is on)
  func under(_ p: CGPoint) -> String? {
    if isMoved { return moons.min { hypot($0.at.x - p.x, $0.at.y - p.y) < hypot($1.at.x - p.x, $1.at.y - p.y) }.flatMap { hypot($0.at.x - p.x, $0.at.y - p.y) < size.moon / 2 + 10 ? $0.id : nil } }
    let far = hypot(p.x - c.x, p.y - c.y), a = Double(atan2(p.y - c.y, p.x - c.x)) * 180 / .pi
    guard far > r * 0.48, far < reach + 26 else { return nil }
    func off(_ m: Moon) -> Double { abs(remainder(m.angle - a, 360)) }
    guard let m = moons.min(by: { off($0) < off($1) }) else { return nil }
    return off(m) < max(19, Double(asin(min(1, (size.moon / 2 + 16) / r))) * 180 / .pi) ? m.id : nil
  }
  /// the next one in this direction, from one of them or from the face: for the arrows of a keyboard
  func next(_ from: String?, _ x: CGFloat, _ y: CGFloat) -> String? {
    let p = moons.first { $0.id == from }?.at ?? c
    return moons.filter { $0.id != from }.compactMap { m -> (String, CGFloat)? in
      let d = CGPoint(x: m.at.x - p.x, y: m.at.y - p.y), far = hypot(d.x, d.y), along = (d.x * x + d.y * y) / max(1, far)
      return along > 0.38 ? (m.id, far * (1 + 1.6 * (1 - along))) : nil
    }.min { $0.1 < $1.1 }?.0
  }
}
