import OracleCore
import OracleKit
import SwiftUI

// A card is torn open: two fingers, or two hands, take it and go apart. Its edge goes along with them, point by point, over the page. Let go, and it snaps: open to the whole
// screen, or back. The same the other way round for one that fills the screen. A quick pull is enough, however short. The button in its head does it without hands.
//
// So that it keeps up with the hands, only the shell of the card grows with each frame: the words of the chat keep the width they had (`talk`), and are set anew once: when it snaps open, or as soon as it gets
// smaller than they are.

/// a card in two hands. p: 0 where it stands beside the page, 1 the whole screen
@MainActor @Observable final class Tear {
  let w: Watch, base: CGFloat, full: CGFloat, from: CGFloat
  var p: CGFloat
  var talk: CGFloat
  var hides = false
  /// (taken again before it had come to rest: what the first time still wants to do is not done)
  @ObservationIgnored var turn = 0
  init(_ w: Watch, base: CGFloat, full: CGFloat, isFull: Bool) { (self.w, self.base, self.full, from, p) = (w, base, full, isFull ? 1 : 0, isFull ? 1 : 0); talk = 0; talk = column(isFull ? 1 : 0) }
  func column(_ at: CGFloat) -> CGFloat { at == 1 ? min(Hand.talk, full) : base }
  var span: CGFloat { max(1, full - base) }
}
extension Hand { static let talk: CGFloat = 860 }

private func still(_ then: () -> Void) { var t = Transaction(); t.disablesAnimations = true; withTransaction(t, then) }

extension Desk {
  /// what fills the screen and is in nobody's hands: a torn one lies over the page, which is there again
  var laidFull: Watch? { tear == nil ? filled : nil }
  /// how wide a card is on this ground
  func wide(_ ground: Ground, _ all: CGFloat, alone: Bool = false) -> CGFloat { ground.isFull ? alone ? all - 2 * Hand.inset : (all - 3 * Hand.inset) / 2 : ground.isOver ? min(Hand.card.width, all - 2 * (all < 600 ? 12 : Hand.corner)) : Hand.bar }

