// Draws the app icons: one mark (a chat bubble that holds the oracle's four-point star) on a tile for each, so the
// apps are told apart in the Dock at a glance. swift scripts/icon.swift <maus|grok|open|one|desk|desk-…> <out.png> [phone|dark|tinted];
// scripts/icons.sh turns the pictures into icons/<app>.icns, and into the icons of the iPhone and iPad apps: the whole
// square (phone), only the mark for a dark home screen (dark), and in greys for one that is tinted (tinted).
import AppKit
import CoreGraphics
import SwiftUI

/// lit: the one tick of Oracle Desk that is lit
struct Look { var top: CGColor, bottom: CGColor, bubble: CGColor, star: CGColor, rim: CGColor, lit: CGColor? = nil }
func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor { CGColor(red: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: a) }
let looks: [String: Look] = [
  "maus": Look(top: rgb(0xFFFFFF), bottom: rgb(0xE9E6DF), bubble: rgb(0x126FD4), star: rgb(0xFFFFFF), rim: rgb(0x000000, 0.08)),
  "grok": Look(top: rgb(0x2A2A2C), bottom: rgb(0x060607), bubble: rgb(0xFAFAFA), star: rgb(0x0A0A0A), rim: rgb(0xFFFFFF, 0.10)),
  "open": Look(top: rgb(0x6C9BFF), bottom: rgb(0x1F55C4), bubble: rgb(0xFFFFFF), star: rgb(0x2D6BE8), rim: rgb(0xFFFFFF, 0.18)),
  "one": Look(top: rgb(0x2FA37C), bottom: rgb(0x0B5B45), bubble: rgb(0xFFFFFF), star: rgb(0x0B6B50), rim: rgb(0xFFFFFF, 0.16)),
  "discord": Look(top: rgb(0x7C6BE8), bottom: rgb(0x33248F), bubble: rgb(0xFFFFFF), star: rgb(0x3E2DA8), rim: rgb(0xFFFFFF, 0.18)),
  "desk-gold": Look(top: rgb(0xFFD061), bottom: rgb(0xE48A17), bubble: rgb(0xFFFFFF), star: rgb(0x7E430A), rim: rgb(0xFFFFFF, 0.22), lit: rgb(0xF2A024)),
  "desk-lab": Look(top: rgb(0x323A5C), bottom: rgb(0x0B0E1B), bubble: rgb(0xF7C45C), star: rgb(0x3A2205), rim: rgb(0xFFFFFF, 0.14), lit: rgb(0xFFFFFF)),
  // the others one can choose for Oracle Desk (Signs.swift)
  "desk-teal": Look(top: rgb(0x4CCBC2), bottom: rgb(0x07697A), bubble: rgb(0xFFFFFF), star: rgb(0x0B4F5C), rim: rgb(0xFFFFFF, 0.18), lit: rgb(0x35B9B2)),
  "desk-violet": Look(top: rgb(0xB588E6), bottom: rgb(0x5B2B90), bubble: rgb(0xFFFFFF), star: rgb(0x4A2178), rim: rgb(0xFFFFFF, 0.18), lit: rgb(0xA874E0)),
  "desk-paper": Look(top: rgb(0xFFFFFF), bottom: rgb(0xEAE6DC), bubble: rgb(0x26272E), star: rgb(0xF4EBD6), rim: rgb(0x000000, 0.08), lit: rgb(0xF7BE4F)),
  "desk-grey": Look(top: rgb(0x3A3A3D), bottom: rgb(0x0E0E10), bubble: rgb(0xF0F0F0), star: rgb(0x1C1C1E), rim: rgb(0xFFFFFF, 0.14), lit: rgb(0x9A9A9F)),
]
/// on a dark home screen iOS lays its own dark ground under the mark; a tinted one takes only how light it is
let dark: [String: Look] = [
  "maus": Look(top: rgb(0, 0), bottom: rgb(0, 0), bubble: rgb(0x3D8FEF), star: rgb(0xFFFFFF), rim: rgb(0, 0)),
  "grok": Look(top: rgb(0, 0), bottom: rgb(0, 0), bubble: rgb(0xF2F2F2), star: rgb(0x0A0A0A), rim: rgb(0, 0)),
  "open": Look(top: rgb(0, 0), bottom: rgb(0, 0), bubble: rgb(0x9DBDFF), star: rgb(0x123A8C), rim: rgb(0, 0)),
  "one": Look(top: rgb(0, 0), bottom: rgb(0, 0), bubble: rgb(0x4CC79E), star: rgb(0x073B2C), rim: rgb(0, 0)),
  "desk-gold": Look(top: rgb(0, 0), bottom: rgb(0, 0), bubble: rgb(0xF3BE57), star: rgb(0x4A2A05), rim: rgb(0, 0), lit: rgb(0xFFF3D6)),
  "desk-lab": Look(top: rgb(0, 0), bottom: rgb(0, 0), bubble: rgb(0xF4F4F6), star: rgb(0x2B3354), rim: rgb(0, 0), lit: rgb(0xEFA32B)),
  "desk-teal": Look(top: rgb(0, 0), bottom: rgb(0, 0), bubble: rgb(0x5FCBC6), star: rgb(0x06363C), rim: rgb(0, 0), lit: rgb(0xE2FBF8)),
  "desk-violet": Look(top: rgb(0, 0), bottom: rgb(0, 0), bubble: rgb(0xBE97EC), star: rgb(0x33135A), rim: rgb(0, 0), lit: rgb(0xF6ECFF)),
  "desk-paper": Look(top: rgb(0, 0), bottom: rgb(0, 0), bubble: rgb(0xF4EBD6), star: rgb(0x26272E), rim: rgb(0, 0), lit: rgb(0xD9922A)),
  "desk-grey": Look(top: rgb(0, 0), bottom: rgb(0, 0), bubble: rgb(0xBDBDBD), star: rgb(0x1A1A1A), rim: rgb(0, 0), lit: rgb(0xF7F7F7)),
]
let tinted = Look(top: rgb(0x2C2C2C), bottom: rgb(0x0E0E0E), bubble: rgb(0xE8E8E8), star: rgb(0x1A1A1A), rim: rgb(0, 0), lit: rgb(0x8A8A8A))
let args = CommandLine.arguments
// Oracle One and Oracle Desk wear a picture (icons/art, drawn by AI, the word set by us); the marks above are for the others, and for whoever chooses one in the settings
// (a path is the picture itself: that of an oracle with an app of its own, scripts/solo.sh)
let isOwn = args.count > 1 && args[1].contains("/")
let art = args.count > 2 ? NSImage(contentsOfFile: isOwn ? args[1] : "icons/art/\(args[1]).jpg")?.cgImage(forProposedRect: nil, context: nil, hints: nil) : nil
let kind = args.count == 4 ? args[3] : "", phone = ["phone", "dark", "tinted"].contains(kind)
guard args.count == 3 || phone, let look = kind == "tinted" ? tinted : (kind == "dark" ? dark : looks)[art == nil ? args[1] : args[1] == "one" ? "one" : "desk-gold"] else { print("usage: icon.swift maus|grok|open|one|desk|desk-gold|desk-lab|desk-teal|desk-violet|desk-paper|desk-grey out.png [phone|dark|tinted]"); exit(2) }

