import OracleCore
import QuartzCore

/// Rings that turn for as long as somebody works. While one of them moves, the screen is put together anew in every frame, however still the rest is: on an iPad that is
/// most of what such a page costs. So each is drawn once, as a finished picture, and only turned after that; it asks for no more frames than a slow turn needs, and it
/// stands still when the device saves power or the person asked for less motion.
@MainActor enum Rings {
  static var isStill: Bool { Motion.isLess || ProcessInfo.processInfo.isLowPowerModeEnabled || Calm.shared.isStill }
  /// (a screen that can go slower does so when nobody asks for more)
  // (On an iPad it is what costs most, in the system and not in the app: docs/heat.md. Who wants it smooth has it smooth, and who wants to save says so. An iPad Pro can show 120, 60, 40, 30 or 24 pictures a
  // second, and no more than 60 when it is warm: 60 and 30 go evenly into both, and anything between them would come unevenly there)
  #if os(iOS)
  static var pace: CAFrameRateRange { Calm.shared.turning == .smooth ? CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60) : CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30) }
  #else
  static let pace = CAFrameRateRange(minimum: 8, maximum: 30, preferred: 20)
  #endif

  private static let kept: NSCache<NSString, CGImage> = { let c = NSCache<NSString, CGImage>(); c.countLimit = 60; return c }()
  /// a part of a ring, with round ends
  static func arc(_ box: CGSize, width: CGFloat, part: Double, color: CGColor, scale: CGFloat) -> CGImage? {
    picture("arc \(width) \(part)", box, color, scale) { c, r in
      c.setStrokeColor(color)
      c.setLineWidth(width)
      c.setLineCap(.round)
      c.addArc(center: CGPoint(x: r.midX, y: r.midY), radius: (min(r.width, r.height) - width) / 2, startAngle: 0, endAngle: 2 * .pi * part, clockwise: false)
      c.strokePath()
    }
  }
  /// Bright in front, at the right, and fading behind it: it goes round as the hands of a clock do. (Dot by dot: a gradient that runs round is nothing one can draw
  /// into a picture otherwise)
  static func comet(_ box: CGSize, width: CGFloat, color: CGColor, scale: CGFloat) -> CGImage? {
    picture("comet \(width)", box, color, scale) { c, r in
      let w = c.width, h = c.height, half = width * scale / 2, radius = min(CGFloat(w), CGFloat(h)) / 2 - half, mid = CGPoint(x: CGFloat(w) / 2, y: CGFloat(h) / 2)
      guard let to = c.data?.bindMemory(to: UInt8.self, capacity: c.bytesPerRow * h), let own = color.converted(to: CGColorSpace(name: CGColorSpace.sRGB)!, intent: .defaultIntent, options: nil)?.components, own.count == 4 else { return }
      for y in 0..<h {
        for x in 0..<w {
          let dx = CGFloat(x) + 0.5 - mid.x, dy = mid.y - CGFloat(y) - 0.5, far = hypot(dx, dy), ring = min(1, max(0, half + 0.5 - abs(far - radius)))
          guard ring > 0 else { continue }
          let round = atan2(dy, dx) / (2 * .pi), t = round < 0 ? round + 1 : round, tail = max(0.10, 1 - 0.90 * t / 0.72), head = min(1, max(0, half + 0.5 - hypot(dx - radius, dy)))
          let a = max(ring * tail, head) * own[3], at = y * c.bytesPerRow + x * 4
          for k in 0..<3 { to[at + k] = UInt8((own[k] * a * 255).rounded()) }
          to[at + 3] = UInt8((a * 255).rounded())
        }
      }
    }
  }
  /// a light round about a box with round corners, and nothing in it: finished once, like the rings
  static func glow(_ box: CGSize, corner: CGFloat, reach: CGFloat, color: CGColor, scale: CGFloat) -> CGImage? {
    picture("glow \(corner) \(reach)", CGSize(width: box.width + 2 * reach, height: box.height + 2 * reach), color, scale) { c, r in
      let way = CGPath(roundedRect: r.insetBy(dx: reach, dy: reach), cornerWidth: corner, cornerHeight: corner, transform: nil)
      // (a shadow is not scaled with the rest)
      c.setShadow(offset: .zero, blur: reach * 0.95 * scale, color: color); c.setFillColor(color)
      for _ in 0..<2 { c.addPath(way); c.fillPath() }
      c.setShadow(offset: .zero, blur: 0, color: nil); c.setBlendMode(.clear); c.addPath(way); c.fillPath()
    }
  }
  private static func picture(_ what: String, _ box: CGSize, _ color: CGColor, _ scale: CGFloat, _ draw: (CGContext, CGRect) -> Void) -> CGImage? {
    let key = "\(what) \(box) \(scale) \(color.components ?? [])" as NSString
    if let p = kept.object(forKey: key) { return p }
    guard box.width > 0, box.height > 0, let c = CGContext(data: nil, width: Int((box.width * scale).rounded(.up)), height: Int((box.height * scale).rounded(.up)), bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    c.scaleBy(x: scale, y: scale)
    draw(c, CGRect(origin: .zero, size: box))
    guard let p = c.makeImage() else { return nil }
    kept.setObject(p, forKey: key)
    return p
  }
  /// that picture on a layer, going round once in so many seconds. back: where angles grow against the clock (the Mac)
  static func turning(_ p: CGImage?, _ box: CGSize, scale: CGFloat, seconds: Double, back: Bool) -> (CALayer, CAAnimation) {
    let l = CALayer(), a = CABasicAnimation(keyPath: "transform.rotation.z")
    l.frame = CGRect(origin: .zero, size: box)
    l.contentsScale = scale
    l.contents = p
    a.fromValue = 0
    a.toValue = (back ? -2 : 2) * Double.pi
    a.duration = seconds
    return (l, a)
  }
}
