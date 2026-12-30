import Foundation
import OracleCore

// What each one took today: steps of its program, calls of its tools and by whom, and how often what it shows was another one. Out of it comes the sentence "took 40 times as much as
// the others today". It is a count and no wall: it lies unsealed beside the stores, and a day is all it keeps.

public struct PluginDay: Codable, Equatable, Sendable {
  public var steps: UInt64 = 0, calls: [String: Int] = [:], changes = 0
  public var called: Int { calls.values.reduce(0, +) }
  /// A picture that is another one is drawn, and sent to every device that shows it. It is counted like a million steps, about what a small view takes
  var work: Double { Double(steps) + Double(changes) * 1_000_000 }
  /// who called most of all, by the oracle's id
  var most: (by: String, calls: Int)? { calls.max { ($0.value, $1.key) < ($1.value, $0.key) }.map { ($0.key, $0.value) } }
}

struct PluginDays: Codable {
  private(set) var day = "", all: [String: PluginDay] = [:]
  /// Under this nobody is told of it: two billion steps are a second or two of one core in a whole day
  static let floor = 2e9, times = 20
  private static var today: String { let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: .now); return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)" }

  mutating func add(_ id: String, _ what: (inout PluginDay) -> Void) {
    let now = Self.today
    if day != now { (day, all) = (now, [:]) }
    what(&all[id, default: PluginDay()])
  }
  /// (it lies in a file that anybody can write: numbers with which nobody can count are none)
  var isReal: Bool { all.values.allSatisfy { d in d.steps < 1_000_000_000_000_000 && ([d.changes] + d.calls.values).allSatisfy { 0..<1_000_000_000 ~= $0 } } }
  mutating func forget(_ id: String) { all[id] = nil }
  func of(_ id: String) -> PluginDay? { day == Self.today ? all[id] : nil }
  /// Far more than the one in the middle of the others that did something today. Rounded, so that it is not another sentence every time somebody looks
  func heavy(_ id: String) -> PluginHeavy? {
    guard let d = of(id), d.work >= Self.floor else { return nil }
    let others = all.filter { $0.key != id && $0.value.work > 0 }.map(\.value.work).sorted()
    guard !others.isEmpty else { return nil }
    let n = d.work / max(1, others[others.count / 2])
    guard n >= Double(Self.times) else { return nil }
    return PluginHeavy(times: Self.round(min(n, 1000)), by: d.most?.by ?? "", calls: Self.round(Double(d.most?.calls ?? 0)))
  }
  /// 2937 is 2900, 43 is 40, 7 is 7
  static func round(_ n: Double) -> Int { let k = n < 10 ? 1.0 : n < 100 ? 10 : n < 1000 ? 10 : 100; return Int((n / k).rounded(.down) * k) }
}