let size = 1024
let c = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
// the tile: Apple's grid, 824 of 1024, with its own soft shadow. A phone's icon is the same drawing with the tile's edge
// cut away, 824 made as large as the square
if phone { c.translateBy(x: 512, y: 512); c.scaleBy(x: 1024 / 824, y: 1024 / 824); c.translateBy(x: -512, y: -512) }
let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let shape = phone ? CGPath(rect: tile.insetBy(dx: -2, dy: -2), transform: nil) : CGPath(roundedRect: tile, cornerWidth: 186, cornerHeight: 186, transform: nil)
c.saveGState()
if !phone { c.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: rgb(0x000000, 0.28)) }
c.addPath(shape); c.setFillColor(look.bottom); c.fillPath()
c.restoreGState()
c.saveGState()
c.addPath(shape); c.clip()
c.drawLinearGradient(CGGradient(colorsSpace: nil, colors: [look.top, look.bottom] as CFArray, locations: [0, 1])!, start: CGPoint(x: 0, y: tile.maxY), end: CGPoint(x: 0, y: tile.minY), options: [])
c.restoreGState()
if let art {
  c.saveGState()
  c.addPath(shape); c.clip()
  c.interpolationQuality = .high
  // (one that is not square fills the tile, and its longer side is cut)
  let room = phone ? tile.insetBy(dx: -2, dy: -2) : tile, k = max(room.width / CGFloat(art.width), room.height / CGFloat(art.height)), w = CGFloat(art.width) * k, h = CGFloat(art.height) * k
  c.draw(art, in: CGRect(x: room.midX - w / 2, y: room.midY - h / 2, width: w, height: h))
  // (tinted: only how light it is counts)
  if kind == "tinted" { c.setBlendMode(.saturation); c.setFillColor(rgb(0x808080)); c.fill(tile.insetBy(dx: -4, dy: -4)) }
  c.restoreGState()
}
if !phone { c.addPath(CGPath(roundedRect: tile.insetBy(dx: 2, dy: 2), cornerWidth: 184, cornerHeight: 184, transform: nil)); c.setStrokeColor(look.rim); c.setLineWidth(4); c.strokePath() }

