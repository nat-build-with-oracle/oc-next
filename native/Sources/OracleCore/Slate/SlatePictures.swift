import CryptoKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// The pictures of all canvases, in canvas-pictures: of each file that an oracle hands over two copies of our own, a small one for the canvas and a large one to look at closely.
/// They are drawn anew from bare points, so nothing else that stood in the file goes on; the file itself is never shown, sent or kept. A copy is named by the sum of its file, so
/// the same name is the same picture for ever, and the same picture is read once
public enum SlatePictures {
  public static let small = 960, large = 2048
  static let heaviest = 20 << 20, widest = 64_000_000
  public static func isSum(_ s: String) -> Bool { s.count == 24 && s.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) } }
  public static func folder(_ files: Files) -> URL { files.folder.appending(path: "canvas-pictures") }
  /// nil: it is not here (yet)
  public static func url(_ sum: String, large isLarge: Bool, in folder: URL) -> URL? {
    guard isSum(sum) else { return nil }
    for name in isLarge ? ["\(sum)-l.png", "\(sum)-l.jpg", "\(sum)-s.jpg"] : ["\(sum)-s.jpg"] { let u = folder.appending(path: name); if FileManager.default.fileExists(atPath: u.path) { return u } }
    return nil
  }
  /// On a device: a copy that the Mac made. It is taken for what its first bytes say
  static func keep(_ d: Data, _ sum: String, large isLarge: Bool, in folder: URL) -> Bool {
    guard isSum(sum), isPNG(d) || isJPEG(d) else { return false }
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    return (try? d.write(to: folder.appending(path: isLarge ? "\(sum)-l.\(isPNG(d) ? "png" : "jpg")" : "\(sum)-s.jpg"), options: .atomic)) != nil
  }
  /// what a file is, told by its first bytes and not by its name
  static func isPNG(_ d: Data) -> Bool { d.starts(with: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) }
  static func isJPEG(_ d: Data) -> Bool { d.starts(with: [0xFF, 0xD8, 0xFF]) }

  /// how long the large copy is. Of a long page the width counts: else nobody could read it
  private static func longest(_ w: Int, _ h: Int) -> Int { Double(h) > 2.2 * Double(w) ? max(large, min(h, 8192, 1280 * h / max(1, w))) : large }
  /// Both copies, and how large it is. Takes PNG and JPEG alone
  static func take(_ d: Data, in folder: URL) throws -> SlateVersion {
    guard d.count <= heaviest else { throw SlateNo("a picture has at most 20 MB") }
    guard isPNG(d) || isJPEG(d) else { throw SlateNo("only PNG and JPEG lie on a canvas") }
    let sum = SHA256.hash(data: d).prefix(12).map { String(format: "%02x", $0) }.joined()
    let quiet = [kCGImageSourceShouldCache: false] as CFDictionary
    guard let s = CGImageSourceCreateWithData(d as CFData, quiet), let p = CGImageSourceCopyPropertiesAtIndex(s, 0, quiet) as? [CFString: Any], let w = p[kCGImagePropertyPixelWidth] as? Int, let h = p[kCGImagePropertyPixelHeight] as? Int, w > 0, h > 0 else { throw SlateNo("this picture cannot be read") }
    guard w.multipliedReportingOverflow(by: h).overflow == false, w * h <= widest else { throw SlateNo("a picture has at most 64 million points") }
    guard max(w, h) <= 60 * min(w, h) else { throw SlateNo("this picture is \(w) by \(h): too narrow to be seen") }
    let lies = (p[kCGImagePropertyOrientation] as? Int ?? 1) >= 5, size = SlateVersion(sum: sum, w: Double(lies ? h : w), h: Double(lies ? w : h))
    if url(sum, large: false, in: folder) != nil, url(sum, large: true, in: folder).map({ !$0.lastPathComponent.contains("-s.") }) == true { return size }
    let most = longest(Int(size.w), Int(size.h))
    guard let points = CGImageSourceCreateThumbnailAtIndex(s, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: min(most, max(w, h)), kCGImageSourceCreateThumbnailWithTransform: true] as CFDictionary),
      let big = drawn(points, most), let little = drawn(big, small), let one = written(little, .jpeg, 0.86) else { throw SlateNo("this picture cannot be read") }
    // (letters in a JPEG get ragged: what came as a PNG stays one, unless that is too heavy)
    let png = isPNG(d) ? written(big, .png, 1).flatMap { $0.count < 1_500_000 ? $0 : nil } : nil
    guard let two = png ?? written(big, .jpeg, 0.88) else { throw SlateNo("this picture cannot be read") }
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    do {
      try two.write(to: folder.appending(path: "\(sum)-l.\(png == nil ? "jpg" : "png")"), options: .atomic)
      try one.write(to: folder.appending(path: "\(sum)-s.jpg"), options: .atomic)
    } catch { throw SlateNo("the disk did not take the picture") }
    return size
  }
  /// on white, in plain colours, no longer than so many points
  static func drawn(_ i: CGImage, _ most: Int) -> CGImage? {
    let k = min(1, Double(most) / Double(max(i.width, i.height))), w = max(1, Int((Double(i.width) * k).rounded())), h = max(1, Int((Double(i.height) * k).rounded()))
    guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
    c.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
    c.fill(CGRect(x: 0, y: 0, width: w, height: h))
    c.interpolationQuality = .high
    c.draw(i, in: CGRect(x: 0, y: 0, width: w, height: h))
    return c.makeImage()
  }
  static func written(_ i: CGImage, _ t: UTType, _ quality: Double) -> Data? {
    let out = NSMutableData()
    guard let to = CGImageDestinationCreateWithData(out, t.identifier as CFString, 1, nil) else { return nil }
    CGImageDestinationAddImage(to, i, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
    return CGImageDestinationFinalize(to) ? out as Data : nil
  }

  /// The picture as the oracle gets it, with the ring round the place the person means. at: parts of its width and height
  public static func ringed(_ u: URL, _ at: [[Double]]?) -> Data? {
    guard let s = CGImageSourceCreateWithURL(u as CFURL, nil), let i = CGImageSourceCreateImageAtIndex(s, 0, nil), let c = CGContext(data: nil, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
    let w = Double(i.width), h = Double(i.height), d = ring * min(w, h), thick = d * 0.036
    c.draw(i, in: CGRect(x: 0, y: 0, width: w, height: h))
    for p in at ?? [] where p.count == 2 {
      let r = CGRect(x: p[0] * w - d / 2, y: (1 - p[1]) * h - d / 2, width: d, height: d)
      c.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)); c.setLineWidth(thick * 2.3); c.strokeEllipse(in: r)
      c.setStrokeColor(CGColor(srgbRed: 0.06, green: 0.52, blue: 1, alpha: 1)); c.setLineWidth(thick); c.strokeEllipse(in: r)
    }
    return c.makeImage().flatMap { written($0, .jpeg, 0.88) }
  }
  /// how wide a ring is, of the shorter side of the picture
  public static let ring = 0.2

  /// copies no row has any more are thrown away; one that was made a moment ago may not stand in a row yet
  static func sweep(_ rows: some Collection<SlateRow>, in folder: URL) {
    let kept = Set(rows.flatMap(\.things).flatMap(\.versions).map(\.sum) + rows.flatMap { $0.mine?.owed ?? [] }.compactMap(\.sum))
    for u in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] {
      let n = u.lastPathComponent, at = (try? u.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
      if n.contains("-"), !kept.contains(String(n.prefix { $0 != "-" })), at.map({ $0.timeIntervalSinceNow < -3600 }) == true { try? FileManager.default.removeItem(at: u) }
    }
  }
}

