import CoreGraphics
import Foundation
import ImageIO
import OracleCore
import QuartzCore
import SwiftUI

/// The pictures of the kitten on the screen: finished ones, each read and dyed once. Its scarf has the colour of the oracle it belongs to
@MainActor public enum Kittens {
  /// of a picture, in points, where it is shown as large as it is
  public static let size = CGSize(width: 94, height: 120)
  public static var folder: URL? = Bundle.main.resourceURL?.appending(path: "mascot")
  private static var kept: [String: CGImage] = [:]

  /// NAME, or NAME-left for one that looks the other way. colour: "#4A6CD4"; nil: the grey scarf it has by itself
  public static func picture(_ name: String, _ colour: String? = nil) -> CGImage? {
    let key = "\(name) \(colour ?? "")"
    if let i = kept[key] { return i }
    let isLeft = name.hasSuffix("-left"), plain = isLeft ? String(name.dropLast(5)) : name
    guard let i = file(plain), let c = canvas(i.width, i.height) else { return nil }
    let all = CGRect(x: 0, y: 0, width: i.width, height: i.height)
    if isLeft { c.translateBy(x: all.width, y: 0); c.scaleBy(x: -1, y: 1) }
    c.draw(i, in: all)
    if let colour, let s = file(plain + "-scarf"), let d = canvas(i.width, i.height) {
      d.draw(s, in: all)
      d.setBlendMode(.multiply)
      let rgb = RGB(colour)
      d.setFillColor(CGColor(srgbRed: rgb.r, green: rgb.g, blue: rgb.b, alpha: 1))
      d.fill(all)
      d.setBlendMode(.destinationIn)
      d.draw(s, in: all)
      if let s = d.makeImage() { c.draw(s, in: all) }
    }
    let made = c.makeImage()
    kept[key] = made
    return made
  }
  /// The pictures of one movement, in their order: walk-1, walk-2 … as many as there are. They are one loop
  public static func frames(_ name: String, _ colour: String? = nil, isLeft: Bool = false) -> [CGImage] {
    let key = "\(name) \(colour ?? "") \(isLeft)"
    if let f = loops[key] { return f }
    var all: [CGImage] = []
    while let i = picture("\(name)-\(all.count + 1)" + (isLeft ? "-left" : ""), colour) { all.append(i) }
    loops[key] = all
    return all
  }
  private static var loops: [String: [CGImage]] = [:]
  /// pictures in a second
  public static let pace = 10.0
  /// What it does where it stands: a few rounds, and then it holds still. nil: this pose has one picture
  public static func moves(_ p: Parts.Mascot.Pose, _ colour: String?, _ kind: Doing.Kind? = nil) -> CAAnimation? {
    // (who thinks sits still: that picture has no frames)
    let name = look(p, kind), f = frames(name, colour)
    guard f.count > 1 else { return nil }
    let a = loop(f, name == "writes" ? 2.5 : 8)
    a.repeatCount = p == .works ? 4 : 3
    return a
  }
  /// in the person's hand, for as long as it is there: held by the skin of its neck, and swinging
  public static func swings(_ colour: String?) -> CAAnimation { let a = loop(frames("held", colour), 7); a.repeatCount = .infinity; return a }
  /// where the fingers have it in that picture, from the upper left, of its width and height
  public static let nape = CGPoint(x: 0.425, y: 0.388)
  /// what it looks like: who thinks sits still with three dots over its head, who writes an answer has lines there that grow, and who uses a tool has the laptop
  public static func look(_ p: Parts.Mascot.Pose, _ kind: Doing.Kind?) -> String { p != .works ? p.rawValue : kind == .think ? "thinks" : kind == .write ? "writes" : p.rawValue }
  /// The first place where nobody stands. way: so far can they go, in points; from the right end or from the left; high: points over the lower edge
  public static func free(_ taken: [MascotSpot], way: CGSize, isRight: Bool, high: Double) -> MascotSpot {
    let all = (0..<8).map { n in let x = (24 + 188 * Double(n)) / max(1, way.width); return MascotSpot(isRight ? 1 - x : x, high / max(1, way.height)) }
    return all.first { s in !taken.contains { abs($0.x - s.x) * way.width < 110 && abs($0.y - s.y) * way.height < 90 } } ?? all[0]
  }
  /// one round of them
  public static func loop(_ f: [CGImage], _ pace: Double = pace) -> CAKeyframeAnimation {
    let a = CAKeyframeAnimation(keyPath: "contents")
    (a.values, a.calculationMode, a.duration) = (f, .discrete, Double(f.count) / pace)
    a.keyTimes = (0...f.count).map { NSNumber(value: Double($0) / Double(f.count)) }
    return a
  }
  /// Where the person put the one of this oracle: it is there again the next time. Of the last forty
  public static func place(_ id: String) -> MascotSpot? { (UserDefaults.standard.dictionary(forKey: "mascot.places")?[id] as? [Double]).flatMap { $0.count > 1 ? MascotSpot($0[0], $0[1]) : nil } }
  public static func keep(_ s: MascotSpot, _ id: String) {
    guard !Boot.shared.isStage else { return }
    var all = (UserDefaults.standard.dictionary(forKey: "mascot.places") as? [String: [Double]] ?? [:]).filter { $0.key != id }
    while all.count >= 40, let old = all.min(by: { ($0.value.last ?? 0) < ($1.value.last ?? 0) }) { all[old.key] = nil }
    all[id] = [s.x, s.y, Date.now.timeIntervalSince1970]
    UserDefaults.standard.set(all, forKey: "mascot.places")
  }
  // ── the bin: one that was let go over it is gone for today on this device, and costs nothing ──
  private static var away: [String: Double] { Boot.shared.isStage ? thrown : UserDefaults.standard.dictionary(forKey: "mascot.away") as? [String: Double] ?? [:] }
  private static var thrown: [String: Double] = [:]
  private static func write(_ a: [String: Double]) { if Boot.shared.isStage { thrown = a } else { UserDefaults.standard.set(a, forKey: "mascot.away") } }
  public static func isAway(_ id: String) -> Bool { away[id].map { Calendar.current.isDateInToday(Date(timeIntervalSince1970: $0)) } ?? false }
  public static func throwAway(_ id: String) { write(away.filter { isAway($0.key) }.merging([id: Date.now.timeIntervalSince1970]) { _, b in b }) }
  /// the app was switched off: with it on again all are there
  public static func allBack() { if !away.isEmpty { write([:]) } }
  /// of the bin, and how near a kitten has to be to fall into it
  public static let binSize = 76.0, near = 84.0
  public static func bin(isOpen: Bool) -> CGImage? {
    let r = ImageRenderer(content: Image(systemName: isOpen ? "trash.fill" : "trash").font(.system(size: isOpen ? 30 : 25, weight: .medium)).foregroundStyle(.white).frame(width: isOpen ? 72 : 60, height: isOpen ? 72 : 60)
      .background(isOpen ? Color(red: 0.82, green: 0.2, blue: 0.16) : Color(white: 0.2), in: .circle).overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1.5)).frame(width: binSize, height: binSize))
    r.scale = 2
    return r.cgImage
  }
  private static func file(_ n: String) -> CGImage? {
    guard let u = folder?.appending(path: n + ".png"), let s = CGImageSourceCreateWithURL(u as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(s, 0, nil)
  }
  private static func canvas(_ w: Int, _ h: Int) -> CGContext? { CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) }

  /// Its name, or what it says: one finished picture, two pixels to a point
  /// does: under its name, what it does now
  public static func words(_ s: String, does: String? = nil, says: Bool, isDark: Bool) -> CGImage? {
    let r = ImageRenderer(content: Tag(words: s, does: says ? nil : does, says: says, isDark: isDark))
    r.scale = 2
    return r.cgImage
  }
  private struct Tag: View {
    let words: String, does: String?, says: Bool, isDark: Bool
    var body: some View {
      VStack(spacing: 1) {
        Text(words).font(.system(size: says ? 15 : 11, weight: says ? .regular : .semibold)).foregroundStyle(isDark ? .white : .black).lineLimit(says ? 2 : 1).multilineTextAlignment(.center).frame(maxWidth: says ? 240 : 104)
        if let does { Text(does).font(.system(size: 11)).foregroundStyle((isDark ? Color.white : .black).opacity(0.72)).lineLimit(1).truncationMode(.middle).frame(maxWidth: 150) }
      }.fixedSize(horizontal: true, vertical: true).padding(.horizontal, says ? 14 : 8).padding(.vertical, says ? 9 : 3)
        .background(isDark ? Color(white: 0.17) : .white, in: .rect(cornerRadius: says ? 14 : 9, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: says ? 14 : 9, style: .continuous).strokeBorder((isDark ? Color.white : .black).opacity(0.16), lineWidth: 1))
    }
  }
}
