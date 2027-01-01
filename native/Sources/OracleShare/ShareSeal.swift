import CryptoKit
import Foundation

// How two people who share a link know each other over a server that belongs to neither. No cryptography of our own: HPKE (RFC 9180), HKDF and ChaChaPoly out of CryptoKit.
// This module knows no chat, no session, no file and no computer: Package.swift gives it no other module it could ask.

public enum ShareNo: Error, Equatable { case link, sealed, seen, large, word, over }

/// Who asks whom to which chat, as the one who shares has written it: for the eyes, before anything is connected. Nobody vouches for it until the friend is in, and hears it again under the seal
public struct ShareCard: Codable, Equatable, Sendable {
  public var host: String, chat: String, you: String
  /// until when the link is good, in seconds
  public var until: Double?
  /// where the two meet, when whoever shares runs a server of their own. nil: the usual one
  public var site: String?
  private enum CodingKeys: String, CodingKey { case host = "h", chat = "c", you = "y", until = "u", site = "s" }
  public init(host: String, chat: String, you: String, until: Double? = nil, site: String? = nil) { (self.host, self.chat, self.you, self.until, self.site) = (host, chat, you, until, site) }
}

/// What the link holds: the open half of a key that was made for this share alone, and that is told to nobody but the friend. Who has it can knock, and only the Mac that made it can answer
public struct ShareLink: Equatable, Sendable {
  public let key: Data, card: ShareCard?
  init(_ k: Curve25519.KeyAgreement.PublicKey, card: ShareCard? = nil) { (key, self.card) = (k.rawRepresentation, card) }
  /// Out of whatever was opened or pasted: the address of the page, the app's own address, or the key alone. v1.KEY, or v1.KEY.CARD
  public init?(_ said: String) {
    guard let m = said.firstMatch(of: /(?:^|[#\s])v1\.([A-Za-z0-9_\-]{43})(?:\.([A-Za-z0-9_\-]{4,2000}))?(?![A-Za-z0-9_\-])/), let d = Self.data(String(m.1)), d.count == 32 else { return nil }
    key = d
    // (whoever made it up may have written anything: short, nothing that turns a line round, and a site that is one or none at all)
    card = m.2.flatMap { Self.data(String($0)) }.flatMap { try? JSONDecoder().decode(ShareCard.self, from: $0) }.map { c in ShareCard(host: ShareWords.short(c.host), chat: ShareWords.short(c.chat), you: ShareWords.short(c.you), until: c.until.flatMap { $0.isFinite ? $0 : nil }, site: c.site.flatMap(ShareLines.place)) }
  }
  private static func data(_ s: String) -> Data? { Data(base64Encoded: s.replacing("-", with: "+").replacing("_", with: "/") + String(repeating: "=", count: (4 - s.count % 4) % 4)) }
  private static func text(_ d: Data) -> String { d.base64EncodedString().replacing("+", with: "-").replacing("/", with: "_").replacing("=", with: "") }
  /// (in one order: by itself the encoder puts the same card down now this way and now that, and the link would change under the eyes of whoever copies it)
  private static let writes = { let e = JSONEncoder(); e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]; return e }()
  public var fragment: String { "v1." + Self.text(key) + (card.flatMap { try? Self.writes.encode($0) }.map { "." + Self.text($0) } ?? "") }
  /// The server of this link: its page, and the two rooms. Both sides go by the link, so a friend has nothing to set
  public var site: String { card?.site ?? ShareLines.home }
  /// as it is sent to the friend
  @MainActor public var address: String { "\(site)/join/#\(fragment)" }
  /// what the server knows it by. Nobody finds the key from it
  public var room: String { Self.hex(HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: key), info: Data("oc-next share 1 room".utf8), outputByteCount: 16)) }
  var info: Data { Data("oc-next share 1 \(room)".utf8) }
  static func hex(_ k: SymmetricKey) -> String { k.withUnsafeBytes { $0.map { String(format: "%02x", $0) }.joined() } }
}

/// One direction of one way. The number of a piece is counted and never sent: one that is missing, comes twice, too early or from another way opens nothing
struct ShareSeal {
  private let key: SymmetricKey, tag: Data
  private var n: UInt64 = 0
  init(_ k: SymmetricKey, _ said: String) { (key, tag) = (k, Data(said.utf8)) }
  private var nonce: ChaChaPoly.Nonce { try! ChaChaPoly.Nonce(data: Data(repeating: 0, count: 4) + withUnsafeBytes(of: n.bigEndian) { Data($0) }) }
  mutating func seal(_ d: Data) throws -> Data { let b = try ChaChaPoly.seal(d, using: key, nonce: nonce, authenticating: tag); n += 1; return Data(b.ciphertext) + b.tag }
  mutating func open(_ d: Data) throws -> Data {
    guard d.count >= 16, let b = try? ChaChaPoly.SealedBox(nonce: nonce, ciphertext: d.dropLast(16), tag: d.suffix(16)), let out = try? ChaChaPoly.open(b, using: key, authenticating: tag) else { throw ShareNo.sealed }
    n += 1; return Data(out)
  }
}

/// The keys of one visit. Something fresh from both sides is in them: a knock that is played again opens nothing, and no key is ever used for two different pieces
struct ShareKeys {
  private let root: SymmetricKey, salt: Data
  init(_ root: SymmetricKey, salt: Data) { (self.root, self.salt) = (root, salt) }
  func key(_ what: String) -> SymmetricKey { HKDF<SHA256>.deriveKey(inputKeyMaterial: root, salt: salt, info: Data("oc-next share 1 \(what)".utf8), outputByteCount: 32) }
  /// way: "meet", "relay", or "direct 1", "direct 2" and so on: another try for a direct line has other keys, because it begins to count anew
  func seal(_ who: String, _ way: String) -> ShareSeal { ShareSeal(key("\(who) \(way)"), "\(who) \(way)") }
}

enum ShareCode {
  /// Six figures on both screens. The friend has promised its word before it hears the Mac's salt, and shows it after: whoever stands between the two has to fix their part before they know the other
  static func of(_ enc: Data, _ link: Data, salt: Data, word: Data) -> String {
    let n = SHA256.hash(data: Data("oc-next share 1 code".utf8) + enc + link + salt + word).prefix(8).reduce(UInt64(0)) { $0 << 8 | UInt64($1) } % 1_000_000
    return String(format: "%06d", Int(n))
  }
  /// as somebody types it: with spaces, with a dash, with Thai figures
  static func plain(_ s: String) -> String { String(s.unicodeScalars.compactMap { u in (0x30...0x39).contains(u.value) ? Character(u) : (0xE50...0xE59).contains(u.value) ? Character(Unicode.Scalar(u.value - 0xE50 + 0x30)!) : nil }) }
  static func word() -> Data { SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) } }
}
