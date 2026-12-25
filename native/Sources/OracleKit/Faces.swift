import ImageIO
import OracleCore
import SwiftUI

/// pictures at the size they are drawn, kept in memory. A face is small, so it is read at once and never flickers in.
@MainActor public enum Pictures {
  private static let cache = NSCache<NSString, PlatformImage>()
  public static func image(_ url: URL, max side: CGFloat = 256) -> PlatformImage? {
    // a picture out of a transcript is its own bytes as an address, megabytes long: its length and both ends name it
    let whole = url.absoluteString
    let key = "\(whole.count > 400 ? "\(whole.count):\(whole.prefix(80))\(whole.suffix(120))" : whole)@\(Int(side))" as NSString
    if let hit = cache.object(forKey: key) { return hit }
    let source: CGImageSource?
    if url.isFileURL { source = CGImageSourceCreateWithURL(url as CFURL, nil) }
    else if url.scheme == "data", let d = try? Data(contentsOf: url) { source = CGImageSourceCreateWithData(d as CFData, nil) }
    else { return nil }
    let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: side * 2, kCGImageSourceCreateThumbnailWithTransform: true]
    guard let source, let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
    #if os(macOS)
    let img = NSImage(cgImage: cg, size: NSSize(width: CGFloat(cg.width) / 2, height: CGFloat(cg.height) / 2))
    #else
    let img = UIImage(cgImage: cg, scale: 2, orientation: .up)
    #endif
    cache.setObject(img, forKey: key)
    return img
  }
}

/// an oracle's face: its picture, else its emoji (or first letter) on its colour.
/// corner nil = a circle; else the corner radius as a part of the size (0.34 = a soft square)
public struct FaceView: View {
  let face: Face, size: CGFloat, corner: CGFloat?
  public init(_ face: Face, size: CGFloat, corner: CGFloat? = nil) { self.face = face; self.size = size; self.corner = corner }
  public var body: some View {
    let ground = RGB(face.color)
    ZStack {
      if let url = face.image, let img = Pictures.image(url, max: 192) {
        Image(platform: img).resizable().interpolation(.high).aspectRatio(contentMode: .fill).frame(width: size, height: size)
      } else {
        ground.color
        Text(face.emoji).font(.system(size: size * (isLetter ? 0.44 : 0.52), weight: .semibold)).foregroundStyle(ground.text.color).fixedSize()
      }
    }
    .frame(width: size, height: size)
    .clipShape(RoundedRectangle(cornerRadius: corner.map { $0 * size } ?? size / 2, style: .continuous))
    .accessibilityHidden(true)
  }
  private var isLetter: Bool { face.emoji.unicodeScalars.first.map { CharacterSet.alphanumerics.contains($0) } ?? false }
}
