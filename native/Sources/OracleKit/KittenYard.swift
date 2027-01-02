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

/// Kittens that stand on a page: on an iPad no app may stand over the others, so they stand in this one. Each is a finished picture that the system moves, and it moves only when something happens
public struct KittenYard: Equatable {
  public struct One: Equatable, Identifiable {
    /// name: on its tag; say: in place of it, when it calls
    /// does: what it does now, under its name
    public var id: String, pose: Parts.Mascot.Pose, say: String?, name: String?, colour: String?, does: String?, kind: Doing.Kind?
    /// Where its feet are, from the upper left, while its chat stands open
    public var perch: CGPoint?
    public init(id: String, pose: Parts.Mascot.Pose, say: String?, name: String?, colour: String?, does: String?, kind: Doing.Kind?, perch: CGPoint? = nil) { (self.id, self.pose, self.say, self.name, self.colour, self.does, self.kind, self.perch) = (id, pose, say, name, colour, does, kind, perch) }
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
  static let size = CGSize(width: 72, height: 92), speed = 90.0
  @MainActor private final class Walker {
    var one: KittenYard.One, mind: MascotMind, task: Task<Void, Never>?
    let body = CALayer(), tag = CALayer()
    init(_ o: KittenYard.One, _ home: MascotSpot) { (one, mind) = (o, MascotMind(home: home)) }
  }
  private var walkers: [String: Walker] = [:], isDark = false, laidOut = CGSize.zero, later: [KittenYard.One]?
  /// the one that walks now: never two at a time, that makes one dizzy. The next one waits where it stands
  private weak var walks: Walker?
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
    later = nil
    isDark = dark
    for o in all {
      if let w = walkers[o.id] {
        guard w.one != o || w.mind.pose == nil || isNew else { continue }
        let moves = w.one.perch != o.perch, isOther = w.one.kind != o.kind
        w.one = o
        dress(w)
        if held === w { continue }
        if w.mind.pose != o.pose { halt(w); _ = w.mind.sits(perch(o)); w.mind.stands(back(w.body.position)); play(w, w.mind.wants(o.pose)) } else if moves { halt(w); play(w, w.mind.sits(perch(o))) } else if isOther, w.task == nil { show(w, o.pose) }
      } else {
        guard bounds.width > 0 else { later = all; return }
        let w = Walker(o, (Boot.shared.isStage ? nil : Kittens.place(o.id)) ?? Kittens.free(walkers.values.map(\.mind.home), way: way, isRight: false, high: 78))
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
    for (id, w) in walkers where !ids.contains(id) && w !== held { w.task?.cancel(); w.body.removeFromSuperlayer(); walkers[id] = nil }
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
  private func place(_ w: Walker, _ s: MascotSpot) { w.body.bounds = CGRect(origin: .zero, size: Self.size); w.body.position = spot(s); keepsIn(w) }
  /// what stands over its head stays on the page, also when it stands at the edge itself
  private func keepsIn(_ w: Walker) {
    guard w.one.perch == nil, bounds.width > 0 else { return }
    let half = w.tag.bounds.width / 2 + 8, left = w.body.position.x - Self.size.width / 2
    w.tag.position.x = min(max(Self.size.width / 2, half - left), max(half, bounds.width - half) - left)
  }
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
    for w in walkers.values { halt(w, keeps: false); if w.one.perch != nil { _ = w.mind.sits(perch(w.one)) }; quietly { place(w, w.mind.at) } }
    if let l = later { later = nil; set(l, isDark: isDark) }
  }
  #if os(macOS)
  public override func layout() { super.layout(); laid() }
  #else
  public override func layoutSubviews() { super.layoutSubviews(); laid() }
  @objc private func again() { for w in walkers.values where w.mind.pose != nil { halt(w, keeps: false); quietly { place(w, w.mind.at); show(w, w.one.pose) } } }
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
      keepsIn(w)
    }
  }
  private func show(_ w: Walker, _ p: Parts.Mascot.Pose) {
    quietly { w.body.contents = Kittens.picture(Kittens.look(p, w.one.kind), w.one.colour) }
    w.body.removeAnimation(forKey: "pose")
    if !Rings.isStill, window != nil, let a = Kittens.moves(p, w.one.colour, w.one.kind) { w.body.add(a, forKey: "pose") }
  }
  /// it stays where it is now
  private func halt(_ w: Walker, keeps: Bool = true) {
    w.task?.cancel()
    w.task = nil
    if walks === w { walks = nil }
    // (one that still waits for its turn stands where it is, and not where it wants to go)
    if keeps { let s = back(w.body.animation(forKey: "walk") == nil ? w.body.position : w.body.presentation()?.position ?? w.body.position); w.mind.stands(s); quietly { place(w, s) } }
    w.body.removeAllAnimations()
  }
  private func play(_ w: Walker, _ steps: [MascotMind.Step]) {
    w.task = Task { [weak self, weak w] in
      for s in steps {
        guard let self, let w, !Task.isCancelled else { return }
        switch s {
        case .show(let p): self.show(w, p)
        case .walk(let to):
          while self.waits(w), !Task.isCancelled { try? await Task.sleep(for: .milliseconds(150)) }
          guard !Task.isCancelled else { return }
          self.walks = w
          let t = self.walk(w, to)
          if t > 0 { try? await Task.sleep(for: .seconds(t)) }
          if !Task.isCancelled, self.walks === w { self.walks = nil }
        }
      }
      if !Task.isCancelled { w?.task = nil }
    }
  }
  /// Another one is on its way; and whoever goes to the chat that was just opened goes before one that only walks home
  private func waits(_ w: Walker) -> Bool { (walks != nil && walks !== w) || (w.one.perch == nil && walkers.values.contains { $0 !== w && $0.one.perch != nil && $0.task != nil }) }
  /// the seconds it takes
  private func walk(_ w: Walker, _ to: MascotSpot) -> Double {
    let from = w.body.position, end = spot(to), t = hypot(end.x - from.x, end.y - from.y) / Self.speed
    quietly { w.body.position = end; keepsIn(w) }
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

  /// into the bin: it is gone at once
  private func threw(_ w: Walker) { Kittens.throwAway(w.one.id); w.task?.cancel(); w.body.removeFromSuperlayer(); walkers[w.one.id] = nil }
  public func throwsOne() { if let w = walkers.values.first(where: { $0.mind.pose == .calls }) ?? walkers.values.first { threw(w) } }
  /// the person puts it down here, and here it stays
  private func put(_ w: Walker, _ s: MascotSpot) { halt(w, keeps: false); w.mind.put(s); Kittens.keep(s, w.one.id); quietly { place(w, s) }; if let p = w.mind.pose { show(w, p) } }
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
      // (the fingers have it by the neck)
      (held, heldFrom) = (w, CGPoint(x: p.x - t.x - (Kittens.nape.x - 0.5) * Self.size.width, y: p.y - t.y - (Kittens.nape.y - 0.5) * Self.size.height))
      w.body.zPosition = 2
      w.body.removeAnimation(forKey: "pose")
      quietly { w.body.contents = Kittens.picture("held", w.one.colour) }
      if !Motion.isLess { w.body.add(Kittens.swings(w.one.colour), forKey: "pose") }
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
      w.body.removeAnimation(forKey: "pose")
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
