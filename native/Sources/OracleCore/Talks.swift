import Foundation

/// Who is talked to a lot: whoever the person wrote to three times within a day stands among the pins by itself (Oracle Desk), and is gone from there after a day of silence. Only what is
/// written in one of the apps counts
public enum Talks {
  public static let times = 3, most = 3, day = 86_400_000.0
  static func adding(_ new: [String: Double], to all: [String: [Double]]) -> [String: [Double]] {
    var all = all
    for (k, t) in new { all[k, default: []].append(t) }
    let since = (new.values.max() ?? 0) - 3 * day
    return all.compactMapValues { let some = $0.filter { $0 > since }.sorted().suffix(300); return some.isEmpty ? nil : Array(some) }
  }
  /// since when it is one of them, ms; nil: it is none
  public static func since(_ times: [Double], now: Double) -> Double? {
    guard let last = times.last, now - last < day else { return nil }
    // what lies before a whole day of silence is over
    var from = times.count - 1
    while from > 0, times[from] - times[from - 1] < day { from -= 1 }
    let run = Array(times[from...])
    guard run.count >= Self.times else { return nil }
    return (Self.times - 1..<run.count).first { run[$0] - run[$0 - Self.times + 1] < day }.map { run[$0] }
  }
  /// how often within the last day
  public static func count(_ times: [Double], now: Double) -> Int { times.count { now - $0 < day } }
}
