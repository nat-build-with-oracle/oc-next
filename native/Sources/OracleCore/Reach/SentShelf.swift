import Foundation
import ImageIO
import UniformTypeIdentifiers

// The pictures, films and files that were sent, to look at once more and to send again, and to see what takes the room. The Mac keeps a copy of each (Reach.keep). They are the person's: none is
// deleted by itself. What is older than the last so many (how many, the person says) is offered to be cleared away, by name, number and size, and only what was shown goes. A device asks the Mac for them.

public struct SentPicture: Codable, Equatable, Identifiable, Sendable {
  /// what `upload` called it: a message takes it along under this name
  public var name: String
  /// when it was sent last, in seconds since 1970
  public var at: Double
  public var bytes: Int
  /// it is not cleared away, however many there are: it is of the last day, or a message that was not sent yet needs it, or a canvas
  public var stays: Bool
  public var id: String { name }
  /// as it was called before it came here
  public var title: String { Transcript.staged(name) }
  /// A film or another file is known by its name and size alone: it may be 2 GB, and is not read for the page
  public var isPicture: Bool { SentFile.isPicture(name) }
  public var isFilm: Bool { Transcript.mediaType(name).hasPrefix("video/") || ["mov", "mp4", "m4v", "webm", "mkv", "avi"].contains((name as NSString).pathExtension.lowercased()) }
  /// small: for a page with many of them
  public func file(small: Bool) -> Attachment { Attachment(id: name, name: title, path: "sent:" + (small ? "small/" : "") + name, mediaType: Transcript.mediaType(name)) }
}
public struct SentShelf: Codable, Equatable, Sendable {
  /// the newest first
  public var all: [SentPicture] = []
  /// all that are older than the last so many are offered to be cleared away. 0: none is
  public var most = Self.usual
  public static let usual = 200, choices = [100, 200, 500, 0]
  public init() {}
  /// those that may go
  public var old: [SentPicture] { most <= 0 ? [] : all.dropFirst(most).filter { !$0.stays } }
}

extension SentFile {
  /// when it got the name that `name` gave it
  static func came(_ name: String) -> Date? {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyyMMddHHmmss"
    return f.date(from: String(name.prefix(14))).flatMap { $0 <= .now ? $0 : nil }
  }
}

/// The folder with everything that was sent. Only what has a name as `SentFile.name` gives it is shown or cleared away, nothing else that lies there: no pieces on their way (.part-…), either
struct SentRoom: Sendable {
  let folder: URL
  /// where the apps write down what waits to be sent. nil: nobody can say what still waits, so nothing is cleared away
  let notes: URL?
  private static let lock = NSLock()
  private var setting: URL { folder.appending(path: ".keep") }

  func shelf(now: Date = .now) -> SentShelf {
    var s = SentShelf()
    if let n = (try? String(contentsOf: setting, encoding: .utf8)).flatMap({ Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) }), n >= 0 { s.most = n }
    let what: Set<URLResourceKey> = [.contentModificationDateKey, .fileSizeKey, .isRegularFileKey], waiting = waits()
    s.all = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(what))) ?? []).compactMap { u in
      let name = u.lastPathComponent
      guard SentFile.isName(name), let v = try? u.resourceValues(forKeys: what), v.isRegularFile == true, let changed = v.contentModificationDate else { return nil }
      // (a large file that was copied on this Mac has the date of the original: one filmed last year is not old here. When it came stands in its name)
      let at = max(changed, SentFile.came(name) ?? changed)
      return SentPicture(name: name, at: at.timeIntervalSince1970, bytes: v.fileSize ?? 0, stays: at.timeIntervalSince(now) > -86_400 || waiting.map { $0.contains(name) } != false)
    }.sorted { ($0.at, $0.name) > ($1.at, $1.name) }
    return s
  }
  /// All that is written down of drafts, of words in line and in the box, of canvases and missions, as it stands on the disk. nil: something of it cannot be read
  private func waits() -> String? {
    let m = FileManager.default
    guard let notes, let top = try? m.contentsOfDirectory(atPath: notes.path) else { return nil }
    var words = ""
    func reads(_ u: URL) -> Bool {
      // (a link on a canvas leads to the picture itself)
      if let to = try? m.destinationOfSymbolicLink(atPath: u.path) { words += to + "\n" }
      guard ["json", "txt"].contains(u.pathExtension) else { return true }
      guard let d = try? Data(contentsOf: u) else { return !m.fileExists(atPath: u.path) }
      words += String(decoding: d, as: UTF8.self) + "\n"
      return true
    }
    for f in top where f.hasSuffix(".json") { guard reads(notes.appending(path: f)) else { return nil } }
    for d in ["canvas", "missions"] where top.contains(d) {
      var isWhole = true
      guard let all = m.enumerator(at: notes.appending(path: d), includingPropertiesForKeys: nil, errorHandler: { _, _ in isWhole = false; return false }) else { return nil }
      for case let u as URL in all { guard reads(u) else { return nil } }
      guard isWhole else { return nil }
    }
    return words
  }
  /// Away with those that the person was shown and said yes to: only by their names, and only those that may still go now
  func clears(_ names: [String]) -> SentShelf {
    Self.lock.withLock {
      var s = shelf()
      let asked = Set(names), gone = Set(s.old.filter { asked.contains($0.name) && (try? FileManager.default.removeItem(at: folder.appending(path: $0.name))) != nil }.map(\.name))
      s.all.removeAll { gone.contains($0.name) }
      return s
    }
  }
  func keeps(_ most: Int) throws -> SentShelf {
    guard most == 0 || (20...10_000).contains(most) else { throw PurrError(status: 400, message: "not understood") }
    try Data("\(most)\n".utf8).write(to: setting, options: .atomic)
    return shelf()
  }
  /// it goes along with a message now: it counts as new, also when it was sent before
  func used(_ name: String) { try? FileManager.default.setAttributes([.modificationDate: Date.now], ofItemAtPath: folder.appending(path: name).path) }

  /// "sent:NAME", or "sent:small/NAME" for a page with many
  static func asked(_ path: String) -> (name: String, small: Bool)? {
    guard path.hasPrefix("sent:") else { return nil }
    let small = path.hasPrefix("sent:small/"), name = String(path.dropFirst(small ? 11 : 5))
    return SentFile.isName(name) && SentFile.isPicture(name) ? (name, small) : nil
  }
  func picture(_ name: String, small: Bool) throws -> Data {
    let u = folder.appending(path: name)
    guard let d = try? Data(contentsOf: u) else { throw PurrError(status: 404, message: "no picture") }
    guard small, let s = CGImageSourceCreateWithData(d as CFData, nil),
      let cg = CGImageSourceCreateThumbnailAtIndex(s, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 480, kCGImageSourceCreateThumbnailWithTransform: true] as CFDictionary) else { return d }
    let out = NSMutableData()
    guard let to = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else { return d }
    CGImageDestinationAddImage(to, cg, [kCGImageDestinationLossyCompressionQuality: 0.75] as CFDictionary)
    return CGImageDestinationFinalize(to) ? out as Data : d
  }
}
