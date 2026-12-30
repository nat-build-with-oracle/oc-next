import ImageIO
import OracleCore
import SwiftUI
import UniformTypeIdentifiers

/// pictures at the size they are drawn, kept in memory. A face is small, so it is read at once and never flickers in.
@MainActor public enum Pictures {
  /// (so much of it stays when nobody shows it: whoever does holds it)
  private static let cache = { let c = NSCache<NSString, PlatformImage>(); c.totalCostLimit = room; return c }()
  #if os(macOS)
  private static let room = 96 << 20
  #else
  private static let room = 48 << 20
  #endif
  private static func key(_ url: URL, _ side: CGFloat) -> NSString { "\(name(url))@\(Int(side))" as NSString }
  /// The same picture made beside the screen's own work: `image` finds it ready then, and nothing jerks
  /// keeps: false for a large one that whoever shows it holds, and nobody else
  @discardableResult public static func prepare(_ url: URL, max side: CGFloat, keeps: Bool = true) async -> PlatformImage? {
    if let hit = cache.object(forKey: key(url, side)) { return hit }
    return await Task.detached(priority: .userInitiated, operation: { draw(url, side) }).value.map { keep($0, key(url, side), keeps) }
  }
  /// only when it is there already: nothing is read for it
  public static func ready(_ url: URL, max side: CGFloat) -> PlatformImage? { cache.object(forKey: key(url, side)) }
  public static func image(_ url: URL, max side: CGFloat = 256) -> PlatformImage? {
    let key = key(url, side)
    if let hit = cache.object(forKey: key) { return hit }
    return draw(url, side).map { keep($0, key) }
  }
  private nonisolated static func draw(_ url: URL, _ side: CGFloat) -> CGImage? {
    let source: CGImageSource?
    if url.isFileURL { source = CGImageSourceCreateWithURL(url as CFURL, nil) }
    else if url.scheme == "data", let d = try? Data(contentsOf: url) { source = CGImageSourceCreateWithData(d as CFData, nil) }
    else { return nil }
    let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: side * 2, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceShouldCacheImmediately: true]
    return source.flatMap { CGImageSourceCreateThumbnailAtIndex($0, 0, options as CFDictionary) }
  }
  @discardableResult private static func keep(_ cg: CGImage, _ key: NSString, _ keeps: Bool = true) -> PlatformImage {
    #if os(macOS)
    let img = NSImage(cgImage: cg, size: NSSize(width: CGFloat(cg.width) / 2, height: CGFloat(cg.height) / 2))
    #else
    let img = UIImage(cgImage: cg, scale: 2, orientation: .up)
    #endif
    if keeps { cache.setObject(img, forKey: key, cost: cg.bytesPerRow * cg.height) }
    return img
  }
  /// a picture out of a transcript is its own bytes as an address, megabytes long: its length and both ends name it
  private static func name(_ url: URL) -> String {
    let whole = url.absoluteString, n = whole.utf8.count
    return n > 400 ? "\(n):\(whole.prefix(80))\(whole.suffix(120))" : whole
  }
  private static var written: [String: URL] = [:]
  /// Quick Look opens files only: a picture out of a transcript is written down first, once
  static func file(_ url: URL, called title: String) -> URL? {
    if url.isFileURL { return url }
    let id = name(url)
    if let hit = written[id], FileManager.default.fileExists(atPath: hit.path) { return hit }
    guard let d = try? Data(contentsOf: url), let s = CGImageSourceCreateWithData(d as CFData, nil) else { return nil }
    let kind = (CGImageSourceGetType(s) as String?).flatMap { UTType($0)?.preferredFilenameExtension } ?? "png"
    let words = title.replacingOccurrences(of: "/", with: "-"), home = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
    let to = home.appending(path: (words as NSString).pathExtension.isEmpty ? "\(words).\(kind)" : words)
    guard (try? FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)) != nil, (try? d.write(to: to)) != nil else { return nil }
    written[id] = to
    return to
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
        Text(face.emoji).font(.system(size: size * (!isLetter ? 0.52 : face.emoji.count > 1 ? 0.38 : 0.44), weight: .semibold)).foregroundStyle(ground.text.color).fixedSize()
      }
    }
    .frame(width: size, height: size)
    // (a rounded rectangle of half its size is not quite round: one sees it on a large face)
    .clipShape(corner.map { AnyShape(RoundedRectangle(cornerRadius: $0 * size, style: .continuous)) } ?? AnyShape(Circle()))
    .accessibilityHidden(true)
  }
  private var isLetter: Bool { face.emoji.unicodeScalars.first.map { CharacterSet.alphanumerics.contains($0) } ?? false }
}
