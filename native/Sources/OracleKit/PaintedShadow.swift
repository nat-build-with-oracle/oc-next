import CoreGraphics
import SwiftUI

/// The shadow of a box, a pill or a round thing as one finished picture that is stretched to its size. It looks like `shadow(color:radius:y:)`; but that one is blurred anew by the system for every picture in which
/// something moves over it or beside it, and this one is only laid there (docs/heat.md). For what stands still under something that turns; whatever is carried about keeps the other one
public struct PaintedShadow: View {
  public enum Form { case box(corner: CGFloat), pill, round }
  let form: Form, radius: CGFloat, dark: Double, y: CGFloat
  public init(_ form: Form, radius: CGFloat, dark: Double, y: CGFloat = 0) { (self.form, self.radius, self.dark, self.y) = (form, radius, dark, y) }
  /// (the same edge as SwiftUI's own: compared point by point, 31 Dec 2026)
  private var blur: CGFloat { radius * 2.1 }
  private var pad: CGFloat { ceil(blur * 1.05) }
  public var body: some View {
    GeometryReader { g in
      let z = g.size, all = CGSize(width: z.width + 2 * pad, height: z.height + 2 * pad)
      Group {
        switch form {
        case .box(let r): let cap = r + pad; if let i = Self.draw(CGSize(width: 2 * r + 2, height: 2 * r + 2), r, blur, pad, dark) { Image(decorative: i, scale: 2).resizable(capInsets: EdgeInsets(top: cap, leading: cap, bottom: cap, trailing: cap), resizingMode: .stretch) }
        case .pill: let cap = z.height / 2 + pad; if let i = Self.draw(CGSize(width: z.height + 2, height: z.height), z.height / 2, blur, pad, dark) { Image(decorative: i, scale: 2).resizable(capInsets: EdgeInsets(top: 0, leading: cap, bottom: 0, trailing: cap), resizingMode: .stretch) }
        case .round: if let i = Self.draw(z, z.height / 2, blur, pad, dark) { Image(decorative: i, scale: 2).resizable() }
        }
      }.frame(width: all.width, height: all.height).offset(x: -pad, y: y - pad)
    }.allowsHitTesting(false).accessibilityHidden(true)
  }
  private static let kept: NSCache<NSString, CGImage> = { let c = NSCache<NSString, CGImage>(); c.countLimit = 24; return c }()
  /// (the thing itself is drawn far outside of the picture, and only its shadow falls into it)
  private static func draw(_ z: CGSize, _ corner: CGFloat, _ blur: CGFloat, _ pad: CGFloat, _ dark: Double) -> CGImage? {
    guard z.width > 0, z.height > 0 else { return nil }
    let key = "\(z) \(corner) \(blur) \(dark)" as NSString
    if let i = kept.object(forKey: key) { return i }
    let k: CGFloat = 2, w = (z.width + 2 * pad) * k, h = (z.height + 2 * pad) * k, far = w + 100
    guard let c = CGContext(data: nil, width: Int(w.rounded()), height: Int(h.rounded()), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    c.setShadow(offset: CGSize(width: far, height: 0), blur: blur * k, color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: dark)); c.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
    let r = min(corner, min(z.width, z.height) / 2) * k
    c.addPath(CGPath(roundedRect: CGRect(x: pad * k - far, y: pad * k, width: z.width * k, height: z.height * k), cornerWidth: r, cornerHeight: r, transform: nil)); c.fillPath()
    guard let i = c.makeImage() else { return nil }
    kept.setObject(i, forKey: key)
    return i
  }
}
