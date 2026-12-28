#if os(iOS)
import SwiftUI
import UIKit

// The marks that move while an oracle works, as on the Mac: the system turns them, not this app, so they cost no battery
// worth naming. With "Reduce Motion" they stand still.

/// a part of a ring, turning
public struct SpinArc: UIViewRepresentable {
  let color: Color, width: CGFloat, part: Double, seconds: Double
  public init(_ color: Color, width: CGFloat = 1.5, part: Double = 0.7, seconds: Double = 1.2) { self.color = color; self.width = width; self.part = part; self.seconds = seconds }
  public func makeUIView(context: Context) -> Moving { Moving() }
  public func updateUIView(_ v: Moving, context: Context) {
    let width = width, part = part, seconds = seconds
    v.set(color: UIColor(color), key: "\(width) \(part) \(seconds)") { box, color in
      let l = CAShapeLayer()
      let r = CGRect(origin: .zero, size: box).insetBy(dx: width / 2, dy: width / 2)
      l.frame = CGRect(origin: .zero, size: box)
      l.path = CGPath(ellipseIn: r, transform: nil)
      l.fillColor = nil
      l.strokeColor = color
      l.lineWidth = width
      l.lineCap = .round
      l.strokeEnd = part
      let a = CABasicAnimation(keyPath: "transform.rotation.z")
      a.fromValue = 0
      a.toValue = 2 * Double.pi
      a.duration = seconds
      return [(l, a)]
    }
  }
}

/// a ring around somebody at work: bright in front, fading behind, turning. The window server turns it
public struct Comet: UIViewRepresentable {
  let color: Color, width: CGFloat, seconds: Double
  public init(_ color: Color, width: CGFloat = 3, seconds: Double = 1.8) { self.color = color; self.width = width; self.seconds = seconds }
  public func makeUIView(context: Context) -> Moving { Moving() }
  public func updateUIView(_ v: Moving, context: Context) {
    let width = width, seconds = seconds
    v.set(color: UIColor(color), key: "comet \(width) \(seconds)") { box, color in
      let all = CALayer(), tail = CAGradientLayer(), ring = CAShapeLayer(), head = CALayer(), r = CGRect(origin: .zero, size: box), c = CGPoint(x: r.midX, y: r.midY), radius = min(box.width, box.height) / 2 - width / 2
      (all.frame, tail.frame, ring.frame) = (r, r, r)
      ring.path = CGPath(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2), transform: nil)
      ring.fillColor = nil
      ring.strokeColor = CGColor(gray: 0, alpha: 1)
      ring.lineWidth = width
      tail.type = .conic
      // the same picture as on the Mac, where angles grow the other way: the tail lies over the top, the head at the right
      (tail.startPoint, tail.endPoint) = (CGPoint(x: 0.5, y: 0.5), CGPoint(x: 1, y: 0.5))
      let dim = color.copy(alpha: 0.10) ?? color
      (tail.colors, tail.locations) = ([dim, dim, color], [0, 0.28, 1])
      tail.mask = ring
      head.frame = CGRect(x: c.x + radius - width / 2, y: c.y - width / 2, width: width, height: width)
      head.cornerRadius = width / 2
      head.backgroundColor = color
      all.addSublayer(tail)
      all.addSublayer(head)
      let a = CABasicAnimation(keyPath: "transform.rotation.z")
      a.fromValue = 0
      a.toValue = 2 * Double.pi
      a.duration = seconds
      return [(all, a)]
    }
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
    v.set(color: UIColor(color), key: "\(size) \(count) \(gap) \(rise) \(seconds)") { _, color in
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
  typealias Make = (CGSize, CGColor) -> [(CALayer, CAAnimation)]
  private var color = UIColor.clear, key = "", make: Make?, drawn = ""
  override init(frame: CGRect) {
    super.init(frame: frame)
    isUserInteractionEnabled = false
    isAccessibilityElement = false
    registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (v: Moving, _) in v.draw() }
    // the system drops running animations while the app is away
    NotificationCenter.default.addObserver(self, selector: #selector(again), name: UIApplication.willEnterForegroundNotification, object: nil)
    NotificationCenter.default.addObserver(self, selector: #selector(again), name: UIAccessibility.reduceMotionStatusDidChangeNotification, object: nil)
  }
  required init?(coder: NSCoder) { nil }
  func set(color: UIColor, key: String, _ make: @escaping Make) { self.color = color; self.key = key; self.make = make; draw() }
  @objc private func again() { drawn = ""; draw() }
  override public func layoutSubviews() { super.layoutSubviews(); draw() }
  override public func didMoveToWindow() { super.didMoveToWindow(); again() }
  private func draw() {
    guard let make, window != nil, bounds.width > 0 else { return }
    let c = color.resolvedColor(with: traitCollection).cgColor
    let now = "\(key) \(bounds.size) \(c.components ?? [])"
    guard now != drawn else { return }
    drawn = now
    layer.sublayers?.forEach { $0.removeFromSuperlayer() }
    for (l, a) in make(bounds.size, c) {
      a.repeatCount = .infinity
      a.isRemovedOnCompletion = false
      layer.addSublayer(l)
      if !UIAccessibility.isReduceMotionEnabled { l.add(a, forKey: "move") }
    }
  }
}
#endif