  /// where it was when the hands took it. nil: it cannot be taken
  func tears(_ w: Watch) -> CGFloat? {
    if let t = tear { guard t.w === w else { return nil }; t.turn += 1; return t.p }
    let isFull = filled === w
    guard !Solo.isOn, cards.contains(where: { $0 === w }) else { return nil }
    let base = wide(under(width), width), full = width - 2 * Hand.inset
    guard full - base > 60 else { return nil }
    // (the page is there at once, it does not fade in under the hands)
    still { self.tear = Tear(w, base: base, full: full, isFull: isFull) }
    #if os(iOS)
    Beats.shared.begins(w.isScreen ? "screen" : w.isMission ? "mission" : w.isCanvas ? "canvas" : "chat") { [weak self] in self?.tear != nil }
    #endif
    return tear?.p
  }
  /// so many points the hands are farther apart than at the beginning
  func tears(by far: CGFloat, since was: CGFloat) {
    guard let t = tear else { return }
    let p = was + far / t.span
    t.p = p > 1 ? 1 + min(0.012, (p - 1) * 0.05) : p < 0 ? max(-0.05, p * 0.15) : p
    // (as wide as the screen they would run out over the edges of a card that gets smaller)
    if t.base + t.p * t.span < t.talk - 24 { narrows(t) }
  }
  /// on the way to a small card its words are set for that width at once, and not when it has come to rest
  private func narrows(_ t: Tear) {
    guard t.talk != t.base else { return }
    still { t.hides = true; t.talk = t.base }
    withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.16)) { t.hides = false }
  }
  /// They let go. push: how fast they went apart, points a second. grew: how many times as far apart as at the beginning. (Two fingers that came down close together go no long way)
  /// The button in its head, and Esc: the same way as in two hands, so its words keep their width on the way and are set once
  func opens(_ w: Watch) {
    guard !Solo.isOn else { return }
    let to: CGFloat = filled === w ? 0 : 1
    guard !Motion.isLess, tears(w) != nil else { return fills(w) }
    letsGo(0, to: to)
    if w.focus.hasCursor { w.focus.call() }
  }
  func letsGo(_ push: CGFloat, grew: CGFloat = 1, to end: CGFloat? = nil) {
    guard let t = tear else { return }
    let far = t.p + push * 0.16 / t.span, to: CGFloat = end ?? (t.from == 0 ? far > 0.2 || grew > 1.5 && push > -100 ? 1 : 0 : far < 0.8 || grew < 0.66 && push < 100 ? 0 : 1), rest = to - t.p, turn = t.turn
    // (as fast as the hands were, it goes on)
    let speed = abs(rest) < 0.02 ? 0 : max(-4, min(18, push / t.span / rest))
    // It snaps first, and nothing else is done meanwhile. At rest its words get their new width, once, and then the page may go
    let ours = { [weak self] in self?.tear === t && t.turn == turn }
    if to == 0 { narrows(t) }
    let rests = { [weak self] in
      guard let self, ours() else { return }
      let moved = t.talk != t.column(to)
      still { if moved { t.hides = true; t.talk = t.column(to) } }
      withAnimation(Motion.isLess || !moved ? nil : .easeOut(duration: 0.14)) { t.hides = false } completion: {
        guard ours() else { return }
        still { self.filling = to == 1 ? t.w : nil; self.tear = nil }
        if !Hand.hasTouch { t.w.focus.call() }
      }
    }
    // (The end of an animation is not always told: another card may have come into its place, or the app was away. It must not stay in between, with words as wide as the screen in a small card)
    Task { @MainActor [weak self] in
      try? await Task.sleep(for: .seconds(0.7))
      guard let self, ours() else { return }
      still { t.p = to; t.talk = t.column(to); t.hides = false; self.filling = to == 1 ? t.w : nil; self.tear = nil }
    }
    if Motion.isLess { t.p = to; rests() } else { withAnimation(.interpolatingSpring(duration: end == nil ? 0.24 : 0.32, bounce: end == nil ? 0.14 : 0.06, initialVelocity: speed), completionCriteria: .logicallyComplete) { t.p = to } completion: { rests() } }
  }
}

/// where a card stands, beside the page and as the whole screen
struct Stand { var wide: CGFloat, tall: CGFloat?, top: CGFloat, foot: CGFloat, side: CGFloat, inner: CGFloat }

/// Puts it there, or anywhere between. Only this is reckoned anew while the hands move
struct Stands: ViewModifier {
  let desk: Desk, w: Watch?, left: Bool, here: Stand, full: Stand
  func body(content: Content) -> some View {
    let p = w.flatMap { w in desk.tear.flatMap { $0.w === w ? $0.p : nil } } ?? 0
    func at(_ k: KeyPath<Stand, CGFloat>) -> CGFloat { p == 0 ? here[keyPath: k] : here[keyPath: k] + (full[keyPath: k] - here[keyPath: k]) * p }
    let tall = here.tall.map { $0 + ((full.tall ?? $0) - $0) * p }
    return content.frame(width: max(0, at(\.wide)), height: tall.map { max(0, $0) }).frame(maxHeight: tall == nil ? .infinity : nil)
      .padding(.top, at(\.top)).padding(.bottom, at(\.foot)).padding(.horizontal, at(\.side)).padding(left ? .leading : .trailing, at(\.inner))
      // (drawn out from the edge of the screen: so much of it is still outside)
      .offset(x: desk.pull.flatMap { $0.w === w ? (here.wide + here.side + 6 - $0.x) * ($0.side == .left ? -1 : 1) : nil } ?? 0)
  }
}
/// the page steps back as far as the card has come over it
struct TearShade: View {
  let desk: Desk
  var body: some View { if let t = desk.tear { T.page.opacity(0.7 * max(0, min(1, t.p))).ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true) } }
}

