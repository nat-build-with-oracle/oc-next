import Accelerate
import Foundation

// The notes of an oracle as a map: who means nearly the same stands nearby. The places come out of the numbers that HomeMind.swift keeps. On 6,400 notes of a real oracle 31 of 100 nearest ones are nearest on
// the sheet, too (UMAP: 40; a plain projection onto three directions: 11). It is made on the Mac; a device gets two small numbers for each note.

public struct HomeMap: Codable, Equatable, Sendable {
  /// what a part of the sheet is about, in the words of the titles there
  public struct Region: Codable, Equatable, Sendable { public var words: String, x: Double, y: Double }
  public var papers: [HomePaper] = []
  /// x and y of each, -1 to 1
  public var spots: [[Double]] = []
  public var regions: [Region] = []
  public var read = 0, all = 0, isThere = true
  public init() {}
}

enum NoteMap {
  static let near = 15
  /// for each row those that are nearest, with how near they are. rows: unit vectors, one after the other
  static func nearest(_ rows: [Float], _ n: Int, _ size: Int) -> [(Int, Int, Float)] {
    var out: [(Int, Int, Float)] = []; out.reserveCapacity(n * near)
    var turned = [Float](repeating: 0, count: n * size); vDSP_mtrans(rows, 1, &turned, 1, vDSP_Length(size), vDSP_Length(n))
    for from in stride(from: 0, to: n, by: 256) {
      let m = min(256, n - from); var s = [Float](repeating: 0, count: m * n)
      rows.withUnsafeBufferPointer { vDSP_mmul($0.baseAddress! + from * size, 1, turned, 1, &s, 1, vDSP_Length(m), vDSP_Length(n), vDSP_Length(size)) }
      for r in 0..<m {
        // (the least of those that are kept stands at the end)
        var best: [(Float, Int)] = []
        for j in 0..<n where j != from + r {
          let v = s[r * n + j]
          if best.count == near, v <= best[near - 1].0 { continue }
          if best.count == near { best.removeLast() }
          best.insert((v, j), at: best.firstIndex { $0.0 < v } ?? best.count)
        }
        for (v, j) in best { out.append((from + r, j, v)) }
      }
    }
    return out
  }
  /// neighbours draw each other near, strangers push each other away. The same notes always give the same sheet
  static func lay(_ rows: [Float], _ n: Int, _ size: Int, rounds: Int = 150) -> [SIMD2<Float>] {
    guard n > near + 1 else { return (0..<n).map { let a = Float($0) / Float(max(1, n)) * 2 * .pi; return SIMD2(cos(a), sin(a)) * 0.5 } }
    let pairs = nearest(rows, n, size)
    var r = Dice(seed: 20270102), y = start(rows, n, size)
    for round in 0..<rounds {
      let pace = (1 - Float(round) / Float(rounds)) * 0.12
      var go = [SIMD2<Float>](repeating: .zero, count: n)
      for (i, j, v) in pairs where r.part() < min(1, max(0.05, (v - 0.3) / 0.5)) {
        let d = y[i] - y[j], q = (d * d).sum(), g = (-3.16 / (1 + 1.58 * q)) * d, c = g.clamped(lowerBound: SIMD2(repeating: -4), upperBound: SIMD2(repeating: 4))
        go[i] += c; go[j] -= c
      }
      for _ in 0..<(15 * n) {
        let i = r.below(n), j = r.below(n), d = y[i] - y[j], q = (d * d).sum(), g = (2 / ((0.001 + q) * (1 + 1.58 * q))) * d, c = g.clamped(lowerBound: SIMD2(repeating: -4), upperBound: SIMD2(repeating: 4))
        go[i] += c; go[j] -= c
      }
      for i in 0..<n { y[i] += (go[i] * pace).clamped(lowerBound: SIMD2(repeating: -1.5), upperBound: SIMD2(repeating: 1.5)) }
    }
    // (a few that fled far would make everybody else small: 98 of 100 fill the sheet, and the others stand at its edge)
    func ends(_ v: [Float]) -> (Float, Float) { let s = v.sorted(); return (s[n / 100], s[n - 1 - n / 100]) }
    let (x0, x1) = ends(y.map(\.x)), (y0, y1) = ends(y.map(\.y)), half = max(x1 - x0, y1 - y0, 1e-6) / 2 * 1.04, mid = SIMD2((x0 + x1) / 2, (y0 + y1) / 2)
    // (a few groups stand far off and would squeeze all others into a corner. Mostly their order counts, and only a little how far: 31 instead of 32 of 100 nearest ones stay, on twice as much of the sheet)
    func order(_ v: [Float]) -> [Float] { var o = [Float](repeating: 0, count: n); for (k, i) in v.indices.sorted(by: { (v[$0], $0) < (v[$1], $1) }).enumerated() { o[i] = Float(k) / Float(n - 1) * 2 - 1 }; return o }
    let ox = order(y.map(\.x)), oy = order(y.map(\.y))
    return y.indices.map { i in ((y[i] - mid) / half).clamped(lowerBound: SIMD2(repeating: -1), upperBound: SIMD2(repeating: 1)) * 0.3 + SIMD2(ox[i], oy[i]) * 0.7 }
  }
  /// the two directions in which they differ most
  private static func start(_ rows: [Float], _ n: Int, _ size: Int) -> [SIMD2<Float>] {
    var mean = [Float](repeating: 0, count: size)
    for i in 0..<n { for k in 0..<size { mean[k] += rows[i * size + k] / Float(n) } }
    var r = Dice(seed: 7), ways: [[Float]] = []
    for _ in 0..<2 {
      var v = (0..<size).map { _ in r.part() - 0.5 }
      for _ in 0..<12 {
        for w in ways { let d = zip(v, w).reduce(0) { $0 + $1.0 * $1.1 }; for k in 0..<size { v[k] -= d * w[k] } }
        var next = [Float](repeating: 0, count: size)
        for i in 0..<n { var d: Float = 0; for k in 0..<size { d += (rows[i * size + k] - mean[k]) * v[k] }; for k in 0..<size { next[k] += d * (rows[i * size + k] - mean[k]) } }
        let l = max(1e-9, next.reduce(0) { $0 + $1 * $1 }.squareRoot()); v = next.map { $0 / l }
      }
      ways.append(v)
    }
    var out = (0..<n).map { i in var a = SIMD2<Float>.zero; for k in 0..<size { a.x += (rows[i * size + k] - mean[k]) * ways[0][k]; a.y += (rows[i * size + k] - mean[k]) * ways[1][k] }; return a }
    let top = max(1e-6, out.reduce(0) { max($0, abs($1.x), abs($1.y)) })
    for i in 0..<n { out[i] *= 10 / top }
    return out
  }
  /// what stands where: at most nine places with many notes, each with the two words that its titles have more often than all others
  static func regions(_ titles: [String], _ spots: [SIMD2<Float>]) -> [HomeMap.Region] {
    let n = titles.count
    guard n >= 40 else { return [] }
    let dull: Set<String> = ["the", "and", "for", "with", "from", "not", "readme", "session", "sessions", "notes", "note", "oracle", "learn", "learned", "learning", "handoff", "retro", "index", "into", "that", "this", "when", "over", "file", "files", "copy", "http", "https"]
    let words = titles.map { t in Set(t.lowercased().split { !$0.isLetter }.map(String.init).filter { $0.count > 3 && $0.count < 18 && !dull.contains($0) }) }
    var often: [String: Int] = [:]; for s in words { for w in s { often[w, default: 0] += 1 } }
    let k = min(9, max(3, n / 40)); var mid = (0..<k).map { spots[$0 * n / k] }, of = [Int](repeating: 0, count: n)
    for _ in 0..<12 {
      var sum = [SIMD2<Float>](repeating: .zero, count: k), many = [Float](repeating: 0, count: k)
      for i in 0..<n { var b = 0, near = Float.infinity; for c in 0..<k { let d = spots[i] - mid[c], q = (d * d).sum(); if q < near { (near, b) = (q, c) } }; of[i] = b; sum[b] += spots[i]; many[b] += 1 }
      for c in 0..<k where many[c] > 0 { mid[c] = sum[c] / many[c] }
    }
    var used: Set<String> = [], out: [HomeMap.Region] = []
    for c in 0..<k {
      let mine = (0..<n).filter { of[$0] == c }; var here: [String: Int] = [:]
      for i in mine { for w in words[i] { here[w, default: 0] += 1 } }
      let best = here.filter { $0.value >= 3 && !used.contains($0.key) }.map { ($0.key, Double($0.value) * log(Double($0.value) / Double(mine.count) / (Double(often[$0.key]!) / Double(n)))) }.filter { $0.1 > 0 }.sorted { ($0.1, $1.0) > ($1.1, $0.0) }.prefix(2).map(\.0)
      guard !best.isEmpty else { continue }
      used.formUnion(best); out.append(HomeMap.Region(words: best.joined(separator: " · "), x: Double(mid[c].x), y: Double(mid[c].y)))
    }
    return out
  }
  /// the same throws every time
  struct Dice { var seed: UInt64; mutating func next() -> UInt64 { seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407; return seed >> 33 }; mutating func part() -> Float { Float(next()) / Float(1 << 31) }; mutating func below(_ n: Int) -> Int { Int(next() % UInt64(n)) } }
}
