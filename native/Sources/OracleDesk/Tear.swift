import OracleCore
import OracleKit
import SwiftUI

// A card is torn open: two fingers, or two hands, take it and go apart, and it fills the screen. Together again, and it is as it was. The button in its head does the same.
// While they move the card gives a little, and a tick in the hand says from where on it will happen when one lets go.

extension View {
  /// isFull: it fills the screen now. isAlone: no other card is open, so one of the fingers may stand on the page beside it. isOff: what is shown in the card has two fingers of its own
  func tornOpen(isFull: Bool, isAlone: Bool, isOff: Bool, edge: Watch.Side, _ then: @escaping () -> Void) -> some View { modifier(TornOpen(isFull: isFull, isAlone: isAlone, isOff: isOff, edge: edge, then: then)) }
}

private struct TornOpen: ViewModifier {
  let isFull: Bool, isAlone: Bool, isOff: Bool, edge: Watch.Side, then: () -> Void
  /// how far apart the fingers are now, against how far apart they came down
  @State private var pull: CGFloat = 1
  /// so far, and letting go does it
  private func isEnough(_ k: CGFloat) -> Bool { isFull ? k < 0.78 : k > 1.28 }
  private var gives: CGFloat { isFull ? max(0.9, 1 - max(0, 1 - pull) * 0.3) : min(1.07, 1 + max(0, pull - 1) * 0.12) }
  private func moves(_ k: CGFloat) { pull = k }
  private func ends(_ k: CGFloat) {
    let goes = isEnough(k)
    withAnimation(Motion.isLess ? nil : .spring(duration: 0.34, bounce: 0.12)) { pull = 1; if goes { then() } }
  }
  func body(content: Content) -> some View {
    let taken = content.scaleEffect(Motion.isLess ? 1 : gives, anchor: isFull ? .center : edge == .left ? .leading : .trailing).sensoryFeedback(.impact(weight: .medium), trigger: isEnough(pull)) { _, now in now }
    #if os(iOS)
    taken.background { TwoFingers(isAlone: isAlone || isFull, isOff: isOff, moves: moves, ends: ends) }
    #else
    taken.simultaneousGesture(MagnifyGesture(minimumScaleDelta: 0.04).onChanged { moves($0.magnification) }.onEnded { ends($0.magnification) }, isEnabled: !isOff)
    #endif
  }
}

#if os(iOS)
/// It listens at the window, as the one finger does that draws a card away (Watch.swift): rows, texts and buttons under the fingers would keep them else
private struct TwoFingers: UIViewRepresentable {
  let isAlone: Bool, isOff: Bool, moves: (CGFloat) -> Void, ends: (CGFloat) -> Void
  func makeUIView(context: Context) -> Under { Under() }
  func updateUIView(_ v: Under, context: Context) { (v.isAlone, v.isOff, v.moves, v.ends) = (isAlone, isOff, moves, ends) }
  final class Under: UIView, UIGestureRecognizerDelegate {
    var isAlone = true, isOff = false, moves: (CGFloat) -> Void = { _ in }, ends: (CGFloat) -> Void = { _ in }
    private lazy var pinch: UIPinchGestureRecognizer = { let p = UIPinchGestureRecognizer(target: self, action: #selector(goes)); p.delegate = self; return p }()
    override func willMove(toWindow new: UIWindow?) { super.willMove(toWindow: new); pinch.view?.removeGestureRecognizer(pinch); new?.addGestureRecognizer(pinch) }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    override func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
      guard g === pinch else { return super.gestureRecognizerShouldBegin(g) }
      // (something lies over the card, a menu or a picture: the fingers mean that)
      guard !isOff, pinch.numberOfTouches == 2, let w = window, w.rootViewController?.presentedViewController == nil else { return false }
      let here = (0..<2).filter { bounds.contains(pinch.location(ofTouch: $0, in: self)) }.count
      return here == 2 || here == 1 && isAlone
    }
    @objc private func goes() {
      switch pinch.state {
      case .began, .changed: moves(pinch.scale)
      case .ended: ends(pinch.scale)
      default: ends(1)
      }
    }
  }
}
#endif
