import SwiftUI

// The computers as suns, the oracles as planets round them: whoever waits for the person on the nearest ring and in orange, then those at work, those that have finished, those that
// are free. It stands still. While the pointer is on it, it turns, and stops under a planet, so that one can press it.

struct Oracle: Decodable, Identifiable, Equatable { var id: String, name: String, state: String, computer: String, since: Double? }
struct Sky: Decodable, Equatable { var now: Double, agents: [Oracle] }

struct Guest: View {
  let desk: Desk
  @State private var spin = Spin()
  @State private var pointer: CGPoint?
  @Environment(\.colorScheme) private var scheme

  var body: some View {
    let sky = desk.read(Sky.self) ?? Sky(now: 0, agents: [])
    GeometryReader { room in
      let map = Map(sky, room.size, isTile: desk.place == "tile"), held = pointer.flatMap { map.planet(at: $0, spin.angle) }
      // (what stands still is drawn once, and only the planets again and again)
      Canvas { c, _ in
        if scheme == .dark { map.stars(&c) }
        for s in map.suns { map.rings(s, &c) }
        for s in map.suns { map.sun(s, &c) }
      }
      TimelineView(.animation(minimumInterval: 1 / 24, paused: !desk.moves || held != nil)) { now in
        let turn = spin.at(now.date, runs: desk.moves && held == nil), over = pointer.flatMap { map.planet(at: $0, turn) }
        Canvas { c, _ in
          for p in map.planets { map.planet(p, turn, isOver: p.id == over?.id, &c) }
          for p in map.planets where p.named && p.id != over?.id { map.name(p, turn, &c) }
          if let over { map.card(over, turn, &c, desk) }
        }
        .contentShape(Rectangle())
        .onContinuousHover { if case .active(let p) = $0 { pointer = p } else { pointer = nil } }
        .gesture(SpatialTapGesture().onEnded { if let p = map.planet(at: $0.location, turn) { desk.open(p.id) } })
        .pointerStyle(over == nil ? .default : .link)
      }
    }
    .accessibilityChildren { ForEach(sky.agents) { a in Button(words(a, sky.now)) { desk.open(a.id) } } }
  }
  private func words(_ a: Oracle, _ now: Double) -> String { "\(a.name), \(a.computer), \(Map.does(a.state, desk))" }
}

/// How far it has turned. It goes on from where it stood
final class Spin {
  private(set) var angle = 0.0
  private var last: Date?
  func at(_ now: Date, runs: Bool) -> Double {
    if runs, let last { angle += min(0.1, max(0, now.timeIntervalSince(last))) }
    last = runs ? now : nil
    return angle
  }
}

struct Map {
  struct Sun { var name: String, at: CGPoint, r: Double, rings: [Double], all: [Oracle] }
  struct Planet { var oracle: Oracle, sun: CGPoint, ring: Double, start: Double, speed: Double, size: Double, named: Bool; var id: String { oracle.id } }
  private(set) var suns: [Sun] = [], planets: [Planet] = []
  let size: CGSize, now: Double, isTile: Bool
  static let states = ["waiting", "working", "finished", "free"]

