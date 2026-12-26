import SwiftUI

/// the app's sign as on its icon, for the first screen: a bubble, and the oracle's star cut out of it, so that the paper
/// shows through
struct AppMark: Shape {
  /// the size it is drawn in; the numbers below are the icon's own (scripts/icon.swift), counted from the bubble's corner
  static let size = CGSize(width: 500, height: 478)
  func path(in r: CGRect) -> Path {
    let body = CGRect(x: 0, y: 0, width: 500, height: 384), mid = CGPoint(x: body.midX, y: body.midY)
    var tail = Path()
    tail.move(to: CGPoint(x: 68, y: 368))
    tail.addQuadCurve(to: CGPoint(x: 34, y: 478), control: CGPoint(x: 74, y: 440))
    tail.addQuadCurve(to: CGPoint(x: 190, y: 378), control: CGPoint(x: 120, y: 458))
    tail.closeSubpath()
    // four long points and the waist between them
    let star = Path { p in
      p.addLines((0..<8).map { i in
        let turn = Double(i) * .pi / 4, reach = i.isMultiple(of: 2) ? 138.0 : 30
        return CGPoint(x: mid.x + cos(turn) * reach, y: mid.y + sin(turn) * reach)
      })
      p.closeSubpath()
    }
    let k = min(r.width / Self.size.width, r.height / Self.size.height)
    return Path(roundedRect: body, cornerRadius: 132).union(tail).subtracting(star)
      .applying(.init(translationX: r.midX - Self.size.width * k / 2, y: r.midY - Self.size.height * k / 2).scaledBy(x: k, y: k))
  }
}
