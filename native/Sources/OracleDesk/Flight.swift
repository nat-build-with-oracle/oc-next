import OracleCore
import OracleKit
import SwiftUI

// The face brings it (docs/design-lab.md, "The signature moment"): an oracle called a tool of an app, and one sees who, from where, and what is new. When one flies is found in
// PluginShelf.arrived: once in ten seconds at most, only to a tile on the screen, and never with less motion or a low battery. From where to where, here.

/// where the faces under At work stand, by the ids of their oracles, and the tiles as "tile sun"
struct FaceSpots: PreferenceKey {
  static let defaultValue: [String: Anchor<CGRect>] = [:]
  static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) { value.merge(nextValue()) { a, _ in a } }
}
extension View {
  /// (only while one is on its way: else every face would tell its place in every frame of a page that scrolls)
  func fliesFrom(_ id: String, _ desk: Desk) -> some View { let on = desk.shelf.brought != nil; return anchorPreference(key: FaceSpots.self, value: .bounds) { on ? [id: $0] : [:] } }
}

struct Flight: View {
  let desk: Desk, spots: [String: Anchor<CGRect>]
  /// from nil: it does not stand in that row, and comes up where it lands
  private struct Way: Equatable { var face: Face, from: CGPoint?, to: CGPoint, size: CGFloat }
  @State private var way: Way?
  @State private var part = 0.0
  @State private var isGoing = false
  /// (a picture of what lies between is taken with -slow 12: everything here takes twelve times as long)
  static let slow = max(1, UserDefaults.standard.double(forKey: "slow"))
  static let long = 0.55 * slow, rolls = 0.4 * slow, says = 4 * slow, fades = 0.3 * slow
  var body: some View {
    GeometryReader { g in
      ZStack {
        if let w = way { FaceView(w.face, size: w.size).padding(2.5).background(T.page, in: .circle).opacity(isGoing ? 0 : 1).scaleEffect(isGoing ? 0.6 : 1).modifier(Along(part: part, from: w.from, to: w.to, begins: Hand.face / w.size * 0.78)) }
      }.onChange(of: spots.isEmpty ? nil : desk.shelf.brought) { if let b = desk.shelf.brought { go(b, g) } }
    }.allowsHitTesting(false).accessibilityHidden(true)
  }
  private func go(_ b: PluginShelf.Brought, _ g: GeometryProxy) {
    // (with less motion nothing flies: the new is there at once, with its rim and its sentence)
    guard !Motion.isLess else { return desk.shelf.landed() }
    // (nobody we know, or no place to land: the new is there, and nothing flies)
    guard let to = spots["tile " + b.id].map({ g[$0] }), let who = desk.soul(b.fed.by) else { return land() }
    let isRound = to.width < 60, from = spots[b.fed.by].map { g[$0] }.flatMap { r in r.midX > 20 && r.midX < g.size.width - 20 ? CGPoint(x: r.midX, y: r.minY + Hand.face / 2) : nil }
    way = Way(face: who.face, from: from, to: isRound ? CGPoint(x: to.maxX - 5, y: to.minY + 5) : CGPoint(x: to.maxX - 13, y: to.minY + 11), size: isRound ? 20 : 36)
    (part, isGoing) = (0, false)
    withAnimation(.timingCurve(0.4, 0, 0.2, 1, duration: from == nil ? Self.fades : Self.long)) { part = 1 } completion: {
      land()
      withAnimation(.easeIn(duration: Self.fades).delay(0.25 * Self.slow)) { isGoing = true } completion: { way = nil }
    }
  }
  /// what was brought is seen from here on, and what is another one than before rolls and grows
  private func land() { withAnimation(.easeOut(duration: Self.rolls)) { desk.shelf.landed() } }
}
/// on a light curve down to its place, and smaller on the way
private struct Along: ViewModifier, Animatable {
  var part: Double
  let from: CGPoint?, to: CGPoint, begins: CGFloat
  var animatableData: Double { get { part } set { part = newValue } }
  func body(content: Content) -> some View {
    if let from {
      // (it first goes down, out of the row, and then over to the tile)
      let bend = CGPoint(x: from.x + (to.x - from.x) * 0.12, y: from.y + (to.y - from.y) * 0.62), a = (1 - part) * (1 - part), b = 2 * part * (1 - part), c = part * part
      content.scaleEffect(1 + (begins - 1) * (1 - part)).position(x: a * from.x + b * bend.x + c * to.x, y: a * from.y + b * bend.y + c * to.y).opacity(min(1, part * 8))
    } else { content.scaleEffect(0.4 + 0.6 * part).opacity(part).position(to) }
  }
}
