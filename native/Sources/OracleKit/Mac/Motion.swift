#if os(macOS)
import AppKit
import SwiftUI

// The marks that move while an oracle works. The system turns them, not this app: that costs the app nothing, but the screen is put together anew in every frame for as long
// as one of them moves (Rings.swift says what is done about it). With "Reduce Motion" and in Low Power Mode they stand still.

/// a part of a ring, turning
public struct SpinArc: NSViewRepresentable {
  let color: Color, width: CGFloat, part: Double, seconds: Double
  public init(_ color: Color, width: CGFloat = 1.5, part: Double = 0.7, seconds: Double = 1.2) { self.color = color; self.width = width; self.part = part; self.seconds = seconds }
  public func makeNSView(context: Context) -> Moving { Moving() }
  public func updateNSView(_ v: Moving, context: Context) {
    let width = width, part = part, seconds = seconds
    v.set(color: NSColor(color), key: "\(width) \(part) \(seconds)") { box, color, scale in [Rings.turning(Rings.arc(box, width: width, part: part, color: color, scale: scale), box, scale: scale, seconds: seconds, back: true)] }
  }
}

/// a light behind something at work that comes and goes, slowly, and never moves. One layer with a shadow of a fixed shape: the window server fades it
public struct Glow: NSViewRepresentable {
  let color: Color, seconds: Double
  public init(_ color: Color, seconds: Double = 2.8) { (self.color, self.seconds) = (color, seconds) }
  public func makeNSView(context: Context) -> Moving { Moving() }
  public func updateNSView(_ v: Moving, context: Context) {
    let seconds = seconds
    v.set(color: NSColor(color), key: "glow \(seconds)") { box, color, _ in
      let l = CALayer(), r = CGRect(origin: .zero, size: box)
      l.frame = r
      // (only round about: what it stands behind has gaps, and stays countable)
      let hole = CAShapeLayer(), way = CGMutablePath()
      way.addRect(r.insetBy(dx: -40, dy: -40)); way.addRect(r)
      (hole.path, hole.fillRule) = (way, .evenOdd)
      l.mask = hole
      let light = CALayer()
      light.frame = r
      l.addSublayer(light)
      (light.shadowColor, light.shadowRadius, light.shadowOpacity, light.shadowOffset, light.shadowPath) = (color, 9, 1, .zero, CGPath(rect: r.insetBy(dx: -2, dy: -2), transform: nil))
      let a = CAKeyframeAnimation(keyPath: "opacity")
      (a.values, a.keyTimes, a.duration) = ([0.08, 0.75, 0.08], [0, 0.5, 1], seconds)
      a.calculationMode = .cubic
      return [(l, a)]
    }
  }
}

/// a ring around somebody at work: bright in front, fading behind, turning. The window server turns it
public struct Comet: NSViewRepresentable {
  let color: Color, width: CGFloat, seconds: Double
  public init(_ color: Color, width: CGFloat = 3, seconds: Double = 2.6) { self.color = color; self.width = width; self.seconds = seconds }
  public func makeNSView(context: Context) -> Moving { Moving() }
  public func updateNSView(_ v: Moving, context: Context) {
    let width = width, seconds = seconds
    v.set(color: NSColor(color), key: "comet \(width) \(seconds)") { box, color, scale in [Rings.turning(Rings.comet(box, width: width, color: color, scale: scale), box, scale: scale, seconds: seconds, back: true)] }
  }
}

/// dots that breathe one after another: three for "typing", one for "at work". rise: they hop instead
public struct PulseDots: NSViewRepresentable {
  let color: Color, size: CGFloat, count: Int, gap: CGFloat, rise: CGFloat, seconds: Double
  public init(_ color: Color, size: CGFloat = 5, count: Int = 3, gap: CGFloat = 4, rise: CGFloat = 0, seconds: Double = 1.2) { self.color = color; self.size = size; self.count = count; self.gap = gap; self.rise = rise; self.seconds = seconds }
  public func sizeThatFits(_ p: ProposedViewSize, nsView: Moving, context: Context) -> CGSize? { CGSize(width: CGFloat(count) * size + CGFloat(count - 1) * gap, height: size + rise) }
  public func makeNSView(context: Context) -> Moving { Moving() }
  public func updateNSView(_ v: Moving, context: Context) {
    let size = size, count = count, gap = gap, rise = rise, seconds = seconds
    v.set(color: NSColor(color), key: "\(size) \(count) \(gap) \(rise) \(seconds)") { _, color, _ in
      (0..<count).map { i in
        let l = CALayer()
        l.frame = CGRect(x: CGFloat(i) * (size + gap), y: 0, width: size, height: size)
        l.cornerRadius = size / 2
        l.backgroundColor = color
        let a = CAKeyframeAnimation(keyPath: rise > 0 ? "transform.translation.y" : "opacity")
        a.values = rise > 0 ? [0, rise, 0, 0] : [1, 0.3, 1]
        a.keyTimes = rise > 0 ? [0, 0.2, 0.4, 1] : [0, 0.5, 1]
        a.duration = seconds
        a.timeOffset = seconds - Double(i) * seconds / 8
        return (l, a)
      }
    }
  }
}

public final class Moving: NSView {
  /// (a picture and no button: a click is for what lies under it)
  override public func hitTest(_ p: NSPoint) -> NSView? { nil }
  public typealias Make = (CGSize, CGColor, CGFloat) -> [(CALayer, CAAnimation)]
  private var color = NSColor.clear, key = "", make: Make?, drawn = ""
  override public var isFlipped: Bool { false }
  func set(color: NSColor, key: String, _ make: @escaping Make) {
    wantsLayer = true
    self.color = color
    self.key = key
    self.make = make
    draw()
  }
  override public func layout() { super.layout(); draw() }
  override public func viewDidChangeEffectiveAppearance() { super.viewDidChangeEffectiveAppearance(); draw() }
  override public func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    again()
    NotificationCenter.default.removeObserver(self)
    guard window != nil else { return }
    NotificationCenter.default.addObserver(self, selector: #selector(power), name: .NSProcessInfoPowerStateDidChange, object: nil)
  }
  private func again() { drawn = ""; draw() }
  /// (that one does not come on the main thread)
  @objc nonisolated private func power() { Task { @MainActor in self.again() } }
  private func draw() {
    guard let make, let layer, window != nil, bounds.width > 0 else { return }
    var c = CGColor.clear
    effectiveAppearance.performAsCurrentDrawingAppearance { c = color.cgColor }
    let now = "\(key) \(bounds.size) \(c.components ?? [])"
    guard now != drawn else { return }
    drawn = now
    layer.sublayers?.forEach { $0.removeFromSuperlayer() }
    for (l, a) in make(bounds.size, c, window?.backingScaleFactor ?? 2) {
      a.repeatCount = .infinity
      a.preferredFrameRateRange = Rings.pace
      a.isRemovedOnCompletion = false
      layer.addSublayer(l)
      if !Rings.isStill { l.add(a, forKey: "move") }
    }
  }
}
#endif
