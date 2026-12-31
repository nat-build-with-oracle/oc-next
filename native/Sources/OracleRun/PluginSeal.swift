import CryptoKit
import Foundation
import OracleCore
import Security

// Every agent of this account can write into our folder, also into state.json, where it stands which plugin is on and what it was allowed. So a sum of that lies in the app's own
// Keychain item, which macOS shows to this app alone. Where the two differ, a plugin is off, and the person is asked again. It is a trap and no wall: a program with a shell
// can do a lot in this account, and nothing here says otherwise.

public enum SealRead: Equatable, Sendable { case there(Data), none, shut }
public protocol PluginSeal: Sendable {
  func read() -> SealRead
  func write(_ d: Data)
}

public struct KeychainSeal: PluginSeal {
  private let service: String
  /// Which item it is says PluginHome alone. (Up to 26.12.29-alpha.2244 it was called "plugins", and a run for a check could write into it. What stands there counts for nothing now)
  fileprivate init(_ service: String) { self.service = service }
  private var place: [CFString: Any] { [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: "apps"] }
  public func read() -> SealRead {
    var q = place, out: CFTypeRef?
    (q[kSecReturnData], q[kSecMatchLimit]) = (true, kSecMatchLimitOne)
    switch SecItemCopyMatching(q as CFDictionary, &out) {
    case errSecSuccess: return (out as? Data).map(SealRead.there) ?? .none
    case errSecItemNotFound: return .none
    // (the Keychain is locked, or somebody said no)
    default: return .shut
    }
  }
  /// (beside the screen's own work: macOS may ask the person first)
  public func write(_ d: Data) { Self.queue.async { put(d) } }
  private static let queue = DispatchQueue(label: "plugin-seal")
  private func put(_ d: Data) {
    if SecItemUpdate(place as CFDictionary, [kSecValueData: d] as CFDictionary) != errSecSuccess {
      SecItemDelete(place as CFDictionary)
      SecItemAdd(place.merging([kSecValueData: d, kSecAttrLabel: "Oracle One: apps"]) { $1 } as CFDictionary, nil)
    }
  }
}
/// for a made-up run: beside the other files of the check, where the check can change it
struct FileSeal: PluginSeal {
  let file: URL
  init(_ f: URL) { file = f }
  public func read() -> SealRead { (try? Data(contentsOf: file)).map(SealRead.there) ?? .none }
  public func write(_ d: Data) { try? d.write(to: file, options: .atomic) }
}

/// for a start that has no plugins: nothing can be read, and nothing is written
struct NoSeal: PluginSeal { func read() -> SealRead { .shut }; func write(_ d: Data) {} }

/// Where the plugins of one start of this program live, and what seals the yes. One home counts: the folder of this account, with the app's own item in the Keychain. Only the app itself works in it,
/// opened as a person opens it. A start with words that drive it has a home of its own, with a seal of its own; and one in surroundings that lead elsewhere has none. So whatever a program
/// starts here and presses by itself, it is no yes of the person's
public enum PluginHome: Equatable, Sendable {
  case real
  /// a run for a check or a picture. keychain: its seal lies in the Keychain, too, in an item that no real app reads
  case own(keychain: Bool)
  /// why there are none
  case none(String)

  static let app = "com.buildwithoracle.ocnext.one"
  /// this start. Everything it is decided by is given, so that a check can ask for any other
  public static func of(_ a: [String] = CommandLine.arguments, _ env: [String: String] = ProcessInfo.processInfo.environment, bundle: String? = Bundle.main.bundleIdentifier) -> PluginHome {
    if StartWords.isMadeUp(a) { return .own(keychain: a.firstIndex(of: "--seal").map { $0 + 1 < a.count && a[$0 + 1] == "keychain" } == true) }
    if let w = a.dropFirst().first(where: { $0.hasPrefix("--") }) { return .none("it was started with \(w)") }
    guard bundle == app else { return .none("this program was started outside its app") }
    // (HOME alone moves the Keychain, and CFFIXED_USER_HOME the folder: one of the two would be somebody else's)
    if let k = ["HOME", "CFFIXED_USER_HOME"].first(where: { k in env[k].map { !RealFolder.same($0, RealFolder.home) } == true }) { return .none("\(k) is not the home of this account") }
    if let d = env["OC_NEXT_DATA"], !RealFolder.same(d, RealFolder.path) { return .none("OC_NEXT_DATA names another folder") }
    return .real
  }
  public func seal(in folder: URL) -> any PluginSeal {
    switch self {
    case .real: KeychainSeal(Self.app)
    case .own(true): KeychainSeal(Self.app + ".check")
    case .own(false): FileSeal(folder.appending(path: "seal.json"))
    case .none: NoSeal()
    }
  }
  /// `OracleOne plugin-home [WORDS…]` says where the plugins of a start with these words would live, in these surroundings, and does nothing else. For a check: a real start cannot be tried
  public static func takeOver() {
    guard CommandLine.arguments.dropFirst().first == "plugin-home" else { return }
    switch of([CommandLine.arguments[0]] + CommandLine.arguments.dropFirst(2)) {
    case .real: print("real \(RealFolder.path)")
    case .own(let k): print("own \(k ? "keychain" : "file")")
    case .none(let why): print("none: \(why)")
    }
    exit(0)
  }
}

/// what the seal says: for each plugin a sum over everything of it that a yes stands on
struct SealBook: Codable, Equatable {
  var mayAdd = true
  var plugins: [String: String] = [:]
  /// The devices that may say yes. They stand here and in no file: whoever can write into our folder must not be able to name one
  var hands: [FarHand]? = nil
  static func sum(_ k: PluginHost.Kept) -> String {
    struct Yes: Encodable { var now: PluginHost.Version, isOn: Bool, granted: [Want], hasYes: Bool, next: PluginHost.Version?, last: PluginHost.Version?, lastGranted: [Want]?, asks: Bool, lines: [PluginHost.Line]? }
    // (what the person has not read yet is in it, too. What is nil is not: so a sum from before there was such a field still holds)
    let e = JSONEncoder()
    e.outputFormatting = .sortedKeys
    let d = (try? e.encode(Yes(now: k.now, isOn: k.isOn, granted: k.granted, hasYes: k.hasYes, next: k.next, last: k.last, lastGranted: k.lastGranted, asks: k.asks, lines: k.lines.isEmpty ? nil : k.lines))) ?? Data()
    return SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined()
  }
}