  init(_ sky: Sky, _ size: CGSize, isTile: Bool) {
    (self.size, now, self.isTile) = (size, sky.now, isTile)
    // the same oracles always stand at the same places
    let by = Dictionary(grouping: sky.agents, by: \.computer).sorted { ($1.value.count, $0.key) < ($0.value.count, $1.key) }
    // so many of each kind have room on a ring before another one is begun, and how wide the whole system is then
    let plans = by.map { name, all -> (name: String, rings: [(state: String, all: [Oracle], r: Double)], r: Double, body: Double) in
      let body = 17 + 3 * Double(all.count).squareRoot()
      var rings: [(state: String, all: [Oracle], r: Double)] = [], r = body + 4
      for s in Self.states {
        var rest = all.filter { $0.state == s }.sorted { ($0.since ?? .infinity, $0.name) < ($1.since ?? .infinity, $1.name) }[...]
        while !rest.isEmpty {
          r += s == "free" ? 14 : s == "working" && !rings.isEmpty ? 27 : 23
          let n = max(3, Int(2 * .pi * r / (s == "free" ? 19 : 40)))
          rings.append((s, Array(rest.prefix(n)), r)); rest = rest.dropFirst(n)
        }
      }
      return (name, rings, r + 10, body)
    }
    let (places, k) = Self.pack(plans.map(\.r), in: size, foot: 6)
    for (p, at) in zip(plans, places) {
      suns.append(Sun(name: p.name, at: at, r: p.body * k, rings: p.rings.filter { $0.state != "free" }.map { $0.r * k }, all: p.rings.flatMap(\.all)))
      for (i, ring) in p.rings.enumerated() {
        let all = ring.all.enumerated().map { j, a in
          let big = ["waiting": 15.0, "working": 12.5, "finished": 6.0][a.state] ?? 3.0
          return Planet(oracle: a, sun: at, ring: ring.r * k, start: (Double(j) + (Self.chance(a.name + p.name) - 0.5) * 0.62) / Double(ring.all.count) * 2 * .pi, speed: 0.34 / (1 + Double(i) * 0.55), size: max(3, big * min(1.35, k)), named: !isTile && (a.state == "waiting" || sky.agents.count <= 14 && a.state != "free"))
        }
        // of thirty ways to begin the one in which the fewest stand on a name
        let first = Self.chance(p.name + ring.state) * 2 * .pi, ways = (0..<30).map { first + Double($0) / 30 * 2 * .pi / Double(ring.all.count) }
        let best = ways.map { w in (w, all.map { a in var a = a; a.start += w; return a }) }.min { cost($0.1) < cost($1.1) }!
        // and then each a little to one side, where it still stands on one
        for a in best.1 {
          let gap = 2 * .pi / Double(ring.all.count)
          planets.append([0, 0.12, -0.12, 0.24, -0.24, 0.34, -0.34].map { var b = a; b.start += $0 * min(gap, 1.6); return b }.min { cost([$0]) < cost([$1]) }!)
        }
      }
    }
  }
  /// so much of it lies on what stands there already, or runs over the edge
  private func cost(_ new: [Planet]) -> Double {
    let all = suns.map { round($0.at, $0.r + 4).boundingRect } + planets.flatMap(boxes)
    return new.flatMap(boxes).reduce(0) { n, b in
      let out = max(0, 4 - b.minX) + max(0, b.maxX + 4 - size.width)
      return n + out * 40 + all.reduce(0) { n, o in let i = o.intersection(b); return i.isNull ? n : n + i.width * i.height }
    }
  }
  private func boxes(_ p: Planet) -> [CGRect] { let m = at(p, 0); return [round(m, p.size + 3).boundingRect] + (p.named ? [tag(p, m, Double(p.oracle.name.count) * 8.4)] : []) }

