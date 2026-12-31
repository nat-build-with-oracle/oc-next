import SwiftUI

/// The rim of a pill, or of a field whose corners are as round as it is high, drawn as a path. SwiftUI makes the border of a layer out of a capsule's, and on a Mac that one leaves a thin upright line
/// beside each of its two ends (seen enlarged on 31 Dec 2026, in every picture). corner: nil, as round as it is high
public struct PillRim: View {
  let ink: Color, wide: CGFloat, corner: CGFloat?
  public init(_ ink: Color, lineWidth: CGFloat, corner: CGFloat? = nil) { (self.ink, wide, self.corner) = (ink, lineWidth, corner) }
  public var body: some View { Rim(wide: wide, corner: corner).stroke(ink, lineWidth: wide) }
  private struct Rim: Shape {
    let wide: CGFloat, corner: CGFloat?
    func path(in r: CGRect) -> Path { let r = r.insetBy(dx: wide / 2, dy: wide / 2); guard r.width > 0, r.height > 0 else { return Path() }; return Path(roundedRect: r, cornerRadius: min(corner.map { $0 - wide / 2 } ?? .infinity, r.height / 2, r.width / 2), style: .circular) }
  }
}
