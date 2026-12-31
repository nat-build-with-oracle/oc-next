import Foundation
import Observation
import OracleCore

/// What the system itself writes about this app: that it crashed, hung, or took too much of the processor, and once a day what it used (Apple's MetricKit). Nothing of a chat is in it: names of our own
/// functions as addresses, a version, numbers. It lies on this device, and a copy goes to the person's own Mac (POST /one/diary), nowhere else.
@MainActor @Observable public final class Diary: NSObject {
  public static let shared = Diary()
  public struct Entry: Codable, Equatable, Identifiable, Sendable {
    public enum Kind: String, Codable, Sendable { case crash, hang, cpu, disk }
    public var id: String, kind: Kind, at: Double, build: String, words: String
  }
  /// one day in numbers, as the system counted it. Seconds; killed: how often iOS ended the app in the background for want of memory
  public struct Day: Codable, Equatable, Sendable { public var at: Double, build = "", cpu = 0.0, gpu = 0.0, open = 0.0, killed = 0 }
  public private(set) var entries: [Entry] = []
  public private(set) var day: Day?
  /// since when this is written at all
  public private(set) var since: Double = 0
  private struct Kept: Codable { var entries: [Entry], day: Day?, since: Double, owed: [String]? }
  @ObservationIgnored private var owed: [String] = []
  @ObservationIgnored public var folder = URL.applicationSupportDirectory.appending(path: "diary")
  /// hands one report to the Mac; true: it has it
  @ObservationIgnored public var sends: ((Data) async -> Bool)?
  @ObservationIgnored private var isSending = false
  private var book: URL { folder.appending(path: "diary.json") }

  public func open() {
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    if let k = (try? Data(contentsOf: book)).flatMap({ try? JSONDecoder().decode(Kept.self, from: $0) }) { (entries, day, since, owed) = (k.entries, k.day, k.since, k.owed ?? []) } else { since = Date.now.timeIntervalSince1970; keep() }
  }
  private func keep() { if let d = try? JSONEncoder().encode(Kept(entries: entries, day: day, since: since, owed: owed)) { try? d.write(to: book, options: .atomic) } }

  /// one report, in the words of `jsonRepresentation()`: read here, kept whole, and owed to the Mac
  public func take(_ d: Data) {
    guard let all = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] else { return }
    let at = Self.time(all["timeStampEnd"]) ?? Date.now.timeIntervalSince1970, name = "\(Int(at))-\(UUID().uuidString.prefix(8)).json"
    try? d.write(to: folder.appending(path: name))
    func each(_ key: String, _ kind: Entry.Kind, _ words: ([String: Any]) -> String) {
      for (i, x) in ((all[key] as? [[String: Any]]) ?? []).enumerated() { let m = x["diagnosticMetaData"] as? [String: Any] ?? [:]; entries.insert(Entry(id: "\(name)#\(kind.rawValue)\(i)", kind: kind, at: at, build: "\(m["appBuildVersion"] ?? "?")", words: words(m)), at: 0) }
    }
    each("crashDiagnostics", .crash) { m in [(m["signal"] as? Int).map(Self.signal), (m["terminationReason"] as? String).map { String($0.prefix(140)) }].compactMap { $0 }.joined(separator: " · ") }
    each("hangDiagnostics", .hang) { "\($0["hangDuration"] ?? "?")" }
    each("cpuExceptionDiagnostics", .cpu) { "\($0["totalCPUTime"] ?? "?") / \($0["totalSampledTime"] ?? "?")" }
    each("diskWriteExceptionDiagnostics", .disk) { "\($0["writesCaused"] ?? "?")" }
    if let c = all["cpuMetrics"] as? [String: Any] {
      let exits = ((all["applicationExitMetrics"] as? [String: Any])?["backgroundExitData"] as? [String: Any])?["cumulativeMemoryPressureExitCount"] as? Int
      day = Day(at: at, build: "\((all["metaData"] as? [String: Any])?["appBuildVersion"] ?? "")", cpu: Self.seconds(c["cumulativeCPUTime"]), gpu: Self.seconds((all["gpuMetrics"] as? [String: Any])?["cumulativeGPUTime"]), open: Self.seconds((all["applicationTimeMetrics"] as? [String: Any])?["cumulativeForegroundTime"]), killed: exits ?? 0)
    }
    entries = Array(entries.sorted { $0.at > $1.at }.prefix(60)); owed = Array((owed + [name]).suffix(40))
    // (the whole reports of long ago go: what they said stands in the list)
    let old = ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).filter { $0 != "diary.json" }.sorted().dropLast(40)
    for f in old { try? FileManager.default.removeItem(at: folder.appending(path: f)) }
    keep(); tell()
  }
  /// what the Mac does not have yet goes there. Tried when the app starts, comes to the front, or gets a report: never by itself
  public func tell() {
    guard !isSending, let sends, !owed.isEmpty else { return }
    isSending = true
    Task {
      for name in owed {
        if let d = try? Data(contentsOf: folder.appending(path: name)), await !sends(d) { break }
        owed.removeAll { $0 == name }; keep()
      }
      isSending = false
    }
  }
  /// "20 sec", "1,234 sec", "350 ms"
  private static func seconds(_ x: Any?) -> Double {
    guard let p = (x as? String)?.replacingOccurrences(of: ",", with: "").split(separator: " "), let n = p.first.flatMap({ Double($0) }) else { return 0 }
    return p.count > 1 && p[1].hasPrefix("ms") ? n / 1000 : p.count > 1 && p[1].hasPrefix("min") ? n * 60 : p.count > 1 && p[1].hasPrefix("h") ? n * 3600 : n
  }
  private static func time(_ x: Any?) -> Double? {
    guard let s = x as? String else { return nil }
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = .gmt
    for p in ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm:ss Z", "yyyy-MM-dd'T'HH:mm:ssZ"] { f.dateFormat = p; if let d = f.date(from: s) { return d.timeIntervalSince1970 } }
    return nil
  }
  private static func signal(_ n: Int) -> String { [4: "SIGILL", 5: "SIGTRAP", 6: "SIGABRT", 9: "SIGKILL", 10: "SIGBUS", 11: "SIGSEGV"][n] ?? "signal \(n)" }
}

#if os(iOS)
import MetricKit
/// (the older way in of MetricKit: it works on every iPadOS this app runs on)
extension Diary: MXMetricManagerSubscriber {
  public func listens() { MXMetricManager.shared.add(self) }
  nonisolated public func didReceive(_ p: [MXMetricPayload]) { let all = p.map { $0.jsonRepresentation() }; Task { @MainActor in for d in all { self.take(d) } } }
  nonisolated public func didReceive(_ p: [MXDiagnosticPayload]) { let all = p.map { $0.jsonRepresentation() }; Task { @MainActor in for d in all { self.take(d) } } }
}
#endif
