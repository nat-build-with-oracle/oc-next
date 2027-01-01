import OracleCore
import QuartzCore
import SwiftUI

/// What the app costs at this moment, in one line over everything: how many pictures a second it keeps up with, what it takes of the processor and of the memory, and how often and how much it asks over the
/// line. Off until somebody switches it on, for the counting costs something, too (Nat, 31 Dec 2026). What no app can see: the work of the system for the screen, and the graphics chip
@MainActor @Observable public final class Speed: NSObject {
  public static let shared = Speed()
  /// most: what the screen shows now. late: so many pictures did not come in time in the last second. asked, bytes: in the last minute
  public struct Now: Equatable, Sendable { public var fps = 0, most = 0, late = 0, cpu = 0.0, memory = 0.0, asked = 0, bytes = 0 }
  public var isOn = UserDefaults.standard.bool(forKey: "speed") { didSet { if isOn != oldValue { if saves { UserDefaults.standard.set(isOn, forKey: "speed") }; isOn ? begins() : ends() } } }
  public private(set) var now: Now?
  /// false for a check: nothing that it sets may stay
  @ObservationIgnored public var saves = true
  @ObservationIgnored private var link: CADisplayLink?
  @ObservationIgnored private var frames = 0
  @ObservationIgnored private var late = 0
  @ObservationIgnored private var last: CFTimeInterval = 0
  @ObservationIgnored private var from: CFTimeInterval = 0
  @ObservationIgnored private var used = 0.0
  @ObservationIgnored private var line: [(at: CFTimeInterval, asked: Int, bytes: Int)] = []
  /// when the page comes up: it may have been on when the app ended
  public func wakes() { if isOn, link == nil { begins() } }
  private func begins() {
    #if os(iOS)
    link = CADisplayLink(target: self, selector: #selector(beat))
    #else
    link = NSScreen.main?.displayLink(target: self, selector: #selector(beat))
    #endif
    (frames, late, last, from, used, line, now) = (0, 0, 0, 0, Self.time, [], Now())
    link?.add(to: .main, forMode: .common)
  }
  private func ends() { link?.invalidate(); (link, now) = (nil, nil) }
  @objc private func beat(_ l: CADisplayLink) {
    let one = max(l.targetTimestamp - l.timestamp, 1.0 / 240)
    if last > 0 { let gone = l.timestamp - last; if gone > one * 1.6 { late += Int((gone / one).rounded()) - 1 } } else { from = l.timestamp }
    (frames, last) = (frames + 1, l.timestamp)
    let far = l.timestamp - from
    guard far >= 1 else { return }
    let cpu = Self.time, t = Traffic.shared.now
    line.append((l.timestamp, t.asked, t.bytes)); line.removeAll { l.timestamp - $0.at > 60.5 }
    now = Now(fps: Int((Double(frames) / far).rounded()), most: Int((1 / one).rounded()), late: late, cpu: (cpu - used) / far * 100, memory: Self.memory, asked: t.asked - line[0].asked, bytes: t.bytes - line[0].bytes)
    (frames, late, from, used) = (0, 0, l.timestamp, cpu)
  }
  /// user and system time of all threads, seconds
  private static var time: Double { var r = rusage(); getrusage(RUSAGE_SELF, &r); func s(_ t: timeval) -> Double { Double(t.tv_sec) + Double(t.tv_usec) / 1e6 }; return s(r.ru_utime) + s(r.ru_stime) }
  /// what the system counts against this app, bytes
  private static var memory: Double {
    var i = task_vm_info_data_t(), n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
    let ok = withUnsafeMutablePointer(to: &i) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }
    return ok == KERN_SUCCESS ? Double(i.phys_footprint) : 0
  }
  public static func words(_ n: Now) -> [String] {
    let b = Double(n.bytes)
    return ["\(n.fps)/\(n.most) fps" + (n.late > 0 ? L(" ช้า \(n.late)", " \(n.late) late") : ""), "CPU \(n.cpu < 9.95 ? String(format: "%.1f", n.cpu) : "\(Int(n.cpu.rounded()))")%", "\(Int((n.memory / 1_048_576).rounded())) MB",
      L("เน็ต \(n.asked) ครั้ง ", "net \(n.asked)× ") + (b < 1_048_576 ? "\(Int((b / 1024).rounded())) KB" : String(format: "%.1f MB", b / 1_048_576)) + L("/นาที", "/min")]
  }
}

/// that line. Nothing under it is out of reach: a finger goes through it
public struct SpeedLine: View {
  public init() {}
  public var body: some View {
    if let n = Speed.shared.now {
      let w = Speed.words(n)
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 12) { ForEach(w, id: \.self) { Text($0) } }
        VStack(alignment: .leading, spacing: 1) { HStack(spacing: 12) { Text(w[0]); Text(w[1]) }; HStack(spacing: 12) { Text(w[2]); Text(w[3]) } }
      }
      .font(.system(size: 11, weight: .semibold, design: .monospaced)).lineLimit(1).foregroundStyle(n.late > 3 || n.fps * 10 < n.most * 8 ? Color(red: 1, green: 0.72, blue: 0.35) : .white)
      .padding(.horizontal, 12).padding(.vertical, 5).background(.black.opacity(0.8), in: .rect(cornerRadius: 13, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(.white.opacity(0.18), lineWidth: 0.5))
      .allowsHitTesting(false).accessibilityElement().accessibilityLabel(w.joined(separator: ", "))
    }
  }
}