if art == nil {
  // the bubble, with its tail at the lower left
  let isDesk = args[1].hasPrefix("desk")
  let body = CGRect(x: 262, y: 356, width: 500, height: 384)
  let bubble = CGMutablePath()
  if isDesk {
    // (its corners bend as those of the icon itself do)
    let b = CGRect(x: 248, y: 366, width: 528, height: 392), tip = CGPoint(x: 292, y: 272), tail = CGMutablePath()
    tail.move(to: CGPoint(x: b.minX + 70, y: b.minY + 90))
    tail.addCurve(to: tip, control1: CGPoint(x: b.minX + 68, y: b.minY + 20), control2: CGPoint(x: tip.x + 34, y: tip.y + 44))
    tail.addCurve(to: CGPoint(x: b.minX + 250, y: b.minY + 4), control1: CGPoint(x: tip.x + 104, y: tip.y + 6), control2: CGPoint(x: b.minX + 184, y: b.minY + 4))
    tail.addLine(to: CGPoint(x: b.minX + 200, y: b.minY + 160))
    tail.closeSubpath()
    // where the tail leaves the edge there is no corner, and its tip is a little round: that holds at 60 points, a needle does not
    func edge(_ p: CGPath, _ r: CGFloat) -> CGPath { p.copy(strokingWithWidth: 2 * r, lineCap: .round, lineJoin: .round, miterLimit: 1) }
    var p = Path(roundedRect: b, cornerRadius: 152, style: .continuous).cgPath.union(tail)
    p = p.union(edge(p, 34)); p = p.subtracting(edge(p, 34))
    p = p.subtracting(edge(p, 9)); p = p.union(edge(p, 9))
    bubble.addPath(p)
  } else {
    bubble.addRoundedRect(in: body, cornerWidth: 132, cornerHeight: 132)
    bubble.move(to: CGPoint(x: 330, y: 372))
    bubble.addQuadCurve(to: CGPoint(x: 296, y: 262), control: CGPoint(x: 336, y: 300))
    bubble.addQuadCurve(to: CGPoint(x: 452, y: 362), control: CGPoint(x: 382, y: 282))
    bubble.closeSubpath()
  }
  c.saveGState()
  c.setShadow(offset: CGSize(width: 0, height: -8), blur: 22, color: rgb(0x000000, 0.18))
  c.addPath(bubble); c.setFillColor(look.bubble); c.fillPath()
  c.restoreGState()

  // the star: four points, drawn in from the corners
  let mid = CGPoint(x: body.midX, y: body.midY), long: CGFloat = 138, waist: CGFloat = 30
  let star = CGMutablePath()
  for i in 0..<4 {
    let a = CGFloat(i) * .pi / 2, b = a + .pi / 4
    let tip = CGPoint(x: mid.x + cos(a) * long, y: mid.y + sin(a) * long)
    let dip = CGPoint(x: mid.x + cos(b) * waist, y: mid.y + sin(b) * waist)
    if i == 0 { star.move(to: tip) } else { star.addLine(to: tip) }
    star.addLine(to: dip)
  }
  star.closeSubpath()
  // (Oracle Desk counts: ticks stand where the others have the star. One of them is lit: it waits for you)
  if isDesk {
    for (i, h) in [148.0, 224, 182, 116].enumerated() {
      c.addPath(CGPath(roundedRect: CGRect(x: mid.x - 152 + CGFloat(i) * 84, y: mid.y - 102, width: 52, height: h), cornerWidth: 26, cornerHeight: 26, transform: nil))
      c.setFillColor(i == 1 ? look.lit ?? look.star : look.star); c.fillPath()
    }
  } else { c.addPath(star); c.setFillColor(look.star); c.fillPath() }
  // one oracle, many places: the same star again, small, in every corner between its points
  if args[1] == "one" {
    for (x, y) in [(-1.0, -1.0), (-1, 1), (1, -1), (1, 1)] {
      c.saveGState()
      c.translateBy(x: mid.x + x * 118, y: mid.y + y * 104); c.scaleBy(x: 0.3, y: 0.3); c.translateBy(x: -mid.x, y: -mid.y)
      c.addPath(star); c.setFillColor(look.star); c.fillPath()
      c.restoreGState()
    }
  }
}

let rep = NSBitmapImageRep(cgImage: c.makeImage()!)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[2]))
