import OracleKit
import SwiftUI

/// The parts of a page: one under the other on a phone, and side by side where there is room for two, which is an open iPhone
/// Duo. There the two are the pages of a book, left and right of the fold, so that nothing lies in it when it is half closed.
struct TwoSides<First: View, Second: View>: View {
  /// false: there is nothing for the other side, and the first keeps the middle
  var hasBoth = true
  /// one line at the foot of the page instead of the page
  var isBar = false
  @ViewBuilder let first: First
  @ViewBuilder let second: Second
  @State private var fold: CGRect?
  var body: some View {
    BookLayout(fold: fold, hasBoth: hasBoth) {
      VStack(alignment: .leading, spacing: 20) { first }
      VStack(alignment: .leading, spacing: 20) { second }
    }
    .padding(.top, 8).padding(.bottom, isBar ? 8 : 32)
    .onGeometryChange(for: CGRect?.self) { $0.fold } action: { fold = $0 }
  }
}

extension GeometryProxy {
  /// the line across this view where the device folds, whether it is folded just now or lies flat
  var fold: CGRect? {
    guard #available(iOS 27.1, *) else { return nil }
    return reservedRegions(kind: .division, options: .includeInactive).first?.frame
  }
}

private struct BookLayout: Layout {
  let fold: CGRect?, hasBoth: Bool
  private static let margin: CGFloat = 16, spacing: CGFloat = 20

  /// where each side stands, from left to right; nil: one under the other
  private func sides(_ width: CGFloat) -> [ClosedRange<CGFloat>]? {
    guard hasBoth, width >= 760 else { return nil }
    let m = Self.margin, middle = width / 2
    // an upright one folds across the page, and what scrolls passes over it by itself
    if let fold, fold.height > fold.width, fold.minX > width * 0.3, fold.maxX < width * 0.7 { return [m...(fold.minX - m / 2), (fold.maxX + m / 2)...(width - m)] }
    return [m...(middle - 12), (middle + 12)...(width - m)]
  }
  private func column(_ width: CGFloat) -> CGFloat { min(620, width - 2 * Self.margin) }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let width = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 380, height: 0)).width
    func height(_ i: Int, _ w: CGFloat) -> CGFloat { subviews[i].sizeThatFits(ProposedViewSize(width: w, height: nil)).height }
    if let s = sides(width) { return CGSize(width: width, height: max(height(0, s[0].upperBound - s[0].lowerBound), height(1, s[1].upperBound - s[1].lowerBound))) }
    let a = height(0, column(width)), b = height(1, column(width))
    return CGSize(width: width, height: a + b + (a > 0 && b > 0 ? Self.spacing : 0))
  }
  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    if let s = sides(bounds.width) {
      for (i, side) in s.enumerated() { subviews[i].place(at: CGPoint(x: bounds.minX + side.lowerBound, y: bounds.minY), proposal: ProposedViewSize(width: side.upperBound - side.lowerBound, height: nil)) }
      return
    }
    let w = column(bounds.width), x = bounds.midX - w / 2, one = ProposedViewSize(width: w, height: nil), a = subviews[0].sizeThatFits(one).height
    subviews[0].place(at: CGPoint(x: x, y: bounds.minY), proposal: one)
    subviews[1].place(at: CGPoint(x: x, y: bounds.minY + a + (a > 0 ? Self.spacing : 0)), proposal: one)
  }
}
