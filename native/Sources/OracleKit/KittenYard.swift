import OracleCore
import QuartzCore
import SwiftUI
#if os(macOS)
import AppKit
public typealias YardBase = NSView
#else
import UIKit
public typealias YardBase = UIView
#endif

/// Kittens that walk about on a page: on an iPad no app may stand over the others, so they walk in this one. The system moves each finished picture, which costs the app nothing; but the screen is put
/// together anew while one walks, so each rests longer than it walks, and with less motion or in Low Power Mode all stand still
public struct KittenYard: Equatable {
  public struct One: Equatable, Identifiable {
    /// name: on its tag; say: in place of it, when it calls
    /// does: what it does now, under its name
    public var id: String, pose: Parts.Mascot.Pose, say: String?, name: String?, colour: String?, does: String?
    /// Where its feet are, from the upper left, while its chat stands open
    public var perch: CGPoint?
    public init(id: String, pose: Parts.Mascot.Pose, say: String?, name: String?, colour: String?, does: String?, perch: CGPoint? = nil) { (self.id, self.pose, self.say, self.name, self.colour, self.does, self.perch) = (id, pose, say, name, colour, does, perch) }
  }
  let all: [One], isDark: Bool, pressed: (String) -> Void
  @MainActor public init(_ all: [One], isDark: Bool, pressed: @escaping (String) -> Void) { (self.all, self.isDark, self.pressed) = (all.filter { !Kittens.isAway($0.id) }, isDark, pressed) }
  public static func == (a: Self, b: Self) -> Bool { a.all == b.all && a.isDark == b.isDark }
}
#if os(macOS)
extension KittenYard: NSViewRepresentable {
  public func makeNSView(context: Context) -> KittenGround { KittenGround() }
  public func updateNSView(_ v: KittenGround, context: Context) { v.pressed = pressed; v.set(all, isDark: isDark) }
  public static func dismantleNSView(_ v: KittenGround, coordinator: ()) { v.clear() }
}
#else
extension KittenYard: UIViewRepresentable {
  public func makeUIView(context: Context) -> KittenGround { KittenGround() }
  public func updateUIView(_ v: KittenGround, context: Context) { v.pressed = pressed; v.set(all, isDark: isDark) }
  public static func dismantleUIView(_ v: KittenGround, coordinator: ()) { v.clear() }
}
#endif

public final class KittenGround: YardBase {
  /// smaller than on the Mac's screen: here it stands among things to read
  static let size = CGSize(width: 72, height: 92), speed = 60.0
  @MainActor private final class Walker {
    var one: KittenYard.One, mind: MascotMind, dice: MascotDice, task: Task<Void, Never>?
    let body = CALayer(), tag = CALayer()
    init(_ o: KittenYard.One) {
      one = o
      dice = MascotDice(o.id)
      let own = o.id.isEmpty ? MascotSpot(0.85) : dice.home(), home = (Boot.shared.isStage ? nil : Kittens.place(o.id)) ?? own
      mind = MascotMind(home: home, from: MascotSpot(dice.roll() < 0.5 ? 0 : 1, home.y))
      // (in the middle stands the button for an idea, at the left the one that turns the pages)
      mind.front = 0.72
    }
  }
  private var walkers: [String: Walker] = [:], isDark = false, laidOut = CGSize.zero
  var pressed: (String) -> Void = { _ in }
  /// in the person's hand
  private var held: Walker?, heldFrom = CGPoint.zero, isOver = false, isArmed = false
  /// where one is let go that shall not be there: to be seen only while one is in the hand
  private let bin = CALayer()

