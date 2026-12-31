#if os(iOS)
import SwiftUI
import UIKit

// The marks that move while an oracle works. The system turns them, not this app: that costs the app nothing, but the screen is put together anew in every frame for as long
// as one of them moves (Rings.swift says what is done about it). With "Reduce Motion" and in Low Power Mode they stand still.

/// a part of a ring, turning
public struct SpinArc: UIViewRepresentable {
  let color: Color, width: CGFloat, part: Double, seconds: Double
  public init(_ color: Color, width: CGFloat = 1.5, part: Double = 0.7, seconds: Double = 1.2) { self.color = color; self.width = width; self.part = part; self.seconds = seconds }
  public func makeUIView(context: Context) -> Moving { Moving() }
  public func updateUIView(_ v: Moving, context: Context) {
    let width = width, part = part, seconds = seconds
    v.set(color: UIColor(color), key: "\(width) \(part) \(seconds)") { box, color, scale in [Rings.turning(Rings.arc(box, width: width, part: part, color: color, scale: scale), box, scale: scale, seconds: seconds, back: false)] }
  }
}

/// A light round something at work that comes and goes, slowly, and never moves. It is one finished picture (Rings.swift), and the window server fades it, at the pace of the rings. Where rings stand still it is simply there
public struct Glow: UIViewRepresentable {
  let color: Color, corner: CGFloat, reach: CGFloat, seconds: Double
  public init(_ color: Color, corner: CGFloat = 12, reach: CGFloat = 14, seconds: Double = 3.6) { (self.color, self.corner, self.reach, self.seconds) = (color, corner, reach, seconds) }
  public func makeUIView(context: Context) -> Moving { Moving() }
  public func updateUIView(_ v: Moving, context: Context) {
    let seconds = seconds, corner = corner, reach = reach
    v.set(color: UIColor(color), key: "glow \(corner) \(reach) \(seconds)") { box, color, scale in
      let l = CALayer()
      l.frame = CGRect(origin: .zero, size: box).insetBy(dx: -reach, dy: -reach)
      (l.contents, l.contentsScale, l.opacity) = (Rings.glow(box, corner: corner, reach: reach, color: color, scale: scale), scale, 0.6)
      // (it stands still here: a light as large as this is the dearest thing that could move on the page. On a Mac it breathes)
      l.opacity = 0.75
      return [(l, CAKeyframeAnimation())]
    }
  }
}

/// a ring around somebody at work: bright in front, fading behind, turning. The window server turns it
public struct Comet: UIViewRepresentable {
  let color: Color, width: CGFloat, seconds: Double
  public init(_ color: Color, width: CGFloat = 3, seconds: Double = 2.6) { self.color = color; self.width = width; self.seconds = seconds }
  public func makeUIView(context: Context) -> Moving { Moving() }
  public func updateUIView(_ v: Moving, context: Context) {
    let width = width, seconds = seconds
    v.set(color: UIColor(color), key: "comet \(width) \(seconds)") { box, color, scale in [Rings.turning(Rings.comet(box, width: width, color: color, scale: scale), box, scale: scale, seconds: seconds, back: false)] }
  }
}

/// dots that breathe one after another: three for "typing", one for "at work". rise: they hop instead
public struct PulseDots: UIViewRepresentable {
  let color: Color, size: CGFloat, count: Int, gap: CGFloat, rise: CGFloat, seconds: Double
  public init(_ color: Color, size: CGFloat = 5, count: Int = 3, gap: CGFloat = 4, rise: CGFloat = 0, seconds: Double = 1.2) { self.color = color; self.size = size; self.count = count; self.gap = gap; self.rise = rise; self.seconds = seconds }
  public func sizeThatFits(_ p: ProposedViewSize, uiView: Moving, context: Context) -> CGSize? { CGSize(width: CGFloat(count) * size + CGFloat(count - 1) * gap, height: size + rise) }
  public func makeUIView(context: Context) -> Moving { Moving() }
  public func updateUIView(_ v: Moving, context: Context) {
    let size = size, count = count, gap = gap, rise = rise, seconds = seconds
    v.set(color: UIColor(color), key: "\(size) \(count) \(gap) \(rise) \(seconds)") { _, color, _ in
      (0..<count).map { i in
        let l = CALayer()
        l.frame = CGRect(x: CGFloat(i) * (size + gap), y: rise, width: size, height: size)
        l.cornerRadius = size / 2
        l.backgroundColor = color
        let a = CAKeyframeAnimation(keyPath: rise > 0 ? "transform.translation.y" : "opacity")
        a.values = rise > 0 ? [0, -rise, 0, 0] : [1, 0.3, 1]
        a.keyTimes = rise > 0 ? [0, 0.2, 0.4, 1] : [0, 0.5, 1]
        a.duration = seconds
        a.timeOffset = seconds - Double(i) * seconds / 8
        return (l, a)
      }
    }
  }
}

public final class Moving: UIView {
  typealias Make = (CGSize, CGColor, CGFloat) -> [(CALayer, CAAnimation)]
  private var color = UIColor.clear, key = "", make: Make?, drawn = ""
  override init(frame: CGRect) {
    super.init(frame: frame)
    isUserInteractionEnabled = false
    isAccessibilityElement = false
    registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (v: Moving, _) in v.draw() }
    // the system drops running animations while the app is away
    NotificationCenter.default.addObserver(self, selector: #selector(again), name: UIApplication.willEnterForegroundNotification, object: nil)
    NotificationCenter.default.addObserver(self, selector: #selector(again), name: UIAccessibility.reduceMotionStatusDidChangeNotification, object: nil)
    NotificationCenter.default.addObserver(self, selector: #selector(again), name: Calm.changed, object: nil)
    NotificationCenter.default.addObserver(self, selector: #selector(power), name: .NSProcessInfoPowerStateDidChange, object: nil)
  }
  required init?(coder: NSCoder) { nil }
  func set(color: UIColor, key: String, _ make: @escaping Make) { self.color = color; self.key = key; self.make = make; draw() }
  @objc private func again() { drawn = ""; draw() }
  /// (that one does not come on the main thread)
  @objc nonisolated private func power() { Task { @MainActor in self.again() } }
  override public func layoutSubviews() { super.layoutSubviews(); draw() }
  override public func didMoveToWindow() { super.didMoveToWindow(); if let w = window, w.gestureRecognizers?.contains(where: { $0 is TouchEar }) != true { w.addGestureRecognizer(TouchEar()) }; again() }
  private func draw() {
    guard let make, window != nil, bounds.width > 0 else { return }
    let c = color.resolvedColor(with: traitCollection).cgColor
    let now = "\(key) \(bounds.size) \(c.components ?? [])"
    guard now != drawn else { return }
    drawn = now
    layer.sublayers?.forEach { $0.removeFromSuperlayer() }
    for (l, a) in make(bounds.size, c, traitCollection.displayScale) {
      a.repeatCount = .infinity
      a.preferredFrameRateRange = Rings.pace
      a.isRemovedOnCompletion = false
      layer.addSublayer(l)
      // (one that names nothing to move is no animation: even that would keep the screen busy)
      if !Rings.isStill, (a as? CAPropertyAnimation)?.keyPath != nil { l.add(a, forKey: "move") }
    }
  }
}
#endif
