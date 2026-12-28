import Foundation
import ImageIO
import UniformTypeIdentifiers

/// A file on its way to an oracle. It has one name everywhere, "20261228051011-k3f9a-photo.jpg": when it was sent, five letters that tell it from
/// every other, and what it was called. The Mac keeps it, and it goes to the computer of an oracle with the first message that has it
enum SentFile {
  static let most = 20 << 20
  static func isName(_ s: String) -> Bool { s.range(of: "^[0-9]{14}-[a-z0-9]{5}-[A-Za-z0-9._-]{1,80}$", options: .regularExpression) != nil && !s.contains("..") }
  /// "disk:<chat>|/tmp/chart.png" or "disk:<chat>|~/chart.png": in which chat, and the path there. nil: it is none
  static func onDisk(_ s: String) -> (chat: String, file: String)? {
    guard s.hasPrefix("disk:"), let i = s.firstIndex(of: "|") else { return nil }
    let f = String(s[s.index(after: i)...])
    return (f.hasPrefix("/") || f.hasPrefix("~/")) && isPicture(f) && !f.contains("\0") ? (String(s[s.index(s.startIndex, offsetBy: 5)..<i]), f) : nil
  }
  static func isPicture(_ name: String) -> Bool { ["png", "jpg", "jpeg", "gif", "webp"].contains((name as NSString).pathExtension.lowercased()) }
  static func name(_ was: String) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyyMMddHHmmss"
    // plain letters only: it stands in scripts, and in a terminal of any computer
    let plain = (was.applyingTransform(StringTransform("Any-Latin; Latin-ASCII"), reverse: false) ?? was).unicodeScalars.map { $0.isASCII && (CharacterSet.alphanumerics.contains($0) || "._-".unicodeScalars.contains($0)) ? String($0) : "-" }.joined()
    let ends = CharacterSet(charactersIn: "-."), end = String((plain as NSString).pathExtension.prefix(8)), body = (plain as NSString).deletingPathExtension.replacingOccurrences(of: "[-.]{2,}", with: "-", options: .regularExpression).trimmingCharacters(in: ends).prefix(50).trimmingCharacters(in: ends)
    let five = String((0..<5).map { _ in "abcdefghijkmnpqrstuvwxyz23456789".randomElement()! })
    return "\(f.string(from: .now))-\(five)-\(body.isEmpty ? "file" : body)\(end.isEmpty ? "" : "." + end)"
  }
  /// What Claude Code takes, and quickly: a picture no longer than 2048 points, of a kind that a model reads. Everything else stays as it is.
  /// (Where a photo was taken stays with the person: a picture that is made anew does not say so. Nor which way up it was held: it stands)
  static func ready(_ d: Data, _ name: String) -> (Data, String) {
    guard let s = CGImageSourceCreateWithData(d as CFData, nil), CGImageSourceGetCount(s) > 0, let kind = (CGImageSourceGetType(s) as String?).flatMap({ UTType($0) }), kind.conforms(to: .image),
      let p = CGImageSourceCopyPropertiesAtIndex(s, 0, nil) as? [CFString: Any], let w = p[kCGImagePropertyPixelWidth] as? Int, let h = p[kCGImagePropertyPixelHeight] as? Int else {
      // called a picture, and none (a page that was saved as one): Claude Code would wait for it in vain
      return (d, isPicture(name) ? name + ".data" : name)
    }
    // several pages: a file, and no picture
    if kind.conforms(to: .tiff), CGImageSourceGetCount(s) > 1 { return (d, name) }
    let stands = (p[kCGImagePropertyOrientation] as? Int ?? 1) == 1, stem = (name as NSString).deletingPathExtension, isPlain = [.png, .gif, .webP].contains { kind.conforms(to: $0) }, isPhoto = kind.conforms(to: .jpeg)
    if isPlain || isPhoto, max(w, h) <= 2048, d.count < 4_000_000, stands, p[kCGImagePropertyGPSDictionary] == nil { return (d, SentFile.isPicture(name) ? name : "\(stem).\(kind.preferredFilenameExtension ?? "png")") }
    // (letters in a JPEG get ragged: a screenshot stays a PNG, unless that is too heavy)
    let make: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: min(2048, max(w, h)), kCGImageSourceCreateThumbnailWithTransform: true]
    guard let small = CGImageSourceCreateThumbnailAtIndex(s, 0, make as CFDictionary) else { return (d, name) }
    func write(_ t: UTType) -> Data? {
      let out = NSMutableData()
      guard let to = CGImageDestinationCreateWithData(out, t.identifier as CFString, 1, nil) else { return nil }
      CGImageDestinationAddImage(to, small, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
      return CGImageDestinationFinalize(to) ? out as Data : nil
    }
    if kind.conforms(to: .png), let png = write(.png), png.count < 4_000_000 { return (png, stem + ".png") }
    return write(.jpeg).map { ($0, stem + ".jpg") } ?? (d, name)
  }
  /// How it is told to Claude Code: a picture's path on a line of its own is taken as the picture itself, so that the oracle sees it at once and
  /// asks nobody. Any other file is named, and the oracle opens it
  static func words(_ text: String, _ paths: [String], pictures: Bool) -> String {
    let shown = paths.filter { pictures && isPicture($0) }, rest = paths.filter { !shown.contains($0) }
    return [text, rest.isEmpty ? "" : "(attached: \(rest.joined(separator: ", ")))", shown.joined(separator: "\n")].filter { !$0.isEmpty }.joined(separator: "\n\n")
  }
}