extension View {
  /// isAlone: no other card is open, so one of the hands may stand on the page beside it. isOff: what is shown in the card has two fingers of its own
  /// head: only so far down is it taken by two fingers; below it they mean what is shown there, a canvas that has a zoom of its own
  func tornOpen(_ desk: Desk, _ w: Watch, isAlone: Bool, head: CGFloat? = nil, isOff: Bool) -> some View { modifier(TornOpen(desk: desk, w: w, isAlone: isAlone, head: head, isOff: isOff)) }
}

private struct TornOpen: ViewModifier {
  let desk: Desk, w: Watch, isAlone: Bool, head: CGFloat?, isOff: Bool
  @State private var was: CGFloat?
  #if os(macOS)
  @State private var last: (at: Date, far: CGFloat, push: CGFloat)?
  #endif
  func body(content: Content) -> some View {
    #if os(iOS)
    content.background { TwoFingers(isAlone: isAlone, head: head, isOff: isOff, begins: { was = desk.tears(w); return was != nil }, moves: { if let was { desk.tears(by: $0, since: was) } }, ends: { was = nil; if desk.tear?.w === w { desk.letsGo($0, grew: $1) } }) }
    #else
    // (a trackpad says how much larger, not how far: twice as large is about the whole way)
    content.simultaneousGesture(MagnifyGesture(minimumScaleDelta: 0.02).onChanged { g in
      if was == nil, let head, g.startLocation.y > head { return }
      if was == nil { was = desk.tears(w); last = nil }
      guard let was, let t = desk.tear else { return }
      let far = (g.magnification - 1) * t.span * (g.magnification < 1 ? 1.6 : 1), now = Date.now
      if let l = last, now.timeIntervalSince(l.at) > 0.004 { last = (now, far, (far - l.far) / now.timeIntervalSince(l.at)) } else if last == nil { last = (now, far, 0) }
      desk.tears(by: far, since: was)
    }.onEnded { _ in if was != nil { was = nil; desk.letsGo(last?.push ?? 0) } }, isEnabled: !isOff)
    #endif
  }
}

