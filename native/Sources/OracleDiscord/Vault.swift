import Foundation
import Security

/// where the tokens lie. Nothing else in this app ever holds one for longer than it takes to pass it on
protocol Vault: Sendable { func token(_ bot: String) -> String?; func keep(_ token: String, for bot: String) throws }

struct Keychain: Vault {
  private static let service = "com.buildwithoracle.ocnext.discord.token"
  /// nil: the person's own. Another one is for a check (`OracleDiscord vault`)
  nonisolated(unsafe) var place: SecKeychain?
  private func item(_ bot: String) -> [CFString: Any] {
    var q: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: Self.service, kSecAttrAccount: bot]
    if let place { q[kSecMatchSearchList] = [place] as CFArray }
    return q
  }
  func forget(_ bot: String) throws {
    let s = SecItemDelete(item(bot) as CFDictionary)
    if s != errSecSuccess, s != errSecItemNotFound { throw Buffer.Trouble(words: "the Keychain says \(s)") }
  }
  func token(_ bot: String) -> String? {
    var q = item(bot), out: CFTypeRef?
    q[kSecReturnData] = true
    return SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess ? (out as? Data).map { String(decoding: $0, as: UTF8.self) } : nil
  }
  /// Always a new item, and never a new value in an old one: an item keeps the list of who may read it, and another program may have made one of this name before
  func keep(_ token: String, for bot: String) throws {
    let old = self.token(bot)
    try forget(bot)
    var q = item(bot)
    (q[kSecValueData], q[kSecAttrLabel]) = (Data(token.utf8), "Oracle Discord: \(bot)")
    if let place { q[kSecMatchSearchList] = nil; q[kSecUseKeychain] = place }
    let a = SecItemAdd(q as CFDictionary, nil)
    guard a != errSecSuccess else { return }
    // (the one before comes back: nobody shall lose a token because a new one was not taken)
    if let old { q[kSecValueData] = Data(old.utf8); SecItemAdd(q as CFDictionary, nil) }
    throw Buffer.Trouble(words: "the Keychain says \(a)")
  }
}
/// for a check, with made-up tokens: "fern=token-fern,otter=token-otter" in the environment. Forgotten with the app
final class Pocket: Vault, @unchecked Sendable {
  private let lock = NSLock()
  private var all: [String: String]
  init(_ words: String) { all = Dictionary(words.split(separator: ",").compactMap { let p = $0.split(separator: "=").map(String.init); return p.count == 2 ? (p[0], p[1]) : nil }, uniquingKeysWith: { $1 }) }
  func token(_ bot: String) -> String? { lock.withLock { all[bot] } }
  func keep(_ token: String, for bot: String) throws { lock.withLock { all[bot] = token } }
}

/// The gateway reads a token out of a file. This is one that holds nothing: what is put in at one end comes out at the other, and never lies on the disk
enum NamedPipe {
  static func make(_ path: String) -> Bool { unlink(path); return mkfifo(path, 0o600) == 0 }
  /// waits until somebody reads, and not for ever. The pipe is gone afterwards. (Each start of the gateway has pipes of its own: one that nobody read would else give its old token to the next)
  static func pass(_ token: String, by path: String, within seconds: Double = 60) {
    Thread.detachNewThread {
      let end = Date.now.addingTimeInterval(seconds)
      defer { unlink(path) }
      while Date.now < end {
        let f = open(path, O_WRONLY | O_NONBLOCK)
        if f >= 0 { signal(SIGPIPE, SIG_IGN); _ = Array((token + "\n").utf8).withUnsafeBytes { write(f, $0.baseAddress, $0.count) }; close(f); return }
        guard errno == ENXIO else { return }
        usleep(20_000)
      }
    }
  }
}

/// `OracleDiscord vault`: the way through a real keychain and the pipe, with a made-up token. The keychain is a file of its own that nobody else uses, and is taken away again: the person's is not touched
enum VaultCheck {
  static func run() -> Int32 {
    var failed: Int32 = 0
    func check(_ what: String, _ ok: Bool, _ more: Any = "") { print("\(ok ? "ok   " : "FAIL ") \(what)\(ok ? "" : "   \(more)")"); if !ok { failed += 1 } }
    let path = NSTemporaryDirectory() + "oc-dc-vault-\(getpid())", word = UUID().uuidString, other = "made-up.\(UUID().uuidString)", made = "made-up.\(UUID().uuidString)"
    var own: SecKeychain?
    let s = SecKeychainCreate(path + ".keychain", UInt32(word.utf8.count), word, false, nil, &own)
    guard s == errSecSuccess, let own else { print("FAIL  no keychain of its own: \(s)\n1 failed"); return 1 }
    defer { SecKeychainDelete(own) }
    var k = Keychain()
    k.place = own
    do {
      check("nothing is there at first", k.token("fern") == nil)
      try k.keep(other, for: "fern"); try k.keep(made, for: "fern")
      check("the last one counts, and another bot does not see it", k.token("fern") == made && k.token("otter") == nil)
      check("a pipe that only this account can open", NamedPipe.make(path) && ((try? FileManager.default.attributesOfItem(atPath: path))?[.posixPermissions] as? Int) == 0o600)
      NamedPipe.pass(k.token("fern") ?? "", by: path)
      check("the token comes out at the other end", (try? FileHandle(forReadingAtPath: path)?.readToEnd()).flatMap { $0 } == Data((made + "\n").utf8))
      usleep(200_000)
      check("and the pipe is gone", !FileManager.default.fileExists(atPath: path))
      try k.forget("fern")
      check("taken away again", k.token("fern") == nil)
    } catch { check("the keychain takes it", false, error) }
    print("\(failed) failed")
    return failed
  }
}
