// Draws the app icons: one mark (a chat bubble that holds the oracle's four-point star) on a tile for each, so the
// apps are told apart in the Dock at a glance. swift scripts/icon.swift <maus|grok|open|one|desk> <out.png> [phone|dark|tinted];
// scripts/icons.sh turns the pictures into icons/<app>.icns, and into the icons of the iPhone and iPad apps: the whole
// square (phone), only the mark for a dark home screen (dark), and in greys for one that is tinted (tinted).
import AppKit
import CoreGraphics

struct Look { var top: CGColor, bottom: CGColor, bubble: CGColor, star: CGColor, rim: CGColor }
func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor { CGColor(red: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: a) }
let looks: [String: Look] = [
  "maus": Look(top: rgb(0xFFFFFF), bottom: rgb(0xE9E6DF), bubble: rgb(0x126FD4), star: rgb(0xFFFFFF), rim: rgb(0x000000, 0.08)),
  "grok": Look(top: rgb(0x2A2A2C), bottom: rgb(0x060607), bubble: rgb(0xFAFAFA), star: rgb(0x0A0A0A), rim: rgb(0xFFFFFF, 0.10)),
  "open": Look(top: rgb(0x6C9BFF), bottom: rgb(0x1F55C4), bubble: rgb(0xFFFFFF), star: rgb(0x2D6BE8), rim: rgb(0xFFFFFF, 0.18)),
  "one": Look(top: rgb(0x2FA37C), bottom: rgb(0x0B5B45), bubble: rgb(0xFFFFFF), star: rgb(0x0B6B50), rim: rgb(0xFFFFFF, 0.16)),
  "desk": Look(top: rgb(0xF2BC55), bottom: rgb(0xB9701A), bubble: rgb(0xFFFFFF), star: rgb(0x9A5A10), rim: rgb(0xFFFFFF, 0.18)),
]
/// on a dark home screen iOS lays its own dark ground under the mark; a tinted one takes only how light it is
let dark: [String: Look] = [
  "maus": Look(top: rgb(0, 0), bottom: rgb(0, 0), bubble: rgb(0x3D8FEF), star: rgb(0xFFFFFF), rim: rgb(0, 0)),
  "grok": Look(top: rgb(0, 0), bottom: rgb(0, 0), bubble: rgb(0xF2F2F2), star: rgb(0x0A0A0A), rim: rgb(0, 0)),
  "open": Look(top: rgb(0, 0), bottom: rgb(0, 0), bubble: rgb(0x9DBDFF), star: rgb(0x123A8C), rim: rgb(0, 0)),
  "one": Look(top: rgb(0, 0), bottom: rgb(0, 0), bubble: rgb(0x4CC79E), star: rgb(0x073B2C), rim: rgb(0, 0)),
  "desk": Look(top: rgb(0, 0), bottom: rgb(0, 0), bubble: rgb(0xE5B454), star: rgb(0x4A2A05), rim: rgb(0, 0)),
]
let tinted = Look(top: rgb(0x2C2C2C), bottom: rgb(0x0E0E0E), bubble: rgb(0xE8E8E8), star: rgb(0x1A1A1A), rim: rgb(0, 0))
let args = CommandLine.arguments
let kind = args.count == 4 ? args[3] : "", phone = ["phone", "dark", "tinted"].contains(kind)
guard args.count == 3 || phone, let look = kind == "tinted" ? tinted : (kind == "dark" ? dark : looks)[args[1]] else { print("usage: icon.swift maus|grok|open|one|desk out.png [phone|dark|tinted]"); exit(2) }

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
if !phone { c.addPath(CGPath(roundedRect: tile.insetBy(dx: 2, dy: 2), cornerWidth: 184, cornerHeight: 184, transform: nil)); c.setStrokeColor(look.rim); c.setLineWidth(4); c.strokePath() }

// the bubble, with its tail at the lower left
let body = CGRect(x: 262, y: 356, width: 500, height: 384)
let bubble = CGMutablePath()
bubble.addRoundedRect(in: body, cornerWidth: 132, cornerHeight: 132)
bubble.move(to: CGPoint(x: 330, y: 372))
bubble.addQuadCurve(to: CGPoint(x: 296, y: 262), control: CGPoint(x: 336, y: 300))
bubble.addQuadCurve(to: CGPoint(x: 452, y: 362), control: CGPoint(x: 382, y: 282))
bubble.closeSubpath()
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
// (Oracle Desk counts: ticks stand where the others have the star)
if args[1] == "desk" {
  for (i, h) in [150.0, 216, 176, 120].enumerated() { c.addPath(CGPath(roundedRect: CGRect(x: mid.x - 141 + CGFloat(i) * 78, y: mid.y - 108, width: 48, height: h), cornerWidth: 18, cornerHeight: 18, transform: nil)) }
  c.setFillColor(look.star); c.fillPath()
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

let rep = NSBitmapImageRep(cgImage: c.makeImage()!)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[2]))
