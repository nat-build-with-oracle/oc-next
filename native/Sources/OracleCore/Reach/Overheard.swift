import CryptoKit
import Foundation

// Oracle One and Oracle Desk of one account look at the same computers. With both open each computer was asked twice and started two login shells every few seconds (issue #132). So Oracle One lays
// down what a computer answered, word for word, and Oracle Desk reads that in place of a look of its own. Only the look that comes round by itself: after something was done, and at this account, it
// looks itself. And it does so at once when there is nothing it can trust: One has ended, stands still, got no answer, or is another version whose look asks for something else.
// One writes only while somebody reads: each round of Oracle Desk leaves its time on a file, and without a fresh one nothing is written.

public final class Overheard: Sendable {
  public enum Part: Sendable { case tells, hears }
  /// what a computer said, and when it was asked and had answered
  struct Heard { var began: Date, ended: Date, said: Data }
  /// So old, counted from when it was asked, is no news any more. A look itself may take as long (Reach.look)
  static let oldest = 15.0
  /// a reader that has not come for so long has gone, or looks only once a minute, and then it may as well look itself
  static let gone = 12.0
  let part: Part
  private let folder: URL
  /// Two versions of the apps may run side by side. What they ask a computer has to be the same to the letter
  static let words = SHA256.hash(data: Data(Scripts.look.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()

  /// beside: the folder of the apps
  public init(_ part: Part, beside: URL) { (self.part, folder) = (part, beside.appending(path: "looks")) }

  private func file(_ a: Account) -> URL { folder.appending(path: SHA256.hash(data: Data(a.target.utf8)).prefix(12).map { String(format: "%02x", $0) }.joined()) }
  private var reader: URL { folder.appending(path: "reader") }
  /// whole or not at all, and from its first moment for this account only
  private func put(_ d: Data, _ to: URL) {
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    let new = folder.appending(path: ".\(UUID().uuidString)")
    guard FileManager.default.createFile(atPath: new.path, contents: d, attributes: [.posixPermissions: 0o600]) else { return }
    if rename(new.path, to.path) != 0 { unlink(new.path) }
  }

  // ── Oracle One ──
  func tells(_ a: Account, _ h: Heard) {
    guard part == .tells, !a.isHere, isRead else { return }
    put(Data("\(Self.words) \(getpid()) \(h.began.timeIntervalSince1970) \(h.ended.timeIntervalSince1970)\n".utf8) + h.said, file(a))
  }
  private var isRead: Bool {
    var s = stat()
    return stat(reader.path, &s) == 0 && abs(Date.now.timeIntervalSince1970 - Double(s.st_mtimespec.tv_sec)) < Self.gone
  }

  // ── Oracle Desk ──
  /// a round begins: what One hears from now on is wanted
  func wants() { if part == .hears, utimes(reader.path, nil) != 0 { put(Data(), reader) } }
  /// nil: look yourself
  func hears(_ a: Account) -> Heard? {
    guard part == .hears, !a.isHere, let d = try? Data(contentsOf: file(a)), let end = d.firstIndex(of: 10) else { return nil }
    let w = String(decoding: d[..<end], as: UTF8.self).split(separator: " ")
    guard w.count == 4, w[0] == Self.words, let one = pid_t(w[1]), let began = Double(w[2]), let ended = Double(w[3]) else { return nil }
    let now = Date.now.timeIntervalSince1970
    // (a clock that was put back makes the past look new)
    guard began <= ended, ended <= now + 0.1, now - began < Self.oldest, one > 0, kill(one, 0) == 0 else { return nil }
    return Heard(began: Date(timeIntervalSince1970: began), ended: Date(timeIntervalSince1970: ended), said: Data(d[(end + 1)...]))
  }
}