  /// Circles into a box: large ones first, each where it is nearest to the middle and touches nobody, and then all as large as fits
  static func pack(_ r: [Double], in size: CGSize, foot: Double) -> ([CGPoint], Double) {
    guard let first = r.first, size.width > 40, size.height > 40 else { return (r.map { _ in .zero }, 1) }
    let wide = size.width / max(1, size.height - foot), gap = 16.0
    var at = [CGPoint(x: 0, y: 0)]
    for i in r.indices.dropFirst() {
      var best = CGPoint(x: first * 9, y: 0), least = Double.infinity
      for j in at.indices { for a in stride(from: 0.0, to: 2 * .pi, by: .pi / 24) {
        let d = r[i] + r[j] + gap, p = CGPoint(x: at[j].x + cos(a) * d, y: at[j].y + sin(a) * d)
        guard at.indices.allSatisfy({ hypot(at[$0].x - p.x, at[$0].y - p.y) >= r[i] + r[$0] + gap - 0.01 }) else { continue }
        let far = box(at + [p], r).size, cost = max(far.width / wide, far.height) + 0.02 * hypot(p.x / wide, p.y)
        if cost < least { (best, least) = (p, cost) }
      } }
      at.append(best)
    }
    let b = box(at, r), k = min(1.5, min((size.width - 28) / b.width, (size.height - foot - 20) / b.height))
    // side by side, a little up and down in turn, where that makes them hardly smaller
    let long = r.reduce(0) { $0 + 2 * $1 + gap } - gap, rowK = min(1.5, min((size.width - 28) / long, (size.height - foot - 20) / (2 * first)))
    if r.count > 1, rowK > k * 0.8 {
      let rest = (size.width - 28 - long * rowK) / Double(r.count + 1)
      var x = 14 + rest
      // (the largest stands in the middle)
      let order = r.indices.reduce(into: [Int]()) { a, i in if i % 2 == 0 { a.append(i) } else { a.insert(i, at: 0) } }
      var out = at
      for (n, i) in order.enumerated() {
        let sway = max(0, (size.height - foot - 20) / 2 - r[i] * rowK) * 0.55
        out[i] = CGPoint(x: x + r[i] * rowK, y: (size.height - foot) / 2 + (n % 2 == 0 ? sway : -sway))
        x += 2 * r[i] * rowK + rest + gap * rowK
      }
      return (out, rowK)
    }
    // what is left over at the sides stands between them
    let space = size.width - 28 - b.width * k, push = b.width > 0 && r.count > 1 ? 1 + min(0.5, space / (b.width * k) * 0.7) : 1
    return (at.map { CGPoint(x: size.width / 2 + ($0.x - b.midX) * k * push, y: (size.height - foot) / 2 + ($0.y - b.midY) * k) }, k)
  }
  private static func box(_ at: [CGPoint], _ r: [Double]) -> CGRect { zip(at, r).map { CGRect(x: $0.x - $1, y: $0.y - $1, width: 2 * $1, height: 2 * $1) }.reduce(CGRect.null) { $0.union($1) } }
  /// 0 to 1, always the same for the same words
  static func chance(_ s: String) -> Double { var h = s.utf8.reduce(UInt64(14_695_981_039_346_656_037)) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }; h ^= h >> 31; h &*= 0x94D0_49BB_1331_11EB; h ^= h >> 29; return Double(h >> 11) / Double(1 << 53) }

  // ── where one is ──
  func at(_ p: Planet, _ turn: Double) -> CGPoint { let a = p.start + turn * p.speed; return CGPoint(x: p.sun.x + cos(a) * p.ring, y: p.sun.y + sin(a) * p.ring) }
  func planet(at q: CGPoint, _ turn: Double) -> Planet? {
    let all = planets.map { p in (p, hypot(at(p, turn).x - q.x, at(p, turn).y - q.y)) }.filter { $0.1 < max(15, $0.0.size + 7) }
    return all.min { $0.1 < $1.1 }?.0
  }

  // ── how it looks ──
  static func does(_ state: String, _ desk: Desk) -> String {
    switch state { case "waiting": desk.t("รอคุณ", "waiting for you"); case "working": desk.t("กำลังทำงาน", "at work"); case "finished": desk.t("เสร็จแล้ว", "finished"); default: desk.t("ว่าง", "free") }
  }
  private func ago(_ a: Oracle, _ desk: Desk) -> String? {
    guard let s = a.since, now > 0 else { return nil }
    let m = max(0, Int((now - s) / 60))
    return m < 60 ? desk.t("\(m) นาที", "\(m) min") : m < 1440 ? desk.t("\(m / 60) ชม.", "\(m / 60) h") : desk.t("\(m / 1440) วัน", "\(m / 1440) d")
  }
  func stars(_ c: inout GraphicsContext) {
    for i in 0..<Int(size.width * size.height / 9000) {
      let x = Self.chance("x\(i)") * size.width, y = Self.chance("y\(i)") * size.height, d = 0.8 + Self.chance("z\(i)") * 1.4
      if suns.contains(where: { hypot($0.at.x - x, $0.at.y - y) < ($0.rings.last ?? 0) + 12 }) { continue }
      c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: d, height: d)), with: .color(Ink.second.opacity(0.35)))
    }
  }
  private func round(_ m: CGPoint, _ r: Double) -> Path { Path(ellipseIn: CGRect(x: m.x - r, y: m.y - r, width: 2 * r, height: 2 * r)) }
  func rings(_ s: Sun, _ c: inout GraphicsContext) {
    if let far = s.rings.last { c.fill(round(s.at, far + 12), with: .color(Ink.card.opacity(0.55))) }
    for r in s.rings { c.stroke(round(s.at, r), with: .color(Ink.line), lineWidth: 1) }
  }
  func sun(_ s: Sun, _ c: inout GraphicsContext) {
    c.fill(round(s.at, s.r), with: .color(Ink.line))
    // (a long name in a small sun is written smaller)
    let big = isTile ? 11.0 : 13, wide = c.resolve(Text(s.name).font(.system(size: big, weight: .semibold))).measure(in: size).width
    c.draw(Text(s.name).font(.system(size: max(9, min(big, big * s.r * 1.8 / max(1, wide))), weight: .semibold)).foregroundStyle(Ink.text), at: s.at)
  }
  func planet(_ p: Planet, _ turn: Double, isOver: Bool, _ c: inout GraphicsContext) {
    let m = at(p, turn), a = p.start + turn * p.speed, ink = Ink.state(p.oracle.state)
    // who works draws a tail behind it
    if p.oracle.state == "working" {
      let long = min(1.2, 54 / p.ring), half = 1.5
      var tail = Path()
      func rim(_ i: Int, _ side: Double) -> CGPoint { let k = Double(i) / 16, b = a - long * k, r = p.ring + side * half * (1 - k * k); return CGPoint(x: p.sun.x + cos(b) * r, y: p.sun.y + sin(b) * r) }
      tail.addLines((0...16).map { rim($0, 1) } + (0...16).reversed().map { rim($0, -1) })
      tail.closeSubpath()
      c.fill(tail, with: .conicGradient(Gradient(stops: [.init(color: ink.opacity(0), location: 0), .init(color: ink.opacity(0.7), location: long / (2 * .pi)), .init(color: ink.opacity(0.7), location: 1)]), center: p.sun, angle: .radians(a - long)))
    }
    c.fill(round(m, p.size + (isOver ? 6 : 3)), with: .color(isOver ? ink.opacity(0.3) : Ink.page))
    c.fill(round(m, p.size), with: .color(ink))
    if ["waiting", "working"].contains(p.oracle.state), p.size > 9 { c.draw(Text(p.oracle.name.prefix(2)).font(.system(size: p.size * 0.82, weight: .bold)).foregroundStyle(p.oracle.state == "waiting" ? Ink.of(0xFFFFFF, 0x171717) : Ink.of(0x171717, 0x171717)), at: m) }
  }
  /// where its name stands: beside it, on the side away from its sun
  private func tag(_ p: Planet, _ m: CGPoint, _ width: Double) -> CGRect { CGRect(x: m.x >= p.sun.x ? m.x + p.size + 6 : m.x - p.size - 6 - width, y: m.y - 8, width: width, height: 16) }
  func name(_ p: Planet, _ turn: Double, _ c: inout GraphicsContext) {
    let waits = p.oracle.state == "waiting", w = c.resolve(Text(p.oracle.name).font(.system(size: waits ? 13 : 12, weight: waits ? .semibold : .medium)).foregroundStyle(Ink.text)), z = w.measure(in: size)
    var r = tag(p, at(p, turn), z.width)
    // (at the edge of the page it stands under its planet)
    if r.maxX > size.width - 4 || r.minX < 4 { r.origin = CGPoint(x: min(size.width - z.width - 6, max(6, at(p, turn).x - z.width / 2)), y: at(p, turn).y + p.size + 4) }
    // (what is under it shines through at its edge only)
    var soft = c; soft.addFilter(.shadow(color: Ink.page, radius: 2.5))
    for _ in 0..<3 { soft.draw(w, in: CGRect(x: r.minX, y: r.midY - z.height / 2, width: z.width, height: z.height)) }
  }
  func card(_ p: Planet, _ turn: Double, _ c: inout GraphicsContext, _ desk: Desk) {
    let m = at(p, turn), a = p.oracle, line = [Self.does(a.state, desk), ago(a, desk), a.computer].compactMap { $0 }.joined(separator: " · ")
    let one = c.resolve(Text(a.name).font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.text)), two = c.resolve(Text(line).font(.system(size: 12)).foregroundStyle(Ink.second)), z1 = one.measure(in: size), z2 = two.measure(in: size)
    let w = max(z1.width, z2.width) + 24, h = z1.height + z2.height + 16, x = min(size.width - w - 6, max(6, m.x - w / 2)), y = m.y - p.size - 12 - h < 6 ? m.y + p.size + 12 : m.y - p.size - 12 - h
    let box = Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: 11)
    c.fill(box, with: .color(Ink.page)); c.stroke(box, with: .color(Ink.line), lineWidth: 1)
    c.draw(one, in: CGRect(x: x + 12, y: y + 7, width: z1.width, height: z1.height)); c.draw(two, in: CGRect(x: x + 12, y: y + 8 + z1.height, width: z2.width, height: z2.height))
  }
}
