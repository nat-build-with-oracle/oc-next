import OracleCore
import SwiftUI

/// 0:42, counting. Nothing for a turn that was under way before this app came: nobody knows when that began
public struct RunningClock: View {
  let since: Date
  public init(since: Date) { self.since = since }
  public static func knows(_ since: Date) -> Bool { since > .distantPast }
  public var body: some View { if Self.knows(since) { ticking } }
  /// All clocks of an app tick at the same moment, on the whole second: one picture a second for all of them, and not one for each
  private var ticking: some View { TimelineView(.periodic(from: Date(timeIntervalSinceReferenceDate: since.timeIntervalSinceReferenceDate.rounded(.down)), by: 1)) { Text(Say.clock(max(0, $0.date.timeIntervalSince(since)))).monospacedDigit() } }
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

/// one after another, and onto the next line when there is no room
public struct FlowRow: Layout {
  var spacing: CGFloat
  /// between two lines, when that is another one
  var line: CGFloat?
  public init(spacing: CGFloat = 8, line: CGFloat? = nil) { (self.spacing, self.line) = (spacing, line) }
  public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let w = proposal.width ?? .infinity, p = places(w, subviews)
    return CGSize(width: w.isFinite ? w : p.map(\.maxX).max() ?? 0, height: p.map(\.maxY).max() ?? 0)
  }
  public func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) { for (s, r) in zip(subviews, places(b.width, subviews)) { s.place(at: CGPoint(x: b.minX + r.minX, y: b.minY + r.minY), proposal: .unspecified) } }
  private func places(_ w: CGFloat, _ subviews: Subviews) -> [CGRect] {
    var at = CGPoint.zero, row: CGFloat = 0
    return subviews.map { s in
      let z = s.sizeThatFits(.unspecified)
      if at.x > 0, at.x + z.width > w { at = CGPoint(x: 0, y: at.y + row + (line ?? spacing)); row = 0 }
      defer { at.x += z.width + spacing; row = max(row, z.height) }
      return CGRect(origin: at, size: z)
    }
  }
}
