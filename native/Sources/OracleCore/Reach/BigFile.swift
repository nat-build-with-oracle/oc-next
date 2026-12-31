import CryptoKit
import Foundation

// A large file goes to the Mac in pieces (Nat, 31 Dec 2026, with four videos of 20 MB and more in the field: "need big"). A line that breaks loses one piece and not the whole: the Mac says how much it has,
// and it goes on from there, also after the app was put away for a while. Nobody holds more than a piece of it in memory.

/// what the Mac has of it. path: it is whole, and called so from now on
struct DoorPiece: Codable, Sendable { var at: Int; var path: String? }

extension SentFile {
  /// up to `most` it goes at once; a larger one in pieces of this size, up to `big`
  static let piece = 8 << 20, big = 2 << 30
  static func isKey(_ s: String) -> Bool { s.range(of: "^[0-9a-f]{32}$", options: .regularExpression) != nil }
  /// the same file is the same key, on whichever try
  static func key(_ file: URL, _ name: String, _ size: Int) -> String {
    let when = (try? FileManager.default.attributesOfItem(atPath: file.path))?[.modificationDate] as? Date
    return SHA256.hash(data: Data("\(name)|\(size)|\(when?.timeIntervalSince1970 ?? 0)".utf8)).prefix(16).map { String(format: "%02x", $0) }.joined()
  }
  static func size(_ file: URL) throws -> Int {
    guard let n = (try? FileManager.default.attributesOfItem(atPath: file.resolvingSymlinksInPath().path))?[.size] as? Int else { throw PurrError.unreadable }
    return n
  }
}

extension Reach {
  private func part(_ key: String) -> URL { sent.appending(path: ".part-\(key)") }
  private static func length(_ u: URL) -> Int { ((try? FileManager.default.attributesOfItem(atPath: u.path))?[.size] as? Int) ?? 0 }
  /// how much of it is here
  func had(_ key: String) -> Int { SentFile.isKey(key) ? Self.length(part(key)) : 0 }
  /// One piece more. It has to begin where the last one ended: else the device hears where that was, and goes on there
  func takes(_ d: Data, at: Int, of size: Int, key: String, name: String) throws -> DoorPiece {
    guard SentFile.isKey(key), size > 0, at >= 0, at + d.count <= size else { throw PurrError(status: 400, message: "not understood") }
    guard size <= SentFile.big else { throw PurrError.tooLarge }
    let u = part(key), f = FileManager.default
    // (what somebody began and never finished)
    if at == 0 { for x in (try? f.contentsOfDirectory(atPath: sent.path)) ?? [] where x.hasPrefix(".part-") { let p = sent.appending(path: x); if let t = (try? f.attributesOfItem(atPath: p.path))?[.modificationDate] as? Date, t.timeIntervalSinceNow < -86_400 { try? f.removeItem(at: p) } } }
    if !f.fileExists(atPath: u.path) {
      // (a disk that is full stops everybody who works on this Mac)
      if let free = try? sent.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]).volumeAvailableCapacityForImportantUsage, free < Int64(size) + 3_000_000_000 { throw PurrError(status: 507, message: PurrError.noRoom) }
      guard f.createFile(atPath: u.path, contents: nil, attributes: [.posixPermissions: 0o600]) else { throw PurrError.unreadable }
    }
    let h = try FileHandle(forWritingTo: u)
    defer { try? h.close() }
    let has = Int(try h.seekToEnd())
    guard has == at else { return DoorPiece(at: has <= size ? has : 0) }
    try h.write(contentsOf: d)
    guard at + d.count == size else { return DoorPiece(at: at + d.count) }
    return DoorPiece(at: size, path: try whole(u, name))
  }
  /// it has all of it: from now on it is a file like any other that was sent
  private func whole(_ u: URL, _ name: String) throws -> String {
    // (a picture that large is made smaller, as every picture is)
    if SentFile.isPicture(name), Self.length(u) < 300_000_000 { defer { try? FileManager.default.removeItem(at: u) }; return try keep(try Data(contentsOf: u, options: .mappedIfSafe), name, isLarge: true) }
    let mine = SentFile.name(name)
    try FileManager.default.moveItem(at: u, to: sent.appending(path: mine))
    return mine
  }
  /// a large one that lies on this Mac already. (On its disk a copy takes no room and no time)
  func copies(_ file: URL, _ name: String, _ size: Int) throws -> String {
    guard size <= SentFile.big else { throw PurrError.tooLarge }
    let to = sent.appending(path: ".part-\(SentFile.key(file, name + UUID().uuidString, size))")
    try FileManager.default.copyItem(at: file.resolvingSymlinksInPath(), to: to)
    try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: to.path)
    return try whole(to, name)
  }
}

extension Reach {
  public func upload(_ file: URL, name: String, for chat: String?, tells: @escaping @Sendable (Double) -> Void) async throws -> WireUpload {
    let w = try await upload(file, name: name, mediaType: Transcript.mediaType(name))
    if let chat { carries(w.path, for: chat) }
    return w
  }
}

extension FarReach {
  /// in pieces. tells: how much of it is there, 0 to 1
  func pieces(_ file: URL, _ name: String, _ size: Int, for chat: String?, _ tells: @Sendable (Double) -> Void) async throws -> String {
    guard size <= SentFile.big else { throw PurrError.tooLarge }
    guard let h = try? FileHandle(forReadingFrom: file.resolvingSymlinksInPath()) else { throw PurrError.unreadable }
    defer { try? h.close() }
    let key = SentFile.key(file, name, size), where_ = "/one/piece?key=\(key)"
    var at = try await has(where_), misses = 0
    while true {
      try Task.checkCancellation()
      tells(Double(at) / Double(size))
      try h.seek(toOffset: UInt64(at))
      let d = try h.read(upToCount: min(SentFile.piece, size - at)) ?? Data()
      do {
        let r: DoorPiece = try await line.send(d, to: "\(where_)&at=\(at)&of=\(size)&name=\(line.esc(name))\(chat.map { "&id=\(line.esc($0))" } ?? "")", wait: 150)
        (at, misses) = (min(size, max(0, r.at)), 0)
        if let p = r.path { tells(1); return p }
      } catch let e as PurrError where misses < 9 && (e.status == 0 || e.status == 408 || e.status >= 500) && e.status != 507 {
        // (the line is away for a moment, or the Mac's app is)
        misses += 1
        try await Task.sleep(for: .seconds(min(20, Double(1 << misses) / 2)))
        if let now = try? await has(where_) { at = now }
      }
    }
  }
  private func has(_ at: String) async throws -> Int {
    do { return (try await line.get(at, wait: 20) as DoorPiece).at } catch let e as PurrError where e.status == 404 && e.message == "not here" { throw PurrError(status: 0, message: PurrError.oldMac) }
  }
}
final class Names: @unchecked Sendable {
  private let lock = NSLock()
  private var all: Set<String> = []
  func insert(_ s: String) { lock.withLock { _ = all.insert(s) } }
  func has(_ s: String) -> Bool { lock.withLock { all.contains(s) } }
}
extension PurrError { public static let noRoom = "the disk of that Mac is nearly full" }
