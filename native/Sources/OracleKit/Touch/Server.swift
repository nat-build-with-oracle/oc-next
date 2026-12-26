#if os(iOS)
import Foundation
import OracleCore
import Security

/// a purrbot this device may talk to: the address of the computer it runs on, and the key it gave this device
public struct Server: Equatable, Sendable {
  public var address: URL
  public var token: String?
  /// what the computer calls itself, "m5"
  public var machine: String?
  public init(address: URL, token: String? = nil, machine: String? = nil) { self.address = address; self.token = token; self.machine = machine }

  /// the name a person sees. An address made of numbers has no first word: "127" says nothing
  public var name: String {
    guard machine == nil, let host = address.host() else { return machine ?? address.absoluteString }
    return host.contains(where: \.isLetter) && !host.contains(":") ? String(host.split(separator: ".").first ?? "") : host
  }
  var folder: String { (address.host() ?? "purrbot") + "-\(address.port ?? 443)" }

  /// what somebody typed, pasted or scanned: "mac.tail1234.ts.net", with or without https and a port, or the link of
  /// `purrbot pair`, which carries the key ("https://…:4748/?pair=…")
  public static func read(_ said: String) -> Server? {
    var s = said.trimmingCharacters(in: .whitespacesAndNewlines)
    // a link inside a sentence
    if let r = s.range(of: #"https?://\S+"#, options: .regularExpression) { s = String(s[r]) }
    guard !s.isEmpty, !s.contains(where: \.isWhitespace) else { return nil }
    if !s.contains("://") { s = (isNear(s) ? "http://" : "https://") + s }
    guard var c = URLComponents(string: s), let host = c.host, !host.isEmpty, c.scheme == "http" || c.scheme == "https", host.contains(".") || host == "localhost" else { return nil }
    let token = c.queryItems?.first { $0.name == "pair" }?.value
    c.query = nil
    c.fragment = nil
    c.path = ""
    // purrbot's own ports: 4747 on the computer itself, 4748 behind Tailscale's https
    if c.port == nil { c.port = c.scheme == "http" ? 4747 : 4748 }
    return c.url.map { Server(address: $0, token: token?.isEmpty == false ? token : nil) }
  }
  /// this computer or one in the same room: no https there
  private static func isNear(_ s: String) -> Bool {
    let host = s.split(separator: "/").first.map { String($0.split(separator: ":").first ?? "") } ?? s
    return host == "localhost" || host.hasSuffix(".local") || host.range(of: #"^(127|10|192\.168|172\.(1[6-9]|2\d|3[01]))\."#, options: .regularExpression) != nil
  }

  // ── kept on this device: the address in the app's settings, the key in the keychain ──
  static var saved: Server? {
    let d = UserDefaults.standard
    return d.url(forKey: "server").map { Server(address: $0, token: Key.read(), machine: d.string(forKey: "machine")) }
  }
  func save() {
    UserDefaults.standard.set(address, forKey: "server")
    UserDefaults.standard.set(machine, forKey: "machine")
    Key.write(token)
  }
  static func forget() {
    UserDefaults.standard.removeObject(forKey: "server")
    UserDefaults.standard.removeObject(forKey: "machine")
    Key.write(nil)
  }
  private enum Key {
    private static let place: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: "purrbot", kSecAttrAccount: "pair"]
    static func read() -> String? {
      var out: CFTypeRef?
      let q = place.merging([kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) { $1 }
      return SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess ? (out as? Data).flatMap { String(data: $0, encoding: .utf8) } : nil
    }
    static func write(_ token: String?) {
      SecItemDelete(place as CFDictionary)
      guard let token else { return }
      // this device only: a backup on another phone is not paired
      SecItemAdd(place.merging([kSecValueData: Data(token.utf8), kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]) { $1 } as CFDictionary, nil)
    }
  }
}

/// the first screen's work: find purrbot at an address and see whether it takes this device
@MainActor @Observable public final class Connector {
  public enum Problem: Equatable { case notAnAddress, noAnswer, notPurrbot, notPaired }
  public var words = "" { didSet { if words != oldValue { problem = nil } } }
  public private(set) var isBusy = false
  public private(set) var problem: Problem?
  @ObservationIgnored private var asking: Task<Void, Never>?
  public init() {}
  /// purrbot there wants to be paired once more
  init(again s: Server?) { if let s { words = s.address.absoluteString; problem = .notPaired } }
  public var canTry: Bool { !isBusy && !words.trimmingCharacters(in: .whitespaces).isEmpty }
  /// said: what a camera read; nil = the text field
  public func connect(_ said: String? = nil) {
    if let said { words = said }
    guard !isBusy else { return }
    guard let s = Server.read(words) else { problem = .notAnAddress; return }
    isBusy = true
    problem = nil
    asking = Task {
      let answer = await Self.ask(s)
      isBusy = false
      switch answer {
      case .success(let ok): Boot.shared.connect(ok)
      case .failure(let p): problem = p.what
      }
    }
  }
  struct Failure: Error { let what: Problem }
  static func ask(_ s: Server) async -> Result<Server, Failure> {
    do {
      let i = try await HTTPPurr(base: s.address, token: s.token).info()
      var ok = s
      ok.machine = i.machine
      return .success(ok)
    } catch let e as PurrError {
      return .failure(Failure(what: e.status == 401 ? .notPaired : e.status == 0 ? .noAnswer : .notPurrbot))
    } catch is DecodingError { return .failure(Failure(what: .notPurrbot)) } catch { return .failure(Failure(what: .noAnswer)) }
  }
  public static func words(_ p: Problem) -> String {
    switch p {
    case .notAnAddress: L("อ่านเป็นที่อยู่ไม่ได้ ใช้ลิงก์จาก purrbot pair หรือชื่อเครื่องใน Tailscale", "That is not an address. Use the link from purrbot pair, or the computer's Tailscale name")
    case .noAnswer: L("ไม่มีใครตอบ ดูว่าคอมเปิดอยู่ และ Tailscale เปิดอยู่ทั้งสองเครื่อง", "Nobody answers. Check that the computer is on, and that Tailscale is on here and there")
    case .notPurrbot: L("มีคนตอบ แต่ไม่ใช่ purrbot", "Something answers there, but it is not purrbot")
    case .notPaired: L("คอมยังไม่รู้จักเครื่องนี้ สั่ง purrbot pair บนคอม แล้วสแกน QR", "The computer does not know this device yet. Run purrbot pair there and scan the code")
    }
  }
}
#endif
