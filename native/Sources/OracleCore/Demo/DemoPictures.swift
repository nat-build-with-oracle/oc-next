import CoreImage
import CoreText
import Foundation
import ImageIO

// The pictures on the made-up canvases, drawn here from simple shapes: the open garden, its shop, the river, the cat. Nothing in them is real. They are drawn once on a computer
// and kept in the temporary folder, for the next made-up run

/// draws as an SVG does: from the top left, paths as words
private final class Brush {
  let c: CGContext, w: Double, h: Double, k: Double
  init(_ w: Double, _ h: Double, _ k: Double) {
    (self.w, self.h, self.k) = (w, h, k)
    c = CGContext(data: nil, width: Int(w * k), height: Int(h * k), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.translateBy(x: 0, y: h * k); c.scaleBy(x: k, y: -k)
  }
  static func ink(_ s: String, _ a: Double = 1) -> CGColor { let v = UInt32(s, radix: 16) ?? 0; return CGColor(srgbRed: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255, alpha: a) }
  static func path(_ d: String) -> CGPath {
    let p = CGMutablePath()
    var n: [Double] = [], cmd: Character = "M", at = CGPoint.zero, ctl = CGPoint.zero, num = ""
    func flushNumber() { if let v = Double(num) { n.append(v) }; num = "" }
    func run() {
      func pt(_ i: Int) -> CGPoint { cmd.isLowercase ? CGPoint(x: at.x + n[i], y: at.y + n[i + 1]) : CGPoint(x: n[i], y: n[i + 1]) }
      let size = ["M": 2, "L": 2, "H": 1, "V": 1, "C": 6, "S": 4, "Q": 4][cmd.uppercased()] ?? 0
      if size == 0 { if cmd.uppercased() == "Z" { p.closeSubpath(); at = p.currentPoint }; n = []; return }
      while n.count >= size {
        switch cmd.uppercased() {
        case "M": at = pt(0); p.move(to: at); cmd = cmd.isLowercase ? "l" : "L"
        case "L": at = pt(0); p.addLine(to: at)
        case "H": at = CGPoint(x: cmd.isLowercase ? at.x + n[0] : n[0], y: at.y); p.addLine(to: at)
        case "V": at = CGPoint(x: at.x, y: cmd.isLowercase ? at.y + n[0] : n[0]); p.addLine(to: at)
        case "C": let a = pt(0), b = pt(2), e = pt(4); p.addCurve(to: e, control1: a, control2: b); (ctl, at) = (b, e)
        case "S": let a = CGPoint(x: 2 * at.x - ctl.x, y: 2 * at.y - ctl.y), b = pt(0), e = pt(2); p.addCurve(to: e, control1: a, control2: b); (ctl, at) = (b, e)
        default: let a = pt(0), e = pt(2); p.addQuadCurve(to: e, control: a); (ctl, at) = (a, e)
        }
        n.removeFirst(size)
      }
    }
    for ch in d {
      if ch.isLetter { flushNumber(); run(); cmd = ch } else if ch == "-" { flushNumber(); num = "-" } else if ch == " " || ch == "," { flushNumber() } else { num.append(ch) }
    }
    flushNumber(); run()
    return p
  }
  func fill(_ d: String, _ s: String, _ a: Double = 1) { fill(Self.path(d), s, a) }
  func fill(_ p: CGPath, _ s: String, _ a: Double = 1) { c.addPath(p); c.setFillColor(Self.ink(s, a)); c.fillPath() }
  func line(_ d: String, _ s: String, _ width: Double, _ a: Double = 1, dash: [CGFloat] = [], round: Bool = true) {
    c.saveGState(); c.addPath(Self.path(d)); c.setStrokeColor(Self.ink(s, a)); c.setLineWidth(width); c.setLineCap(round ? .round : .butt); c.setLineJoin(.round); c.setLineDash(phase: 0, lengths: dash); c.strokePath(); c.restoreGState()
  }
  func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ s: String, r: Double = 0, _ a: Double = 1, edge: String? = nil, wide: Double = 1) {
    let p = CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: min(r, w / 2, h / 2), cornerHeight: min(r, w / 2, h / 2), transform: nil)
    if a > 0 { fill(p, s, a) }
    if let edge { c.addPath(p); c.setStrokeColor(Self.ink(edge)); c.setLineWidth(wide); c.strokePath() }
  }
  func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ s: String, _ a: Double = 1) { c.setFillColor(Self.ink(s, a)); c.fillEllipse(in: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry)) }
  func dot(_ x: Double, _ y: Double, _ r: Double, _ s: String) { oval(x, y, r, r, s) }
  func turned(_ x: Double, _ y: Double, _ degrees: Double, scale: Double = 1, _ go: () -> Void) { c.saveGState(); c.translateBy(x: x, y: y); c.rotate(by: degrees * .pi / 180); c.scaleBy(x: scale, y: scale); go(); c.restoreGState() }
  func clipped(_ d: String, _ go: () -> Void) { c.saveGState(); c.addPath(Self.path(d)); c.clip(); go(); c.restoreGState() }
  /// from: and to: in parts of the box
  func shade(_ d: String, _ box: CGRect, _ from: CGPoint, _ to: CGPoint, _ stops: [(Double, String)]) {
    c.saveGState(); c.addPath(Self.path(d)); c.clip()
    let g = CGGradient(colorsSpace: nil, colors: stops.map { Self.ink($0.1) } as CFArray, locations: stops.map { CGFloat($0.0) })!
    func at(_ p: CGPoint) -> CGPoint { CGPoint(x: box.minX + p.x * box.width, y: box.minY + p.y * box.height) }
    c.drawLinearGradient(g, start: at(from), end: at(to), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]); c.restoreGState()
  }
  /// dark towards the edges, as a lens does it
  func lens(_ x: Double, _ y: Double, _ r: Double, _ a: Double) {
    let g = CGGradient(colorsSpace: nil, colors: [Self.ink("000000", 0), Self.ink("000000", 0), Self.ink("000000", a)] as CFArray, locations: [0, 0.55, 1])!
    c.drawRadialGradient(g, startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: r, options: .drawsAfterEndLocation)
  }
  /// what `go` draws, out of focus
  func soft(_ far: Double, alpha: Double = 1, multiply: Bool = false, _ go: (Brush) -> Void) {
    let b = Brush(w, h, k)
    go(b)
    guard let i = b.c.makeImage() else { return }
    let whole = CGRect(x: 0, y: 0, width: i.width, height: i.height), out = CIImage(cgImage: i).clampedToExtent().applyingGaussianBlur(sigma: far * k).cropped(to: whole)
    guard let s = Self.lab.createCGImage(out, from: whole) else { return }
    c.saveGState(); c.setAlpha(alpha); if multiply { c.setBlendMode(.multiply) }
    c.translateBy(x: 0, y: h); c.scaleBy(x: 1, y: -1); c.draw(s, in: CGRect(x: 0, y: 0, width: w, height: h)); c.restoreGState()
  }
  private static let lab = CIContext(options: [.useSoftwareRenderer: true])
  enum At { case start, middle, end }
  func text(_ x: Double, _ y: Double, _ size: Double, _ s: String, _ ink: String, _ font: String, at: At = .start, kern: Double = 0, _ a: Double = 1) {
    let f = CTFontCreateWithName(font as CFString, size, nil), l = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): f, NSAttributedString.Key(kCTForegroundColorAttributeName as String): Self.ink(ink, a), NSAttributedString.Key(kCTKernAttributeName as String): kern]))
    let wide = CTLineGetTypographicBounds(l, nil, nil, nil)
    c.saveGState(); c.translateBy(x: x - (at == .middle ? wide / 2 : at == .end ? wide : 0), y: y); c.scaleBy(x: 1, y: -1); c.textPosition = .zero; CTLineDraw(l, c); c.restoreGState()
  }
  /// a leaf from its stem upwards, with its ribs
  func leaf(_ x: Double, _ y: Double, _ l: Double, _ w: Double, _ turn: Double, _ s: String, rib: (String, Double)? = ("FFFFFF", 0.16)) {
    turned(x, y, turn) {
      fill("M0 0C\(-w) \(-l * 0.28) \(-w * 0.82) \(-l * 0.74) 0 \(-l)C\(w * 0.82) \(-l * 0.74) \(w) \(-l * 0.28) 0 0Z", s)
      guard let rib else { return }
      line("M0 0L0 \(-l * 0.93)", rib.0, max(2, w * 0.05), rib.1)
      for k in [0.22, 0.38, 0.54, 0.7] { let e = w * 0.5 * (1.1 - k * 0.6), t = -l * (k + 0.13); line("M0 \(-l * k)L\(-e) \(t)M0 \(-l * k)L\(e) \(t)", rib.0, max(1.4, w * 0.03), rib.1) }
    }
  }
}
/// always the same chance
private struct Chance { var s: Int; init(_ s: Int) { self.s = s }; mutating func callAsFunction() -> Double { s = s * 16807 % 2147483647; return Double(s) / 2147483647 }; mutating func of(_ a: [String]) -> String { a[min(a.count - 1, Int(self() * Double(a.count)))] } }