  override init(frame: CGRect) {
    super.init(frame: frame)
    Self.shown = self
    #if os(macOS)
    wantsLayer = true
    #else
    isAccessibilityElement = false
    addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))
    addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(dragged)))
    // the system drops running animations while the app is away
    NotificationCenter.default.addObserver(self, selector: #selector(again), name: UIApplication.willEnterForegroundNotification, object: nil)
    NotificationCenter.default.addObserver(self, selector: #selector(rest), name: UIApplication.didEnterBackgroundNotification, object: nil)
    #endif
  }
  required init?(coder: NSCoder) { nil }
  private var ground: CALayer? { layer }

  func set(_ all: [KittenYard.One], isDark dark: Bool) {
    let isNew = dark != isDark
    isDark = dark
    for o in all {
      if let w = walkers[o.id] {
        guard w.one != o || w.mind.pose == nil || isNew else { continue }
        let moves = w.one.perch != o.perch
        w.one = o
        dress(w)
        if held === w { continue }
        if w.mind.pose != o.pose { halt(w); _ = w.mind.sits(perch(o)); w.mind.stands(back(w.body.position)); play(w, w.mind.wants(o.pose)) } else if moves { halt(w); play(w, w.mind.sits(perch(o))) } else if w.task == nil { show(w, o.pose) }
      } else {
        let w = Walker(o)
        walkers[o.id] = w
        for l in [w.body, w.tag] { l.contentsScale = 2; l.contentsGravity = .resizeAspect }
        w.body.addSublayer(w.tag)
        ground?.addSublayer(w.body)
        dress(w)
        quietly { place(w, w.mind.at); show(w, o.pose) }
        _ = w.mind.sits(perch(o))
        play(w, w.mind.wants(o.pose))
      }
    }
    let ids = Set(all.map(\.id))
    for (id, w) in walkers where !ids.contains(id) && w.mind.pose != nil { halt(w); play(w, w.mind.leaves()) }
  }
  func clear() { for w in walkers.values { w.task?.cancel(); w.body.removeFromSuperlayer() }; walkers = [:] }

  // ── where ──
  /// (above it there is room for what stands over its head)
  private var way: CGSize { CGSize(width: max(1, bounds.width - Self.size.width), height: max(1, bounds.height - Self.size.height - 46)) }
  private func spot(_ s: MascotSpot) -> CGPoint {
    #if os(macOS)
    CGPoint(x: Self.size.width / 2 + way.width * s.x, y: Self.size.height / 2 + way.height * s.y)
    #else
    CGPoint(x: Self.size.width / 2 + way.width * s.x, y: bounds.height - Self.size.height / 2 - way.height * s.y)
    #endif
  }
  private func place(_ w: Walker, _ s: MascotSpot) { w.body.bounds = CGRect(origin: .zero, size: Self.size); w.body.position = spot(s) }
  private func back(_ p: CGPoint) -> MascotSpot {
    #if os(macOS)
    MascotSpot((p.x - Self.size.width / 2) / way.width, (p.y - Self.size.height / 2) / way.height)
    #else
    MascotSpot((p.x - Self.size.width / 2) / way.width, (bounds.height - Self.size.height / 2 - p.y) / way.height)
    #endif
  }
  private func quietly(_ f: () -> Void) { CATransaction.begin(); CATransaction.setDisableActions(true); f(); CATransaction.commit() }
  private func perch(_ o: KittenYard.One) -> MascotSpot? {
    guard let p = o.perch, bounds.height > 0 else { return nil }
    #if os(macOS)
    return back(CGPoint(x: p.x, y: bounds.height - p.y + Self.size.height / 2))
    #else
    return back(CGPoint(x: p.x, y: p.y - Self.size.height / 2))
    #endif
  }
  /// another size: each stands where it belongs in it, and goes on from there
  private func laid() {
    guard bounds.width > 0, bounds.size != laidOut else { return }
    laidOut = bounds.size
    for w in walkers.values { halt(w, keeps: false); if w.one.perch != nil { _ = w.mind.sits(perch(w.one)) }; quietly { place(w, w.mind.at) }; goesOn(w) }
  }
  #if os(macOS)
  public override func layout() { super.layout(); laid() }
  #else
  public override func layoutSubviews() { super.layoutSubviews(); laid() }
  @objc private func again() { for w in walkers.values where w.mind.pose != nil { halt(w, keeps: false); quietly { place(w, w.mind.at); show(w, w.one.pose) }; goesOn(w) } }
  @objc private func rest() { for w in walkers.values { halt(w) } }
  #endif

  // ── what ──
  private func dress(_ w: Walker) {
    // (at its open chat the card itself says that it waits; there its name stands beside it, clear of the buttons over its head)
    let isUp = w.one.perch != nil, says = w.one.say != nil && !isUp
    // (who calls stands before the others)
    w.body.zPosition = w.one.say != nil ? 1 : 0
    guard let words = (isUp ? nil : w.one.say) ?? w.one.name, let i = Kittens.words(words, does: w.one.does, says: says, isDark: isDark) else { w.tag.contents = nil; return }
    let s = CGSize(width: CGFloat(i.width) / 2, height: CGFloat(i.height) / 2)
    quietly {
      w.tag.contents = i
      w.tag.bounds = CGRect(origin: .zero, size: s)
      if isUp { w.tag.position = CGPoint(x: -s.width / 2 + 2, y: Self.size.height * 0.5); return }
      #if os(macOS)
      w.tag.position = CGPoint(x: Self.size.width / 2, y: Self.size.height + s.height / 2 + 2)
      #else
      w.tag.position = CGPoint(x: Self.size.width / 2, y: -s.height / 2 - 2)
      #endif
    }
  }
  private func show(_ w: Walker, _ p: Parts.Mascot.Pose) {
    quietly { w.body.contents = Kittens.picture(p.rawValue, w.one.colour) }
    w.body.removeAnimation(forKey: "pose")
    if !Rings.isStill, window != nil, let a = Kittens.moves(p, w.one.colour) { w.body.add(a, forKey: "pose") }
  }
  /// it stays where it is now
  private func halt(_ w: Walker, keeps: Bool = true) {
    w.task?.cancel()
    w.task = nil
    if keeps, w.body.animation(forKey: "walk") != nil, let p = w.body.presentation()?.position { let s = back(p); w.mind.stands(s); quietly { place(w, s) } }
    w.body.removeAllAnimations()
  }
  private func play(_ w: Walker, _ steps: [MascotMind.Step]) {
    w.task = Task { [weak self, weak w] in
      for s in steps {
        guard let self, let w, !Task.isCancelled else { return }
        switch s {
        case .show(let p): self.show(w, p)
        case .gone: w.body.removeFromSuperlayer(); if self.walkers[w.one.id] === w { self.walkers[w.one.id] = nil }; return
        case .walk(let to): let t = self.walk(w, to); if t > 0 { try? await Task.sleep(for: .seconds(t)) }
        }
      }
      guard let self, let w, !Task.isCancelled else { return }
      self.goesOn(w)
    }
  }
  /// who works sets out again after a rest
  private func goesOn(_ w: Walker) {
    guard w.mind.pose == .works else { w.task = nil; return }
    let pause = w.dice.rest()
    w.task = Task { [weak self, weak w] in
      try? await Task.sleep(for: .seconds(pause))
      guard let self, let w, !Task.isCancelled else { return }
      // (nothing walks where nobody sees it; it looks again after the next rest)
      if Rings.isStill || self.window == nil { self.goesOn(w) } else { self.play(w, w.mind.wanders(to: w.dice.next(from: w.mind.at.x))) }
    }
  }
  /// the seconds it takes
  private func walk(_ w: Walker, _ to: MascotSpot) -> Double {
    let from = w.body.position, end = spot(to), t = hypot(end.x - from.x, end.y - from.y) / Self.speed
    quietly { w.body.position = end }
    guard !Rings.isStill, window != nil, bounds.width > 0, t > 0.1 else { return 0 }
    let go = CABasicAnimation(keyPath: "position")
    (go.fromValue, go.toValue, go.duration, go.preferredFrameRateRange) = (from, end, t, CAFrameRateRange(minimum: 24, maximum: 60, preferred: 30))
    let steps = Kittens.loop(Kittens.frames("walk", w.one.colour, isLeft: end.x < from.x))
    steps.repeatDuration = t
    w.body.removeAnimation(forKey: "pose")
    w.body.add(go, forKey: "walk")
    w.body.add(steps, forKey: "feet")
    return t
  }

  /// the person puts it down here, and it walks at that height from then on
  /// into the bin: it is gone at once
  private func threw(_ w: Walker) { Kittens.throwAway(w.one.id); w.task?.cancel(); w.body.removeFromSuperlayer(); walkers[w.one.id] = nil }
  public func throwsOne() { if let w = walkers.values.first(where: { $0.mind.pose == .calls }) ?? walkers.values.first { threw(w) } }
  private func put(_ w: Walker, _ s: MascotSpot) { halt(w, keeps: false); w.mind.put(s); Kittens.keep(s, w.one.id); quietly { place(w, s) }; if let p = w.mind.pose { show(w, p) }; goesOn(w) }
  /// for a check: the one that calls, put there
  public func put(_ s: MascotSpot) { if let w = walkers.values.first(where: { $0.mind.pose == .calls }) ?? walkers.values.first { put(w, s) } }

  // ── from the hand: only on a kitten, all else belongs to what lies behind ──
  private func who(_ p: CGPoint) -> Walker? { walkers.values.first { ($0.body.presentation() ?? $0.body).frame.insetBy(dx: -4, dy: -4).contains(p) } }
  #if os(macOS)
  public override func hitTest(_ p: NSPoint) -> NSView? { who(superview.map { convert(p, from: $0) } ?? p) == nil ? nil : self }
  // (on a Mac this ground is there for checks alone: no dragging)
  public override func mouseUp(with e: NSEvent) { if let w = who(convert(e.locationInWindow, from: nil)) { pressed(w.one.id) } }
  #else
  public override func point(inside p: CGPoint, with event: UIEvent?) -> Bool { who(p) != nil }
  @objc private func dragged(_ g: UIPanGestureRecognizer) {
    switch g.state {
    case .began:
      let p = g.location(in: self), t = g.translation(in: self)
      guard let w = who(CGPoint(x: p.x - t.x, y: p.y - t.y)) ?? who(p) else { return }
      halt(w)
      (held, heldFrom) = (w, w.body.position)
      w.body.zPosition = 2
      show(w, .idle)
      (isOver, isArmed) = (false, false)
      quietly {
        bin.contentsScale = 2
        bin.contents = Kittens.bin(isOpen: false)
        bin.frame = CGRect(x: bounds.midX - Kittens.binSize / 2, y: bounds.height - 24 - Kittens.binSize, width: Kittens.binSize, height: Kittens.binSize)
        bin.zPosition = 1.5
        ground?.addSublayer(bin)
      }
    case .changed:
      guard let w = held else { return }
      let t = g.translation(in: self)
      quietly { place(w, back(CGPoint(x: heldFrom.x + t.x, y: heldFrom.y + t.y))) }
      // (it counts only after the kitten was somewhere else: one that stood right there is not thrown away by a small push)
      let far = hypot(w.body.position.x - bin.position.x, w.body.position.y - bin.position.y)
      if far > Kittens.near { isArmed = true }
      let now = isArmed && far < Kittens.near
      if now != isOver { isOver = now; quietly { bin.contents = Kittens.bin(isOpen: now) } }
    case .ended, .cancelled, .failed:
      guard let w = held else { return }
      held = nil
      bin.removeFromSuperlayer()
      if isOver, g.state == .ended { threw(w); return }
      w.body.zPosition = w.one.say != nil ? 1 : 0
      put(w, back(w.body.position))
    default: break
    }
  }
  @objc private func tapped(_ g: UITapGestureRecognizer) { if let w = who(g.location(in: self)) { pressed(w.one.id) } }
  #endif

  /// for a check
  public private(set) static weak var shown: KittenGround?
  public var told: String { walkers.values.sorted { $0.one.id < $1.one.id }.map { "\($0.one.name ?? "-") \($0.mind.pose?.rawValue ?? "leaves") at \(String(format: "%.2f", $0.mind.at.x)) high \(String(format: "%.2f", $0.mind.at.y)) \($0.body.animation(forKey: "walk") != nil ? "walks" : "stands") \($0.one.colour ?? "-") does \($0.one.does ?? "-")" }.joined(separator: " | ") }
}
