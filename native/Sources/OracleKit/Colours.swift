import SwiftUI

/// a colour one can count with: contrast, mixing, and making it dark or light enough to read on
public struct RGB: Hashable, Sendable {
  public var r: Double, g: Double, b: Double
  public init(_ r: Double, _ g: Double, _ b: Double) { self.r = r; self.g = g; self.b = b }
  public init(_ hex: String) {
    let s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "# "))
    let v = UInt32(s.count == 3 ? s.map { "\($0)\($0)" }.joined() : s, radix: 16) ?? 0x777777
    self.init(Double(v >> 16 & 255) / 255, Double(v >> 8 & 255) / 255, Double(v & 255) / 255)
  }
  public static let white = RGB(1, 1, 1), black = RGB(0, 0, 0)
  public var color: Color { Color(.sRGB, red: r, green: g, blue: b) }
  var platform: PlatformColor {
    #if os(macOS)
    NSColor(srgbRed: r, green: g, blue: b, alpha: 1)
    #else
    UIColor(red: r, green: g, blue: b, alpha: 1)
    #endif
  }
  public var luminance: Double {
    func l(_ c: Double) -> Double { c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
    return 0.2126 * l(r) + 0.7152 * l(g) + 0.0722 * l(b)
  }
  /// WCAG contrast, 1 to 21
  public func contrast(_ o: RGB) -> Double { let a = luminance, b = o.luminance; return (max(a, b) + 0.05) / (min(a, b) + 0.05) }
  /// `amount` of `o` in this
  public func mixed(_ o: RGB, _ amount: Double) -> RGB { RGB(r + (o.r - r) * amount, g + (o.g - g) * amount, b + (o.b - b) * amount) }
  /// moved towards black or white in small steps until it can be read on `ground`
  public func readable(on ground: RGB, _ ratio: Double = 4.5) -> RGB {
    let to: RGB = ground.luminance < 0.18 ? .white : .black
    var c = self
    for _ in 0..<40 where c.contrast(ground) < ratio { c = c.mixed(to, 0.06) }
    return c
  }
  /// darkened until white text on it has this contrast
  public func holdingWhite(_ ratio: Double = 4.5) -> RGB {
    var c = self
    for _ in 0..<60 where c.contrast(.white) < ratio { c = c.mixed(.black, 0.04) }
    return c
  }
  /// white or black, whichever reads better on this
  public var text: RGB { contrast(.white) >= contrast(.black) ? .white : .black }
  /// 0...360, and 0...1
  public var hue: Double { var h: CGFloat = 0, s: CGFloat = 0, v: CGFloat = 0, a: CGFloat = 0; platform.getHue(&h, saturation: &s, brightness: &v, alpha: &a); return Double(h) * 360 }
}

extension Color {
  /// one token, both appearances: Color(light: "#FFFFFF", dark: "#171717")
  public init(light: String, dark: String, lightAlpha: Double = 1, darkAlpha: Double = 1) { self.init(light: RGB(light), dark: RGB(dark), lightAlpha: lightAlpha, darkAlpha: darkAlpha) }
  public init(light: RGB, dark: RGB, lightAlpha: Double = 1, darkAlpha: Double = 1) { 
    let l = light.platform.withAlphaComponent(lightAlpha), d = dark.platform.withAlphaComponent(darkAlpha)
    #if os(macOS)
    self.init(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? d : l })
    #else
    self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? d : l })
    #endif
  }
}
