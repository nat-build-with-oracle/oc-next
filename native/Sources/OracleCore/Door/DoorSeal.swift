import CryptoKit
import Foundation

/// How a device and the Mac know each other without ever saying the key.
///
/// The Mac has a new word for every start of its app. A device asks for it and gets it with a proof that only somebody who has the key can make;
/// every request after that carries a seal over what it asks for. While Oracle One is closed another account of that Mac may listen on its
/// port, and Tailscale would hand it whatever the device sends: it learns nothing there that opens anything later.
enum DoorSeal {
  static func proof(_ key: String, word: String, nonce: String) -> String { mac(key, ["door", word, nonce]) }
  /// path: as it stands in the request, with its question mark. body: the sum of what is sent along
  static func seal(_ key: String, word: String, method: String, path: String, body: String) -> String { mac(key, ["ask", word, method, path, body]) }
  static func sum(_ d: Data) -> String { SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined() }
  private static func mac(_ key: String, _ said: [String]) -> String { HMAC<SHA256>.authenticationCode(for: Data(said.joined(separator: "\n").utf8), using: SymmetricKey(data: Data(key.utf8))).map { String(format: "%02x", $0) }.joined() }
  /// takes as long for a near miss as for a far one
  static func same(_ a: String, _ b: String) -> Bool { SHA256.hash(data: Data(a.utf8)) == SHA256.hash(data: Data(b.utf8)) }
}
/// GET /one/door?n=NONCE, the one thing that may be asked without a seal
struct DoorWord: Codable, Sendable { var word: String; var proof: String }

/// the device's side: seals what goes out
final class DoorSealer: @unchecked Sendable {
  private let key: String
  private let lock = NSLock()
  private var word: String?
  private var asking: Task<String, Error>?
  init(_ key: String) { self.key = key }
  /// the Mac's app was started anew, or somebody else may stand there by now: it has to prove itself again
  func forget() { lock.withLock { word = nil; asking = nil } }
  /// ask: gets the Mac's word for a nonce
  func seal(_ r: URLRequest, _ ask: @escaping @Sendable (String) async throws -> DoorWord) async throws -> URLRequest {
    let word = try await now(ask)
    var r = r
    let sum = DoorSeal.sum(r.httpBody ?? Data()), path = r.url.map { $0.path(percentEncoded: true) + ($0.query(percentEncoded: true).map { "?" + $0 } ?? "") } ?? ""
    r.setValue(sum, forHTTPHeaderField: "X-Door-Body")
    r.setValue("Door \(word) \(DoorSeal.seal(key, word: word, method: r.httpMethod ?? "GET", path: path, body: sum))", forHTTPHeaderField: "Authorization")
    return r
  }
  private func now(_ ask: @escaping @Sendable (String) async throws -> DoorWord) async throws -> String {
    let task = lock.withLock { () -> Task<String, Error>? in
      if word != nil { return nil }
      if let asking { return asking }
      let t = Task { [key] in
        let nonce = UUID().uuidString, w = try await ask(nonce)
        guard DoorSeal.same(w.proof, DoorSeal.proof(key, word: w.word, nonce: nonce)) else { throw PurrError(status: 401, message: PurrError.unpaired) }
        return w.word
      }
      asking = t
      return t
    }
    guard let task else { return lock.withLock { word } ?? "" }
    do {
      let w = try await task.value
      lock.withLock { if asking == task { (word, asking) = (w, nil) } }
      return w
    } catch { lock.withLock { if asking == task { asking = nil } }; throw error }
  }
}
