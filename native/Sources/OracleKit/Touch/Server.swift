#if os(iOS)
import Foundation
import OracleCore
import Security
import UIKit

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
    // purrbot's own ports: 4747 on the computer itself, 4748 behind Tailscale's https. Oracle One has the same one on both sides
    if c.port == nil { c.port = c.scheme == "http" && usualPort == 4748 ? 4747 : usualPort }
    return c.url.map { Server(address: $0, token: token?.isEmpty == false ? token : nil) }
  }
  nonisolated(unsafe) static var usualPort = 4748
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
  /// The apps of ours on this device that ask the Mac's Oracle One have one login: whoever is paired leaves it in the keychain of their app group, and the next one (an oracle's own app, from its card) is in without a
  /// code. Never in a link: any app may say that it opens such an address. An app that was made without the group has none of this
  enum Shared {
    private struct Kept: Codable { var address: URL, token: String, machine: String? }
    private static let place: [CFString: Any]? = (Bundle.main.object(forInfoDictionaryKey: "OCGroup") as? String).flatMap {
      guard !$0.isEmpty, FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) != nil else { return nil }
      return [kSecClass: kSecClassGenericPassword, kSecAttrService: "oracle-one", kSecAttrAccount: "pair", kSecAttrAccessGroup: $0]
    }
    static func read() -> Server? {
      guard let place else { return nil }
      var out: CFTypeRef?
      guard SecItemCopyMatching(place.merging([kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) { $1 } as CFDictionary, &out) == errSecSuccess,
        let d = out as? Data, let k = try? JSONDecoder().decode(Kept.self, from: d) else { return nil }
      return Server(address: k.address, token: k.token, machine: k.machine)
    }
    static func write(_ s: Server) {
      guard let place, let token = s.token, let d = try? JSONEncoder().encode(Kept(address: s.address, token: token, machine: s.machine)) else { return }
      SecItemDelete(place as CFDictionary)
      SecItemAdd(place.merging([kSecValueData: d, kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]) { $1 } as CFDictionary, nil)
    }
    /// only when it is still this one: another app may have been paired anew since
    static func forget(_ s: Server) { if let place, let k = read(), k.isSame(s) { SecItemDelete(place as CFDictionary) } }
  }
  func isSame(_ o: Server) -> Bool { address == o.address && token == o.token }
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
  public enum Problem: Equatable { case invitation, notAnAddress, noAnswer, notPurrbot, notPaired, shut, noTailnet }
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
    // (first: an invitation to a chat reads like the address of a Mac, and nobody would answer there. Only Oracle Desk can show one)
    if Visits.reads(words) != nil { if Boot.shared.hasChats { problem = .invitation } else { Visits.shared.opens(words); words = "" }; return }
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
      var ok = s
      if Boot.shared.places {
        let h = try await FarReach.hello(s.address, token: s.token)
        ok.machine = h.machine.isEmpty ? nil : h.machine
        if Server.saved == nil, !Boot.shared.isStage { start(like: h) }
      } else { ok.machine = try await HTTPPurr(base: s.address, token: s.token).info().machine }
      return .success(ok)
    } catch let e as PurrError {
      return .failure(Failure(what: e.message == PurrError.shut ? .shut : e.message == PurrError.noTailnet ? .noTailnet : e.status == 401 ? .notPaired : e.status == 0 ? .noAnswer : .notPurrbot))
    } catch is DecodingError { return .failure(Failure(what: .notPurrbot)) } catch { return .failure(Failure(what: .noAnswer)) }
  }
  /// a device that is connected for the first time begins as the person has the app on the Mac: its language, and how the list stands
  static func start(like h: DoorHello, _ nav: Nav? = nil) {
    if let l = h.lang.flatMap(Lang.init(rawValue:)) { Prefs.shared.lang = l }
    if let t = h.tree { UserDefaults.standard.set(t, forKey: "tree"); nav?.asTree = t }
    if let j = h.jobs { UserDefaults.standard.set(j, forKey: "jobs"); nav?.showsJobs = j }
  }
  public static func words(_ p: Problem) -> String {
    let device = UIDevice.current.model
    if p == .invitation { return L("นี่คือคำเชิญเข้าแชทของเพื่อน เปิดใน Oracle Desk", "This is an invitation to a friend's chat. Open it in Oracle Desk") }
    if Boot.shared.places {
      switch p {
      case .invitation: return ""
      case .shut: return L("Oracle One ปิดอยู่บน Mac เปิดไว้แล้วลองใหม่", "Oracle One is not open on the Mac. Open it there and try again")
      case .noTailnet: return L("Tailscale ปิดอยู่บน \(device) นี้ เปิดแล้วลองใหม่", "Tailscale is off on this \(device). Turn it on and try again")
      case .notAnAddress: return L("อ่านเป็นที่อยู่ไม่ได้ ใช้ลิงก์จาก Oracle One บน Mac", "That is not an address. Use the link from Oracle One on your Mac")
      case .noAnswer: return L("ไม่มีใครตอบ ดูว่า Oracle One เปิดอยู่บน Mac และ Tailscale เปิดอยู่ทั้งสองเครื่อง", "Nobody answers. Check that Oracle One is open on the Mac, and that Tailscale is on here and there")
      case .notPurrbot: return L("มีคนตอบ แต่ไม่ใช่ Oracle One", "Something answers there, but it is not Oracle One")
      case .notPaired: return L("Mac ไม่รู้จักเครื่องนี้ เปิด ตั้งค่า > iPad ใน Oracle One บน Mac แล้วสแกน QR", "The Mac does not know this device. In Oracle One on the Mac open Settings > iPad and scan the code")
      }
    }
    return switch p {
    case .invitation: ""
    case .notAnAddress: L("อ่านเป็นที่อยู่ไม่ได้ ใช้ลิงก์จาก purrbot pair หรือชื่อเครื่องใน Tailscale", "That is not an address. Use the link from purrbot pair, or the computer's Tailscale name")
    case .noAnswer, .shut, .noTailnet: L("ไม่มีใครตอบ ดูว่าคอมเปิดอยู่ และ Tailscale เปิดอยู่ทั้งสองเครื่อง", "Nobody answers. Check that the computer is on, and that Tailscale is on here and there")
    case .notPurrbot: L("มีคนตอบ แต่ไม่ใช่ purrbot", "Something answers there, but it is not purrbot")
    case .notPaired: L("คอมยังไม่รู้จักเครื่องนี้ สั่ง purrbot pair บนคอม แล้วสแกน QR", "The computer does not know this device yet. Run purrbot pair there and scan the code")
    }
  }
}
#endif
