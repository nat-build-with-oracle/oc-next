import Foundation
import Security

/// where the tokens lie. Nothing else in this app ever holds one for longer than it takes to pass it on
protocol Vault: Sendable { func token(_ bot: String) -> String?; func keep(_ token: String, for bot: String) throws }

struct Keychain: Vault {
  private static let service = "com.buildwithoracle.ocnext.discord.token"
  private func item(_ bot: String) -> [CFString: Any] { [kSecClass: kSecClassGenericPassword, kSecAttrService: Self.service, kSecAttrAccount: bot] }
  func token(_ bot: String) -> String? {
    var q = item(bot), out: CFTypeRef?
    q[kSecReturnData] = true
    return SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess ? (out as? Data).map { String(decoding: $0, as: UTF8.self) } : nil
  }
  func keep(_ token: String, for bot: String) throws {
    let d = Data(token.utf8), s = SecItemUpdate(item(bot) as CFDictionary, [kSecValueData: d] as CFDictionary)
    guard s == errSecItemNotFound else { if s != errSecSuccess { throw Buffer.Trouble(words: "the Keychain says \(s)") }; return }
    var q = item(bot)
    (q[kSecValueData], q[kSecAttrAccessible], q[kSecAttrLabel]) = (d, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, "Oracle Discord: \(bot)")
    let a = SecItemAdd(q as CFDictionary, nil)
    if a != errSecSuccess { throw Buffer.Trouble(words: "the Keychain says \(a)") }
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
  /// waits until somebody reads, and not for ever. The pipe is gone afterwards
  static func pass(_ token: String, by path: String, within seconds: Double = 15) {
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