#if os(iOS)
/// It listens at the window, as the one finger does that draws a card away (Watch.swift): rows, texts and buttons under the fingers would keep them else
private struct TwoFingers: UIViewRepresentable {
  let isAlone: Bool, head: CGFloat?, isOff: Bool, begins: () -> Bool, moves: (CGFloat) -> Void, ends: (_ push: CGFloat, _ grew: CGFloat) -> Void
  func makeUIView(context: Context) -> Under { Under() }
  func updateUIView(_ v: Under, context: Context) { (v.isAlone, v.head, v.isOff, v.begins, v.moves, v.ends) = (isAlone, head, isOff, begins, moves, ends) }
  final class Under: UIView, UIGestureRecognizerDelegate {
    var isAlone = true, head: CGFloat?, isOff = false, begins: () -> Bool = { false }, moves: (CGFloat) -> Void = { _ in }, ends: (_ push: CGFloat, _ grew: CGFloat) -> Void = { _, _ in }
    private lazy var pinch: UIPinchGestureRecognizer = { let p = UIPinchGestureRecognizer(target: self, action: #selector(goes)); p.delegate = self; return p }()
    private let tick = UIImpactFeedbackGenerator(style: .medium)
    /// how far apart they were when it began, and the last few places, for how fast they are when they let go
    private var zero: CGFloat = 0, trail: [(at: CFTimeInterval, far: CGFloat)] = [], isOurs = false
    override func willMove(toWindow new: UIWindow?) {
      super.willMove(toWindow: new)
      // (its card is taken out from under the fingers: nobody else would let go of it)
      if new == nil, isOurs { isOurs = false; let e = ends; Task { @MainActor in e(0, 1) } }
      pinch.view?.removeGestureRecognizer(pinch); new?.addGestureRecognizer(pinch)
    }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    override func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
      guard g === pinch else { return super.gestureRecognizerShouldBegin(g) }
      // (something lies over the card, a menu or a picture: the fingers mean that)
      guard !isOff, pinch.numberOfTouches == 2, let w = window, w.rootViewController?.presentedViewController == nil else { return false }
      let at = (0..<2).map { pinch.location(ofTouch: $0, in: self) }.filter(bounds.contains), here = at.count
      if let head, at.contains(where: { $0.y > head }) { return false }
      return here == 2 || here == 1 && isAlone
    }
    private var apart: CGFloat? {
      guard pinch.numberOfTouches >= 2 else { return nil }
      let a = pinch.location(ofTouch: 0, in: window), b = pinch.location(ofTouch: 1, in: window)
      return hypot(a.x - b.x, a.y - b.y)
    }
    /// what had begun under the two fingers is broken off: no page scrolls along, and nothing is pressed when they are lifted
    private func frees() {
      guard let w = window else { return }
      for i in 0..<pinch.numberOfTouches {
        for v in sequence(first: w.hitTest(pinch.location(ofTouch: i, in: w), with: nil) ?? w, next: \.superview) { for g in v.gestureRecognizers ?? [] where g !== pinch && g.isEnabled { g.isEnabled = false; g.isEnabled = true } }
      }
    }
    @objc private func goes() {
      switch pinch.state {
      case .began:
        guard let d = apart, begins() else { isOurs = false; return }
        (isOurs, zero, trail) = (true, d, [(CACurrentMediaTime(), 0)]); tick.prepare(); frees()
      case .changed:
        // (one finger is lifted before the other: it stays where it was)
        guard isOurs, let d = apart else { return }
        trail.append((CACurrentMediaTime(), d - zero)); if trail.count > 5 { trail.removeFirst() }
        moves(d - zero)
      case .ended:
        guard isOurs else { return }
        isOurs = false
        let push = trail.first.flatMap { a in trail.last.map { b in b.at - a.at > 0.004 && CACurrentMediaTime() - b.at < 0.09 ? (b.far - a.far) / (b.at - a.at) : 0 } } ?? 0
        tick.impactOccurred(); ends(push, max(1, zero + (trail.last?.far ?? 0)) / max(1, zero))
      default: if isOurs { isOurs = false; ends(0, 1) }
      }
    }
  }
}
#endif

#if os(iOS)
/// How smooth it was: while a card changes its size, and only then, it counts the frames that came too late. The last twenty stand in the app's settings ("beats"), for
/// whoever looks for what jerks on the real device: "tab frames late longest(ms)"
@MainActor final class Beats: NSObject {
  static let shared = Beats()
  private var link: CADisplayLink?, last: CFTimeInterval = 0, frames = 0, late = 0, longest: CFTimeInterval = 0, what = "", goesOn: () -> Bool = { false }
  func begins(_ what: String, _ goesOn: @escaping () -> Bool) {
    guard link == nil else { return }
    (self.what, self.goesOn, last, frames, late, longest) = (what, goesOn, 0, 0, 0, 0)
    link = CADisplayLink(target: self, selector: #selector(beat)); link?.add(to: .main, forMode: .common)
  }
  @objc private func beat(_ l: CADisplayLink) {
    if last > 0 { let d = l.timestamp - last; frames += 1; longest = max(longest, d); if d > l.duration * 1.6 { late += 1 } }
    last = l.timestamp
    guard !goesOn() else { return }
    l.invalidate(); link = nil
    let all = UserDefaults.standard.stringArray(forKey: "beats") ?? []
    UserDefaults.standard.set(Array((all + ["\(what) \(frames) \(late) \(Int(longest * 1000))"]).suffix(20)), forKey: "beats")
  }
}
#endif
