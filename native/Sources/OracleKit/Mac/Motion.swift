#if os(macOS)
import AppKit
import SwiftUI

// The marks that move while an oracle works. The system turns them, not this app: that costs the app nothing, but the screen is put together anew in every frame for as long
// as one of them moves (Rings.swift says what is done about it). With "Reduce Motion" and in Low Power Mode they stand still, from the moment it is switched on.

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

/// A light round something at work: it is there, or it is not, and nothing about it moves (it breathed until 31 Dec 2026). It is one finished picture (Rings.swift)
public struct Glow: NSViewRepresentable {
  let color: Color, corner: CGFloat, reach: CGFloat, seconds: Double
  public init(_ color: Color, corner: CGFloat = 12, reach: CGFloat = 14, seconds: Double = 3.6) { (self.color, self.corner, self.reach, self.seconds) = (color, corner, reach, seconds) }
  public func makeNSView(context: Context) -> Moving { Moving() }
  public func updateNSView(_ v: Moving, context: Context) {
    let seconds = seconds, corner = corner, reach = reach
    v.set(color: NSColor(color), key: "glow \(corner) \(reach) \(seconds)") { box, color, scale in
      let l = CALayer()
      l.frame = CGRect(origin: .zero, size: box).insetBy(dx: -reach, dy: -reach)
      (l.contents, l.contentsScale, l.opacity) = (Rings.glow(box, corner: corner, reach: reach, color: color, scale: scale), scale, 0.6)
      // (a lamp that is on or off, and nothing that breathes: Nat, 31 Dec 2026)
      l.opacity = 0.75
      return [(l, CAKeyframeAnimation())]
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
    drawn = ""
    draw()
    NotificationCenter.default.removeObserver(self)
    NSWorkspace.shared.notificationCenter.removeObserver(self)
    guard window != nil else { return }
    NotificationCenter.default.addObserver(self, selector: #selector(less), name: .NSProcessInfoPowerStateDidChange, object: nil)
    // (it comes for more contrast and the like, too: draw() goes on only when it is about standing still)
    NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(less), name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
  }
  /// (the one about the battery does not come on the main thread)
  @objc nonisolated private func less() { Task { @MainActor in self.draw() } }
  private func draw() {
    guard let make, let layer, window != nil, bounds.width > 0 else { return }
    var c = CGColor.clear
    effectiveAppearance.performAsCurrentDrawingAppearance { c = color.cgColor }
    let still = Rings.isStill, now = "\(key) \(bounds.size) \(c.components ?? []) \(still)"
    guard now != drawn else { return }
    drawn = now
    layer.sublayers?.forEach { $0.removeFromSuperlayer() }
    for (l, a) in make(bounds.size, c, window?.backingScaleFactor ?? 2) {
      a.repeatCount = .infinity
      a.preferredFrameRateRange = Rings.pace
      a.isRemovedOnCompletion = false
      layer.addSublayer(l)
      if !still, (a as? CAPropertyAnimation)?.keyPath != nil { l.add(a, forKey: "move") }
    }
  }
}
#endif
