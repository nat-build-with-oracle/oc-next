import OracleCore
import SwiftUI

/// 0:42, counting. Nothing for a turn that was under way before this app came: nobody knows when that began
public struct RunningClock: View {
  let since: Date
  public init(since: Date) { self.since = since }
  public static func knows(_ since: Date) -> Bool { since > .distantPast }
  public var body: some View { if Self.knows(since) { ticking } }
  private var ticking: some View { TimelineView(.periodic(from: since, by: 1)) { Text(Say.clock($0.date.timeIntervalSince(since))).monospacedDigit() } }
}

/// time left, counting down: "2 ชม. 14 นาที"
public struct Countdown: View {
  let to: Date
  public init(to: Date) { self.to = to }
  public var body: some View { TimelineView(.periodic(from: .now, by: 30)) { let s = to.timeIntervalSince($0.date); Text(s > 86400 ? L("อีก \(Int(s / 86400)) วัน", "in \(Int(s / 86400)) d") : L("อีก \(Say.took(max(60, s)))", "in \(Say.took(max(60, s)))")).monospacedDigit() } }
}

extension View {
  /// every line of this text is exactly `height` tall, with the letters in its middle (SwiftUI alone puts all the extra
  /// room under them, so Thai would sit too high)
  public func lineBox(_ height: CGFloat, size: CGFloat) -> some View { lineHeight(.exact(points: height)).offset(y: max(0, height - size * 1.21) / 2) }
  /// no reaction animation when the person asked for less motion
  @ViewBuilder public func moves<V: Equatable>(_ a: Animation, _ v: V) -> some View { if Motion.isLess { self } else { animation(a, value: v) } }
}