public enum DemoPictures {
  private static let lock = NSLock()
  /// our two copies of one of them, as if an oracle had handed it over
  public static func take(_ name: String, thai: Bool, into folder: URL) -> SlateVersion? {
    lock.lock(); defer { lock.unlock() }
    let kept = FileManager.default.temporaryDirectory.appending(path: "oc-next-demo-canvas-3"), id = "\(name)-\(thai ? "th" : "en")", note = kept.appending(path: id + ".json"), files = FileManager.default
    try? files.createDirectory(at: folder, withIntermediateDirectories: true); try? files.createDirectory(at: kept, withIntermediateDirectories: true)
    if let v = try? JSONDecoder().decode(SlateVersion.self, from: Data(contentsOf: note)) {
      for large in [false, true] { if let u = SlatePictures.url(v.sum, large: large, in: kept) { try? files.linkItem(at: u, to: folder.appending(path: u.lastPathComponent)) } }
      if SlatePictures.url(v.sum, large: false, in: folder) != nil { return v }
    }
    guard let i = draw(name, thai), let png = SlatePictures.written(i, .png, 1), let v = try? SlatePictures.take(png, in: kept) else { return nil }
    try? JSONEncoder().encode(v).write(to: note, options: .atomic)
    for large in [false, true] { if let u = SlatePictures.url(v.sum, large: large, in: kept) { try? files.linkItem(at: u, to: folder.appending(path: u.lastPathComponent)) } }
    return v
  }
  /// the picture itself, for a check that hands it over as a file
  public static func png(_ name: String, thai: Bool) -> Data? { draw(name, thai).flatMap { SlatePictures.written($0, .png, 1) } }