/// what an oracle, or the person, hands over: anything of which a picture can be made
public enum SlateGiven {
  /// PNG and JPEG as they are; HEIC, TIFF, GIF, WebP and the first page of a PDF as a PNG. For a command this happens in the oracle's own process
  public static func picture(_ u: URL) throws -> Data {
    let name = u.lastPathComponent
    guard let v = try? u.resolvingSymlinksInPath().resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]), v.isRegularFile == true, let size = v.fileSize else { throw SlateNo("there is no file \(u.path)") }
    guard size > 0, size <= SlatePictures.heaviest else { throw SlateNo(size == 0 ? "\(name) is empty" : "\(name) has more than 20 MB") }
    guard let d = try? Data(contentsOf: u) else { throw SlateNo("\(name) cannot be read") }
    if SlatePictures.isPNG(d) || SlatePictures.isJPEG(d) { return d }
    if d.starts(with: Array("%PDF".utf8)) {
      guard let p = CGDataProvider(data: d as CFData).flatMap({ CGPDFDocument($0) })?.page(at: 1) else { throw SlateNo("\(name) cannot be read") }
      let box = p.getBoxRect(.cropBox), turned = p.rotationAngle % 180 != 0, size = turned ? CGSize(width: box.height, height: box.width) : box.size, k = 2048 / max(1, max(size.width, size.height)), w = Int(size.width * k), h = Int(size.height * k)
      guard w > 0, h > 0, let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { throw SlateNo("\(name) cannot be read") }
      c.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: w, height: h))
      c.scaleBy(x: k, y: k); c.concatenate(p.getDrawingTransform(.cropBox, rect: CGRect(origin: .zero, size: size), rotate: 0, preserveAspectRatio: true)); c.drawPDFPage(p)
      guard let png = c.makeImage().flatMap({ SlatePictures.written($0, .png, 1) }) else { throw SlateNo("\(name) cannot be read") }
      return png
    }
    guard let s = CGImageSourceCreateWithData(d as CFData, nil), let kind = (CGImageSourceGetType(s) as String?).flatMap({ UTType($0) }), [.heic, .heif, .tiff, .gif, .webP, .bmp].contains(where: { kind.conforms(to: $0) }),
      let i = CGImageSourceCreateThumbnailAtIndex(s, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: SlatePictures.large, kCGImageSourceCreateThumbnailWithTransform: true] as CFDictionary), let png = SlatePictures.written(i, .png, 1) else {
      throw SlateNo("\(name) is no picture: a canvas takes PNG, JPEG, HEIC, TIFF, GIF, WebP and the first page of a PDF. Make a picture of it first")
    }
    return png
  }
}
