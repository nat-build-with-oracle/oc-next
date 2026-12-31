import CryptoKit
import Foundation

// The yes from an iPad or an iPhone. The seal of the door says that a device is one of the person's; it does not say that the person holds it. So the device has a key in its own chip that signs only
// after a finger or a face (YesKey.swift), and the Mac knows the other half of it, since the person pressed Allow there, once. One signature is for one app, one version, what was ticked, and one word
// of the Mac's that is used up by it.

/// a device that may say yes. key: the open half (P-256, DER). It lies in the Mac's Keychain, in the item that seals every yes
public struct FarHand: Codable, Equatable, Identifiable, Sendable {
  public var id: String, key: Data, name: String, at: Int, last: Int?
  public init?(key: Data, name: String, at: Int) {
    guard key.count < 200, (try? P256.Signing.PublicKey(derRepresentation: key)) != nil else { return nil }
    (id, self.key, self.name, self.at) = (Self.id(key), key, name, at)
  }
  public static func id(_ key: Data) -> String { SHA256.hash(data: key).prefix(8).map { String(format: "%02x", $0) }.joined() }
  public func signed(_ d: Data, _ sign: Data) -> Bool {
    guard let k = try? P256.Signing.PublicKey(derRepresentation: key), let s = try? P256.Signing.ECDSASignature(derRepresentation: sign) else { return false }
    return k.isValidSignature(s, for: d)
  }
}
public enum FarYes {
  /// what is signed, the same letters on both sides
  public static func said(_ word: String, _ id: String, _ hash: String, _ granted: [Want]) -> Data { Data((["oc-next yes 1", word, id, hash] + granted.map(\.rawValue).sorted()).joined(separator: "\n").utf8) }
  /// Six figures that stand on both screens. The Mac chooses its word after it has got the key: nobody can look for a key that gives the same ones
  public static func code(_ word: String, _ key: Data) -> String {
    let n = SHA256.hash(data: Data(word.utf8) + key).prefix(4).reduce(UInt32(0)) { $0 << 8 | UInt32($1) } % 1_000_000, s = String(format: "%06d", n)
    return s.prefix(3) + " " + s.suffix(3)
  }
}
/// what became of the wish to be a device that may
public struct FarBound: Codable, Sendable {
  public enum State: String, Codable, Sendable { case asks, yes, no }
  public var state: State, word: String?
  public init(_ s: State, word: String? = nil) { (state, self.word) = (s, word) }
}
/// what the person reads before the yes: everything in it is the Mac's word, and `hash` is what the yes is for
public struct PluginOffer: Codable, Sendable {
  public struct Asked: Codable, Identifiable, Sendable {
    public var want: Want, words: String, reason: String, isOn: Bool
    public var id: String { want.rawValue }
    public init(_ w: Want, words: String, reason: String, isOn: Bool) { (want, self.words, self.reason, self.isOn) = (w, words, reason, isOn) }
  }
  public struct Tool: Codable, Sendable { public var name: String, about: String; public init(name: String, about: String) { (self.name, self.about) = (name, about) } }
  public var id: String, hash: String, number: Int?, word: String, asks: [Asked], tools: [Tool]
  public init(id: String, hash: String, number: Int?, word: String, asks: [Asked], tools: [Tool]) { (self.id, self.hash, self.number, self.word, self.asks, self.tools) = (id, hash, number, word, asks, tools) }
}
/// a no of the Mac's that the device has words of its own for
public enum FarNo: String, Sendable { case stranger = "this device may not say yes yet", mac = "it brings a program for the Mac: only the Mac says yes to it", late = "too late: ask again", changed = "another version has come since", nothing = "nothing of it waits", refused = "the person said no on the Mac", busy = "another device is asking" }