  private static func draw(_ name: String, _ th: Bool) -> CGImage? {
    func T(_ a: String, _ b: String) -> String { th ? a : b }
    let regular = T("SukhumvitSet-Text", "AvenirNext-Regular"), medium = T("SukhumvitSet-Medium", "AvenirNext-Medium"), half = T("SukhumvitSet-SemiBold", "AvenirNext-DemiBold"), bold = T("SukhumvitSet-Bold", "AvenirNext-Bold")
    let day = T("เสาร์ 9 มกราคม", "Saturday 9 January"), at = T("9:00 ถึง 16:00", "9 to 4"), t1 = T("เปิด", "Open"), t2 = T("สวน", "garden")
    func on(_ w: Double, _ h: Double, _ go: (Brush) -> Void) -> CGImage? { let b = Brush(w, h, 1600 / max(w, h)); go(b); return b.c.makeImage() }
    switch name {
    // ── three posters with the same words ──
    case "posterA": return on(600, 800) { b in
      let dark = "1D3B2C", sand = "F5E2BE"
      b.rect(0, 0, 600, 800, sand); b.dot(318, 452, 218, "E3562C")
      for (x, h, turn) in [(150.0, 300.0, -5.0), (262, 210, 3), (452, 340, 6)] { b.turned(x, 700, turn) {
        b.line("M0 0C6 \(-h * 0.4) -4 \(-h * 0.7) 0 \(-h)", dark, 7)
        for (i, k) in [0.35, 0.55, 0.75].enumerated() { let d = Double(i) * 12; b.leaf(0, -h * k, 74 - d, 17, i % 2 == 1 ? 52 : -52, dark, rib: nil); b.leaf(0, -h * (k + 0.06), 70 - d, 16, i % 2 == 1 ? -48 : 48, dark, rib: nil) }
        b.leaf(0, -h + 6, 62, 15, 4, dark, rib: nil)
      } }
      b.fill("M0 640C130 604 250 660 360 640C460 622 530 604 600 628V800H0Z", dark)
      b.text(44, th ? 146 : 128, th ? 132 : 112, t1, dark, bold, kern: th ? 0 : -4); b.text(th ? 262 : 44, th ? 146 : 226, th ? 132 : 112, t2, dark, bold, kern: th ? 0 : -4)
      b.text(44, 714, 34, day, sand, half); b.text(44, 756, 24, at + " · " + T("กิ่งพันธุ์ กาแฟ ร่มไม้", "Cuttings, coffee, shade"), sand, medium, 0.85)
    }
    // (its hours stand too close to the edge: that is what the person says about it)
    case "posterB", "posterB2": return on(600, 800) { b in
      let fixed = name == "posterB2"
      b.rect(0, 0, 600, 800, "16382B")
      for (x, y, l, w, turn, s) in [(40.0, 330.0, 380.0, 104.0, 34.0, "2C6B4B"), (-30, 210, 330, 92, 74, "3F8A5C"), (640, 300, 390, 106, -44, "24593F"), (610, 150, 300, 84, -78, "5AA069")] { b.leaf(x, y, l, w, turn, s) }
      b.leaf(330, -40, 250, 70, 168, "8FBF72", rib: ("143C28", 0.22))
      for (x, y, l, w, turn, s) in [(-20.0, 640.0, 330.0, 96.0, 62.0, "24593F"), (70, 850, 330, 92, 18, "3F8A5C"), (250, 860, 250, 74, -14, "2C6B4B"), (640, 690, 350, 98, -58, "2C6B4B"), (560, 860, 330, 92, -24, "5AA069")] { b.leaf(x, y, l, w, turn, s) }
      b.leaf(410, 850, 210, 60, 12, "F0B646", rib: ("784600", 0.22)); b.dot(300, 408, 190, "16382B")
      b.text(300, th ? 396 : 386, th ? 104 : 92, t1, "FBF1DC", bold, at: .middle, kern: th ? 0 : -3); b.text(300, th ? 492 : 468, th ? 104 : 92, t2, "FBF1DC", bold, at: .middle, kern: th ? 0 : -3)
      b.text(300, th ? 540 : 516, 27, day, "F0B646", half, at: .middle); b.text(fixed ? 552 : 592, fixed ? 762 : 776, 30, at, "FBF1DC", bold, at: .end)
    }
    case "posterC": return on(600, 800) { b in
      b.rect(0, 0, 600, 800, "F6CF3F"); b.text(284, 704, 790, "9", "141414", "AvenirNext-Heavy", at: .middle, kern: -20)
      b.text(40, th ? 98 : 88, th ? 62 : 56, t1 + (th ? "" : " ") + t2, "141414", bold, kern: th ? 0 : -1); b.turned(566, 762, -90) { b.text(0, 0, 31, day, "141414", half) }
      b.text(40, 762, 24, at + " · " + T("ลานหลังร้าน", "The yard behind the shop"), "141414", half)
    }
    // ── a photo of the garden gate ──
    case "gate": return on(800, 600) { b in
      var r = Chance(11)
      func blob(_ q: Brush, _ n: Int, _ x: ClosedRange<Double>, _ y: ClosedRange<Double>, _ s: ClosedRange<Double>, _ all: [String]) { for _ in 0..<n { func on(_ v: ClosedRange<Double>) -> Double { v.lowerBound + r() * (v.upperBound - v.lowerBound) }; let (cx, cy, rx, ry) = (on(x), on(y), on(s), on(s) * 0.8); q.oval(cx, cy, rx, ry, r.of(all)) } }
      b.shade("M0 0H800V600H0Z", CGRect(x: 0, y: 0, width: 800, height: 600), CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 1), [(0, "C9DDE4"), (1, "E9E6CF")])
      b.soft(13) { blob($0, 60, -20...820, 20...190, 26...74, ["4F7A45", "6B9554", "3D6139", "88A95F", "5C8650"]) }
      b.soft(7) { blob($0, 34, -10...420, 10...120, 12...32, ["7FA65B", "5B8A4B", "A5BD6F"]) }
      b.shade("M0 206L800 176V500L0 516Z", CGRect(x: 0, y: 176, width: 800, height: 340), CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0.7), [(0, "F3E9D4"), (0.55, "DDCFB4"), (1, "B9A88B")])
      b.fill("M0 188L800 158V180L0 210Z", "9C5138"); for i in 0..<27 { b.line("M\(i * 30) \(187 - Double(i) * 1.13)v22", "7B3B27", 2.4, 0.7, round: false) }
      b.clipped("M0 206L800 176V500L0 516Z") { b.soft(7, alpha: 0.34, multiply: true) { blob($0, 46, 0...470, 180...500, 9...32, ["3C4B34", "4A5A3C", "54503C"]) } }
      b.fill("M0 512L800 496V600H0Z", "A6967E"); b.fill("M470 500L690 494L800 600H330Z", "BFB19A"); b.soft(3, alpha: 0.5) { $0.fill("M470 502L690 496L716 520L440 528Z", "5B4F3E") }
      b.fill("M468 500V132Q572 84 682 128V496H668V146Q572 104 482 148V500Z", "5A3A24")
      for (i, s) in ["7B5234", "855A39", "6F4A2F", "80563A", "76502F", "875C3C", "704B30"].enumerated() { b.fill("M\(486 + i * 26) \(124 + abs(i - 3) * 7)h24V498h-24Z", s) }
      b.line("M484 226H668M484 398H668", "51341F", 13, round: false); b.dot(650, 318, 6.5, "D9C27A"); b.soft(7, alpha: 0.32) { $0.fill("M484 130H560L500 498H484Z", "1D130A") }
      b.soft(3) { q in
        for i in 0..<26 { let x = -10 + Double(i) * 18 + r() * 14, y = 560 + r() * 20, l = 62 + r() * 66, w = 12 + r() * 9, t = -34 + r() * 68; q.leaf(x, y, l, w, t, r.of(["35562F", "46703A", "2B4728", "5C8A48"]), rib: nil) }
        for _ in 0..<9 { let x = 706 + r() * 100, y = 566 + r() * 20, l = 60 + r() * 80, w = 12 + r() * 9, t = -30 + r() * 60; q.leaf(x, y, l, w, t, r.of(["35562F", "46703A", "2B4728"]), rib: nil) }
      }
      b.lens(336, 252, 640, 0.42)
    }
    // ── a page of the web, as its picture ──
    case "colours": return on(1200, 860) { b in
      let serif = th ? "SukhumvitSet-Bold" : "Palatino-Roman", all = [("16382B", T("เขียวใบแก่", "Old leaf")), ("5AA069", T("เขียวใบอ่อน", "New leaf")), ("F0B646", T("เหลืองเก้าโมง", "Nine o’clock")), ("E3562C", T("ส้มกระถาง", "Clay pot")), ("F5E2BE", T("กระดาษ", "Paper"))]
      b.rect(0, 0, 1200, 860, "FBF8F1"); b.rect(0, 0, 1200, 54, "FFFFFF"); b.line("M0 54H1200", "E6E0D2", 1)
      b.text(56, 35, 19, T("สวนหลังร้าน", "The yard"), "16382B", bold); b.text(1144, 35, 17, T("สี · ตัวหนังสือ · ภาพ", "Colours   Letters   Pictures"), "6A6A60", regular, at: .end)
      b.text(56, 176, 74, T("สีของสวน", "Colours of the garden"), "1B2A21", serif, kern: th ? 0 : -1.5); b.text(58, 230, 25, T("ห้าสี เก็บมาจากรูปประตูที่ถ่ายตอนเช้า", "Five of them, taken from the photo of the gate in the morning."), "5C6258", regular)
      for (i, (s, n)) in all.enumerated() { let x = 56 + Double(i) * 221; b.rect(x, 282, 205, 300, s, r: 16, edge: i == 4 ? "DFCFAA" : nil); b.text(x, 622, 23, n, "1B2A21", half); b.text(x, 652, 19, "#" + s, "7A7A6E", "Menlo-Regular") }
      b.line("M56 704H1144", "E6E0D2", 1); b.rect(56, 736, 352, 78, "16382B", r: 14); b.rect(424, 736, 352, 78, "F0B646", r: 14); b.rect(792, 736, 352, 78, "FBF8F1", r: 14, edge: "16382B", wide: 2.5)
      b.text(232, 785, 25, T("ใบแก่ บนกระดาษ", "Old leaf on paper"), "F5E2BE", half, at: .middle); b.text(600, 785, 25, T("อ่านได้ 7.9 : 1", "Reads at 7.9 : 1"), "16382B", half, at: .middle); b.text(968, 785, 25, T("ปุ่มรอง", "The second button"), "16382B", half, at: .middle)
    }
    // ── a small shop on a phone; the new one has its basket at the thumb ──
    case "shopOld", "shopNew": return on(390, 844) { b in
      let ink = "16382B", thumb = name == "shopNew", names = th ? ["มะกรูดแคระ", "เฟิร์นใบมะขาม", "โหระพา", "พลูด่าง"] : ["Dwarf lime", "Button fern", "Thai basil", "Marble pothos"], price = [180, 95, 35, 120]
      let green = [["4C8F5F", "2F6B4A"], ["7FAE5B", "4F8443"], ["3F8A5C", "24593F"], ["A3BF63", "6F9545"]], pot = ["C96A44", "D9A066", "B9573A", "CFC3AE"]
      b.rect(0, 0, 390, 844, "FBF8F1"); b.text(24, 33, 15, "9:41", "111111", bold); b.rect(336, 22, 26, 12, "FBF8F1", r: 4, edge: "111111", wide: 1.4); b.rect(338.5, 24.5, 17, 7, "111111", r: 2)
      b.text(24, 92, 31, T("ต้นกล้า", "Seedlings"), ink, bold); if !thumb { b.rect(262, 66, 104, 34, ink, r: 17); b.text(314, 88, 14, T("ตะกร้า 2", "Basket 2"), "FFFFFF", half, at: .middle) }
      b.rect(24, 116, 342, 42, "EFE9DB", r: 21); b.text(48, 142, 15, T("หาต้นไม้", "Find a plant"), "7D7A6C", regular)
      for i in 0..<4 {
        let x = 24 + Double(i % 2) * 177, y = 178 + Double(i / 2) * 262
        b.rect(x, y, 165, 246, "FFFFFF", r: 18, edge: "ECE5D5"); b.rect(x + 10, y + 10, 145, 150, ["E8EFDF", "F3E8CF", "E3EDE6", "F1EBDD"][i], r: 12)
        b.turned(x + 82, y + 116, 0, scale: 1.25) { for (n, t) in [-52.0, -26, 0, 26, 52].enumerated() { b.leaf(0, 0, 58 - abs(t) * 0.25, 11 + Double(i % 3) * 2, t, green[i][n % 2], rib: nil) }; b.fill("M-19 -3H19L14 26H-14Z", pot[i]) }
        b.text(x + 14, y + 188, 15.5, names[i], "1B2A21", half); b.text(x + 14, y + 214, 16, "\(price[i])" + T(" บาท", " ฿"), "B0481F", bold); b.dot(x + 138, y + 218, 15, "EFE9DB"); b.line("M\(x + 131) \(y + 218)h14M\(x + 138) \(y + 211)v14", ink, 2.2)
      }
      if thumb {
        b.rect(0, 744, 390, 100, "FBF8F1"); b.line("M0 744H390", "ECE5D5", 1); b.rect(24, 758, 342, 54, ink, r: 27); b.text(48, 792, 17, T("ตะกร้า", "Basket"), "FFFFFF", bold); b.dot(124, 786, 12, "F0B646"); b.text(124, 791, 14, "2", ink, bold, at: .middle); b.text(342, 792, 17, T("275 บาท", "275 ฿"), "FFFFFF", bold, at: .end)
      } else {
        b.rect(0, 772, 390, 72, "FFFFFF"); b.line("M0 772H390", "ECE5D5", 1)
        for (i, w) in [T("ร้าน", "Shop"), T("ของฉัน", "Mine"), T("ช่วย", "Help")].enumerated() { let x = 70 + Double(i) * 125; b.dot(x, 798, 9, i == 0 ? ink : "9A978A"); b.dot(x, 798, 6.6, "FFFFFF"); b.text(x, 826, 12, w, i == 0 ? ink : "8A877A", half, at: .middle) }
      }
      b.rect(128, 829, 134, 5, "111111", r: 2.5, 0.85)
    }
    // ── the river: a map, a chart, what its camera sees, and the staff in the water ──
    case "map": return on(800, 600) { b in
      var r = Chance(5)
      let river = "M-20 96C120 88 196 168 268 246C330 312 360 322 452 326C560 330 588 396 640 470C676 520 742 548 830 556"
      b.rect(0, 0, 800, 600, "EDE9DC")
      for _ in 0..<24 { let x = r() * 800, y = r() * 600, p = (60 + r() * 90, -14 + r() * 28, -10 + r() * 20, 50 + r() * 60, -70 - r() * 60, -8 + r() * 16); b.fill("M\(x) \(y)l\(p.0) \(p.1)l\(p.2) \(p.3)l\(p.4) \(p.5)Z", r.of(["DFE6CF", "E6E1CC", "D6E0C6", "E9E2D0"])) }
      for (d, w) in [("M-10 430C140 400 240 470 380 420S640 250 820 262", 13.0), ("M180 -10C200 120 160 260 220 400S260 560 240 620", 10), ("M560 -10C540 100 600 190 560 300S520 480 560 620", 10), ("M-10 250C80 240 130 300 200 300", 7), ("M620 90C700 110 740 90 820 120", 7)] { b.line(d, "FFFFFF", w) }
      b.line(river, "7FC2CB", 54); b.line(river, "A9D9DE", 30); b.line("M452 326C470 250 540 200 560 120C566 90 560 40 566 -20", "8ECBD3", 20); b.line("M546 366l46 -34", "6B6352", 9)
      for (x, y, n, v, s, right) in [(150.0, 128.0, T("สถานีเหนือ", "North"), "2.41", "2C9AA6", true), (396, 325, T("สะพานไม้", "Wooden bridge"), "2.87", "D9480F", true), (676, 516, T("ท่าน้ำ", "The pier"), "1.96", "2C9AA6", false)] {
        let w = th ? 176.0 : 186, left = right ? x + 26 : x - 26 - w
        b.dot(x, y, 17, "FFFFFF"); b.dot(x, y, 11, s); b.rect(left, y - 31, w, 62, "FFFFFF", r: 13, edge: "D8D2C2"); b.text(left + 15, y - 5, 18, n, "33413A", half); b.text(left + 15, y + 20, 20, v + T(" ม.", " m"), s == "D9480F" ? "B23A08" : "1C6B77", bold)
      }
      b.line("M40 556H160M40 550V562M160 550V562", "6B6352", 2.5, round: false); b.text(40, 580, 15, T("1 กม.", "1 km"), "6B6352", half)
    }
    case "level": return on(800, 520) { b in
      let v = [1.92, 1.95, 2.02, 2.0, 2.06, 2.15, 2.11, 2.2, 2.28, 2.35, 2.33, 2.44, 2.61, 2.87], days = th ? ["พ", "พฤ", "ศ", "ส", "อา", "จ", "อ"] : ["Wed", "Thu", "Fri", "Sat", "Sun", "Mon", "Tue"]
      func X(_ i: Int) -> Double { 92 + Double(i) * 50.5 }
      func Y(_ z: Double) -> Double { 420 - (z - 1.6) * 196 }
      b.rect(0, 0, 800, 520, "FFFFFF"); b.text(40, 56, 28, T("น้ำที่สะพานไม้ 7 วัน", "Water at the wooden bridge, 7 days"), "1E2B2E", bold)
      for z in [1.8, 2.2, 2.6, 3.0] { b.line("M92 \(Y(z))H764", "E7E9E8", 2); b.text(76, Y(z) + 6, 18, String(format: "%.1f", z), "7B8587", regular, at: .end) }
      b.line("M92 \(Y(3.2))H764", "D9480F", 3, dash: [9, 8], round: false); b.text(92, Y(3.2) - 11, 18, T("เตือนที่ 3.20 ม.", "alarm at 3.20 m"), "B23A08", half)
      let p = v.enumerated().map { "\($0 == 0 ? "M" : "L")\(X($0)) \(Y($1))" }.joined()
      b.fill("\(p)L\(X(13)) 420L92 420Z", "2C9AA6", 0.13); b.line(p, "2C9AA6", 6); b.dot(X(13), Y(2.87), 13, "FFFFFF"); b.dot(X(13), Y(2.87), 9, "2C9AA6"); b.text(X(13) - 20, Y(2.87) - 6, 30, "2.87", "1C6B77", bold, at: .end)
      for (i, d) in days.enumerated() { b.text(X(i * 2) + 25, 456, 18, d, i == 6 ? "1E2B2E" : "7B8587", i == 6 ? bold : regular, at: .middle) }
      b.text(40, 496, 16, T("อ่านทุก 12 ชั่วโมง ถึงวันนี้ 6:00", "Read every 12 hours, up to today 6:00"), "7B8587", regular)
    }
    case "camera": return on(800, 500) { b in
      var r = Chance(3)
      b.shade("M0 0H800V250H0Z", CGRect(x: 0, y: 0, width: 800, height: 250), .zero, CGPoint(x: 0, y: 1), [(0, "27314A"), (0.3, "4E4A62"), (0.55, "8F6B70"), (0.78, "D08D66"), (1, "F0BC7C")])
      b.soft(2.4) { $0.dot(548, 236, 30, "FFE3A6") }
      b.shade("M0 248H800V500H0Z", CGRect(x: 0, y: 248, width: 800, height: 252), .zero, CGPoint(x: 0, y: 1), [(0, "C98A60"), (0.3, "5D5468"), (1, "161D2C")])
      b.soft(2.4) { $0.fill("M0 250V214C60 196 110 206 160 198S260 214 330 206S430 226 500 224S640 206 700 212S780 200 800 206V250Z", "1F2738") }
      for _ in 0..<70 { let y = 256 + pow(r(), 1.5) * 236, w = 14 + (y - 250) * 0.55 * r(), x = 548 + (r() - 0.5) * (60 + (y - 250) * 1.1); b.oval(x, y, w, 1.2 + (y - 250) * 0.012, "FFD292", 0.18 + r() * 0.5) }
      for _ in 0..<60 { let y = 262 + r() * 232, x = r() * 800, w = 20 + r() * 60; b.oval(x, y, w, 1 + (y - 250) * 0.012, r() > 0.5 ? "0E1420" : "8C7480", 0.12 + r() * 0.25) }
      b.fill("M92 500V170h12V500Z", "10151F"); for y in stride(from: 214, to: 420, by: 48) { b.fill("M84 \(y)h28v7H84Z", "E9E2D0") }; b.fill("M0 418C80 404 150 420 210 446S300 492 330 500H0Z", "10151F")
      for _ in 0..<22 { let x = r() * 230, q = (-6 + r() * 12, -50 - r() * 40, -18 + r() * 44, -86 - r() * 76); b.line("M\(x) 500q\(q.0) \(q.1) \(q.2) \(q.3)", "0C111A", 2 + r() * 2) }
      b.text(776, 476, 20, "28 Dec 2026  18:05", "FFFFFF", "Menlo-Regular", at: .end, 0.85)
    }
    case "gauge": return on(600, 800) { b in
      var r = Chance(21)
      func Y(_ v: Double) -> Double { 520 - (v - 1.96) * 1060 }
      b.shade("M0 0H600V800H0Z", CGRect(x: 0, y: 0, width: 600, height: 800), .zero, CGPoint(x: 0, y: 1), [(0, "7C9270"), (1, "A8AE86")])
      b.soft(15) { q in for _ in 0..<46 { let p = (r() * 640 - 20, r() * 400, 24 + r() * 60, 20 + r() * 46); q.oval(p.0, p.1, p.2, p.3, r.of(["5E7A50", "7D9862", "47613F", "97A871", "C3C99A"])) } }
      b.shade("M0 430H600V800H0Z", CGRect(x: 0, y: 430, width: 600, height: 370), .zero, CGPoint(x: 0, y: 1), [(0, "8B8F6E"), (0.5, "6D7256"), (1, "4B5140")])
      b.soft(3.2) { q in for _ in 0..<46 { let y = 436 + r() * 360, x = r() * 600, w = 30 + r() * 90; q.oval(x, y, w, 1.5 + (y - 430) * 0.014, r() > 0.55 ? "C9CDA8" : "3C4234", 0.16 + r() * 0.28) } }
      b.soft(3.2, alpha: 0.5) { $0.fill("M214 524H436L452 800H196Z", "E7DFC8"); $0.fill("M236 548h70v14h-70ZM240 590h62v14h-62ZM234 640h74v14h-74Z", "B3261E", 0.7) }
      b.clipped("M0 0H600V522H0Z") {
        b.c.translateBy(x: 320, y: 520); b.c.rotate(by: -1.4 * .pi / 180); b.c.translateBy(x: -320, y: -520)
        b.soft(3.2, alpha: 0.32) { $0.rect(205, 0, 232, 570, "2A2A22") }
        b.shade("M216 -50H428V570H216Z", CGRect(x: 216, y: 0, width: 212, height: 570), .zero, CGPoint(x: 1, y: 0), [(0, "F6F1E3"), (0.7, "EAE2CE"), (1, "BDB398")]); b.rect(216, -50, 12, 620, "8E876F", 0.55)
        for i in stride(from: 0, to: 40, by: 2) { let y = Y(1.6 + Double(i) * 0.02); b.rect(i % 10 == 0 ? 236 : i % 4 != 0 ? 268 : 252, y - 21.2, i % 10 == 0 ? 74 : i % 4 != 0 ? 42 : 58, 11.1, "B3261E") }
        for v in [1.9, 2.0, 2.1, 2.2, 2.3] { b.text(326, Y(v) + 12, 46, String(format: "%.1f", v), "1B1B1B", "AvenirNextCondensed-Heavy") }
        b.rect(216, 432, 212, 92, "6E6F50", 0.26)
      }
      b.soft(3.2) { $0.fill("M184 522Q320 508 460 524Q320 540 184 522Z", "D9DBBB", 0.7) }; b.line("M190 522Q320 512 454 523", "F3F1D8", 3, 0.8)
      b.soft(3.2) { q in for i in 0..<13 { let x = i < 7 ? r() * 150 : 480 + r() * 130, p = (-10 + r() * 20, -150 - r() * 120, -30 + r() * 60, -260 - r() * 210); q.line("M\(x) 800q\(p.0) \(p.1) \(p.2) \(p.3)", ["3F5A34", "5B7A44", "2F4629"][i % 3], 7 + r() * 8) } }
    }
    // ── the week on the roof ──
    case "sun": return on(800, 560) { b in
      let v = [28.1, 29.6, 22.4, 30.8, 31.2, 17.9, 26.4], d = th ? ["พ", "พฤ", "ศ", "ส", "อา", "จ", "อ"] : ["Wed", "Thu", "Fri", "Sat", "Sun", "Mon", "Tue"]
      b.rect(0, 0, 800, 560, "1B2233"); b.text(44, 66, 30, T("แดดสัปดาห์นี้", "Sun this week"), "FFFFFF", bold); b.text(756, 66, 46, "186.4", "F0B646", bold, at: .end); b.text(756, 96, 20, "kWh", "AEB6C8", half, at: .end)
      for (i, z) in v.enumerated() { let x = 44 + Double(i) * 103, best = z == 31.2; b.rect(x, 480 - z * 10.6, 88, z * 10.6, best ? "F0B646" : "4B5A7D", r: 12); b.text(x + 44, 470 - z * 10.6, 20, String(format: "%.1f", z), best ? "F0B646" : "AEB6C8", half, at: .middle); b.text(x + 44, 520, 21, d[i], "AEB6C8", half, at: .middle) }
    }
    // ── where the cat was at night, on the gardens seen from above ──
    case "cat": return on(720, 540) { b in
      var r = Chance(9)
      let way = "M392 262C440 236 470 212 520 220S640 250 660 200S620 110 540 130S400 120 380 90S250 80 210 130S150 240 190 300S240 420 330 430S430 400 420 350S410 320 396 306"
      b.rect(0, 0, 720, 540, "C8D6A8")
      for (x, y, w, h, s) in [(20.0, 20.0, 210.0, 150.0, "B4C88F"), (250, 20, 190, 150, "BFD09B"), (460, 20, 240, 190, "A9C184"), (20, 190, 160, 200, "BFD09B"), (500, 230, 200, 150, "B9CC95"), (20, 410, 260, 110, "A9C184"), (300, 420, 180, 100, "B4C88F"), (500, 400, 200, 120, "BFD09B")] { b.rect(x, y, w, h, s, r: 10) }
      b.line("M0 180H480M190 180V400H720M480 0V400", "E9E3D2", 17, round: false)
      for (i, p) in [(60.0, 50.0, 92.0, 74.0), (300, 52, 88, 70), (566, 60, 96, 84), (54, 262, 80, 78), (556, 268, 92, 74), (90, 436, 100, 58), (560, 432, 92, 60)].enumerated() { b.rect(p.0, p.1, p.2, p.3, ["C98A6B", "B9765A", "D3A07E", "C07F62"][i % 4], r: 4); b.line("M\(p.0) \(p.1 + p.3 / 2)H\(p.0 + p.2)", "FFFFFF", 3, 0.32, round: false) }
      for _ in 0..<32 { let x = r() * 720, y = r() * 540, d = 8 + r() * 13; b.oval(x, y, d, d, r.of(["7FA35F", "6D9354", "8FB06C"]), 0.88) }
      b.rect(250, 236, 150, 112, "8A4F3A", r: 6); b.line("M250 292H400", "FFFFFF", 3, 0.34, round: false); b.text(325, 380, 20, T("บ้าน", "home"), "2F3A22", bold, at: .middle)
      b.line(way, "FFFFFF", 9); b.line(way, "C2577A", 5, dash: [2, 11]); b.dot(660, 200, 20, "FFFFFF"); b.dot(660, 200, 14, "C2577A"); b.rect(528, 146, th ? 118 : 132, 36, "FFFFFF", r: 18); b.text(th ? 587 : 594, 170, 18, T("นั่ง 41 นาที", "sat for 41 min"), "8E3557", half, at: .middle)
    }
    default: return nil
    }
  }
}
