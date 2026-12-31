import OracleCore
import OracleKit
import SwiftUI

// A finger that comes in from outside of the screen, at the edge where the last card went, draws that card out: it stays under the finger, as far as it is wide, and the page lies still beneath it. Let go
// past a third of its width, or with a push, it stands there and the page makes room; else it goes back. One need not hit its face. (While a card is open the finger means other things)

/// the card that is under such a finger. x: how much of it has come in
@MainActor @Observable final class Inward {
  let w: Watch, side: Watch.Side, back: () -> Void
  var x: CGFloat = 0
  init(_ w: Watch, _ side: Watch.Side, back: @escaping () -> Void) { (self.w, self.side, self.back) = (w, side, back) }
}
private func still(_ then: () -> Void) { var t = Transaction(); t.disablesAnimations = true; withTransaction(t, then) }

extension Desk {
  /// (all but the card itself stands as if it were not there yet)
  func rests(_ width: CGFloat) -> Ground { pull == nil ? ground(width) : Ground() }
  /// is there a card that waits at this edge, and nothing that lies over the page?
  func canPull(_ side: Watch.Side) -> Bool {
    guard pull == nil, cards.isEmpty, horn == nil, opener == nil, slate.near == nil, seek == nil, many == nil, !menu.isOpen, !(list == .tasks && pad.isOver), !pad.hasIdea else { return false }
    return lastShut.map { $0.edge == side } ?? (waiting(at: side) != nil)
  }
  private func waiting(at side: Watch.Side) -> Watch? { (lastAway ?? faces.filter { $0.stand == .away && !$0.isPin }.max { $0.used < $1.used }).flatMap { $0.side == side ? $0 : nil } }
  func beginsPull(_ side: Watch.Side) {
    guard canPull(side) else { return }
    if let c = lastShut {
      still { read(c.s, beside: false); corner.edge = side; pull = Inward(corner, side) { [weak self] in guard let self else { return }; leave(corner); lastShut = c } }
    } else if let w = waiting(at: side), let s = w.session {
      still {
        let was = (w.stand, w.high)
        hears(s)
        let o = card(for: s, beside: false)
        o.stand = .open
        o.edge = side
        pull = Inward(o, side) { [weak self] in o.stand = was.0; o.high = was.1; self?.lastAway = o }
      }
    }
  }
  func pulls(_ x: CGFloat) { guard let p = pull else { return }; let full = Hand.bar + Hand.inset; p.x = x < full ? max(0, x) : full + min(10, (x - full) * 0.08) }
  /// push: how fast it went inwards, points a second
  func endsPull(_ push: CGFloat) {
    guard let p = pull else { return }
    if p.x + push * 0.15 > (Hand.bar + Hand.inset) * 0.34, push > -250 {
      withAnimation(Motion.isLess ? nil : .spring(duration: 0.34, bounce: 0.12)) { pull = nil; lastAway = nil; lastShut = nil; evens() }
    } else {
      withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { p.x = 0 }
      // (the end of an animation is not always told: by the clock)
      Task { @MainActor [weak self] in try? await Task.sleep(for: .seconds(Motion.isLess ? 0 : 0.21)); guard let self, pull === p else { return }; still { p.back(); self.pull = nil; self.evens() } }
    }
  }
}

#if os(iOS)
struct EdgePull: UIViewRepresentable {
  let desk: Desk
  func makeUIView(context: Context) -> Ear { let v = Ear(); v.isUserInteractionEnabled = false; v.desk = desk; return v }
  func updateUIView(_ v: Ear, context: Context) { v.desk = desk }
  final class Ear: UIView, UIGestureRecognizerDelegate {
    weak var desk: Desk?
    private var side = Watch.Side.right
    /// a finger from outside is first seen a few points inside. Nothing is drawn or kept free for it: whatever stands there is pressed and scrolled as ever
    // (a quick finger is seen first some thirty points inside. On the half face itself it may begin anywhere)
    private static let rim: CGFloat = 34, grip: CGFloat = 64
    // (an ordinary pan that asks where it began: the system's own for the edge of the screen never came in a window of an iPad)
    /// (a list or a canvas under the finger may have taken it a moment before: that does not keep this one from it)
    private final class Pan: UIPanGestureRecognizer { override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false } }
    private lazy var pan: UIPanGestureRecognizer = { let g = Pan(target: self, action: #selector(goes)); g.maximumNumberOfTouches = 1; g.delegate = self; return g }()
    override func willMove(toWindow new: UIWindow?) { super.willMove(toWindow: new); pan.view?.removeGestureRecognizer(pan); new?.addGestureRecognizer(pan) }
    override func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
      guard g === pan else { return super.gestureRecognizerShouldBegin(g) }
      guard let desk, let w = window, w.rootViewController?.presentedViewController == nil else { return false }
      let t = pan.translation(in: w), now = pan.location(in: w), at = CGPoint(x: now.x - t.x, y: now.y - t.y), side: Watch.Side = at.x < w.bounds.midX ? .left : .right
      let deep = side == .left ? at.x : w.bounds.maxX - at.x, inwards = side == .left ? t.x : -t.x
      guard inwards > 0, inwards > abs(t.y) * 0.8, deep <= (holds(at, side) ? Self.grip : Self.rim) else { return false }
      // (another face that is drawn out from there is meant itself)
      let room = CGRect(origin: .zero, size: w.bounds.size)
      if !desk.isPhone, Sides.places(desk.placed, last: desk.lastAway, room).contains(where: { id, p in abs(p.y - at.y) < 40 && desk.placed.contains { $0.id == id && $0 !== desk.lastAway && $0.side == side } }) { return false }
      self.side = side
      return desk.canPull(side)
    }
    /// is it the half face that waits there?
    private func holds(_ at: CGPoint, _ side: Watch.Side) -> Bool {
      guard let desk, let w = window, let last = desk.lastAway, last.side == side else { return false }
      return Sides.places(desk.placed, last: last, CGRect(origin: .zero, size: w.bounds.size))[last.id].map { abs($0.y - at.y) < 54 } ?? false
    }
    // whatever lies under the finger waits until it is known that it is not ours: that is a few points of its way
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
      guard let w = window, let desk, !(other is UIScreenEdgePanGestureRecognizer) else { return false }
      let at = g.location(in: w), side: Watch.Side = at.x < w.bounds.midX ? .left : .right, deep = side == .left ? at.x : w.bounds.maxX - at.x
      return deep <= (holds(at, side) ? Self.grip : Self.rim) && desk.canPull(side)
    }
    /// what had begun under the finger is broken off: nothing scrolls along, and nothing is pressed when it is lifted
    private func frees() {
      guard let w = window else { return }
      for v in sequence(first: w.hitTest(pan.location(in: w), with: nil) ?? w, next: \.superview) { for g in v.gestureRecognizers ?? [] where g !== pan && g.isEnabled { g.isEnabled = false; g.isEnabled = true } }
    }
    @objc private func goes() {
      guard let desk, let w = window else { return }
      let at = pan.location(in: w).x, x = side == .left ? at : w.bounds.maxX - at, v = pan.velocity(in: w).x
      switch pan.state {
      case .began: frees(); UIImpactFeedbackGenerator(style: .light).impactOccurred(); desk.beginsPull(side); desk.pulls(x)
      case .changed: desk.pulls(x)
      case .ended: desk.endsPull(side == .left ? v : -v)
      default: desk.pulls(0); desk.endsPull(-1000)
      }
    }
  }
}
#endif
