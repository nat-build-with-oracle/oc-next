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
  public static func moves(_ p: Parts.Mascot.Pose, _ colour: String?) -> CAAnimation? {
    let f = frames(p.rawValue, colour)
    guard f.count > 1 else { return nil }
    let a = loop(f, 8)
    a.repeatCount = p == .works ? 4 : 3
    return a
  }
  /// one round of them
  public static func loop(_ f: [CGImage], _ pace: Double = pace) -> CAKeyframeAnimation {
    let a = CAKeyframeAnimation(keyPath: "contents")
    (a.values, a.calculationMode, a.duration) = (f, .discrete, Double(f.count) / pace)
    a.keyTimes = (0...f.count).map { NSNumber(value: Double($0) / Double(f.count)) }
    return a
  }
  private static func file(_ n: String) -> CGImage? {
    guard let u = folder?.appending(path: n + ".png"), let s = CGImageSourceCreateWithURL(u as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(s, 0, nil)
  }
  private static func canvas(_ w: Int, _ h: Int) -> CGContext? { CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) }

  /// Its name, or what it says: one finished picture, two pixels to a point
  public static func words(_ s: String, says: Bool, isDark: Bool) -> CGImage? {
    let r = ImageRenderer(content: Tag(words: s, says: says, isDark: isDark))
    r.scale = 2
    return r.cgImage
  }
  private struct Tag: View {
    let words: String, says: Bool, isDark: Bool
    var body: some View {
      Text(words).font(.system(size: says ? 15 : 11, weight: says ? .regular : .semibold)).foregroundStyle(isDark ? .white : .black).lineLimit(says ? 2 : 1).multilineTextAlignment(.center)
        .frame(maxWidth: says ? 240 : 104).fixedSize(horizontal: true, vertical: true).padding(.horizontal, says ? 14 : 8).padding(.vertical, says ? 9 : 3)
        .background(isDark ? Color(white: 0.17) : .white, in: .rect(cornerRadius: says ? 14 : 9, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: says ? 14 : 9, style: .continuous).strokeBorder((isDark ? Color.white : .black).opacity(0.16), lineWidth: 1))
    }
  }
}
