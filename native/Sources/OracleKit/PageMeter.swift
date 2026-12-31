import Foundation
import Observation

/// Which page takes how much of the processor. No timer and nothing that runs by itself: when another page comes, a card opens or the app goes away, the processor time of this program since the last such
/// moment is written to the page that was there. It stays on this device. What it cannot see: the system's own work for the screen (backboardd), which no app may read; turning rings cost mostly there
@MainActor @Observable public final class PageMeter {
  public static let shared = PageMeter()
  public struct Row: Codable, Equatable, Sendable { public var cpu = 0.0, wall = 0.0, times = 0; public var percent: Double { wall > 0 ? cpu / wall * 100 : 0 } }
  /// day ("2026-12-31") to page to what it took
  public private(set) var days: [String: [String: Row]] = [:]
  @ObservationIgnored private var here: (page: String, cpu: Double, at: Double)?
  @ObservationIgnored public var remembers = true
  private static let key = "page.meter"
  private init() { days = UserDefaults.standard.data(forKey: Self.key).flatMap { try? JSONDecoder().decode([String: [String: Row]].self, from: $0) } ?? [:] }
  /// user and system time of all threads, seconds
  private static func used() -> Double { var r = rusage(); getrusage(RUSAGE_SELF, &r); func s(_ t: timeval) -> Double { Double(t.tv_sec) + Double(t.tv_usec) / 1e6 }; return s(r.ru_utime) + s(r.ru_stime) }
  private static var day: String { let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: .now); return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0) }
  /// this page stands there from now on. nil: the app is not seen any more
  public func shows(_ page: String?) {
    let cpu = Self.used(), at = ProcessInfo.processInfo.systemUptime
    if let h = here, at - h.at >= 1 {
      var r = days[Self.day]?[h.page] ?? Row()
      (r.cpu, r.wall, r.times) = (r.cpu + cpu - h.cpu, r.wall + at - h.at, r.times + 1)
      days[Self.day, default: [:]][h.page] = r
      for d in days.keys.sorted().dropLast(7) { days[d] = nil }
      if remembers, let d = try? JSONEncoder().encode(days) { UserDefaults.standard.set(d, forKey: Self.key) }
    }
    here = page.map { ($0, cpu, at) }
  }
  /// what stands there counts up to this moment
  public func settle() { if let h = here { shows(h.page) } }
  /// all days that are kept in one: whatever took the most on top
  public var all: [(page: String, row: Row)] {
    var sum: [String: Row] = [:]
    for d in days.values { for (p, r) in d { var s = sum[p] ?? Row(); (s.cpu, s.wall, s.times) = (s.cpu + r.cpu, s.wall + r.wall, s.times + r.times); sum[p] = s } }
    return sum.map { ($0.key, $0.value) }.sorted { $0.row.cpu > $1.row.cpu }
  }
  public func clear() { days = [:]; UserDefaults.standard.removeObject(forKey: Self.key) }
}
